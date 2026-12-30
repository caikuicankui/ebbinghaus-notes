part of 'library_impl.dart';

const _sessionSchema = [
  'CREATE TABLE review_sessions(id TEXT PRIMARY KEY)',
  "CREATE TABLE session_cards(sessionId TEXT NOT NULL REFERENCES review_sessions(id) ON DELETE CASCADE,taskId TEXT NOT NULL REFERENCES review_tasks(id) ON DELETE CASCADE,ordinal INTEGER NOT NULL,questions TEXT NOT NULL,missingQuestions INTEGER NOT NULL,answers TEXT NOT NULL DEFAULT '{}',position INTEGER NOT NULL DEFAULT 0,status TEXT NOT NULL DEFAULT 'pending',rating TEXT,results TEXT,PRIMARY KEY(sessionId,taskId))",
];

class _Sessions implements SessionStore {
  _Sessions(this.v);
  final _Vault v;
  _Db get db => v.db;

  @override
  Future<bool> hasActive() async => (await db.rows(
    "SELECT 1 FROM session_cards WHERE status='pending' LIMIT 1",
  )).isNotEmpty;
  @override
  Future<Row?> open(List<String> taskIds) => db.transaction(() async {
    final existing = await db.rows(
      "SELECT id FROM review_sessions s WHERE EXISTS(SELECT 1 FROM session_cards c WHERE c.sessionId=s.id AND c.status='pending') ORDER BY s.rowid DESC LIMIT 1",
    );
    if (existing.isEmpty && taskIds.isEmpty) return null;
    final id = existing.firstOrNull?['id'] as String? ?? _uuid.v4();
    if (existing.isEmpty) {
      await db.customStatement('INSERT INTO review_sessions VALUES(?)', [id]);
    }
    // 只读取本次勾选的任务，沿用用户的选择顺序。恢复会话时不重新创建题目。
    final selected = taskIds.toSet();
    final tasks = {
      if (selected.isNotEmpty)
        for (final t in await v.schedules._tasks(taskIds: selected)) t['id']: t,
    };
    for (final taskId in selected) {
      final t = tasks[taskId];
      if (t == null ||
          t['status'] != 'pending' ||
          t['planStatus'] != 'active') {
        continue;
      }
      final practice = t['settings']['practice'] == 'questions';
      final questions = <ReviewQuestion>[
        if (practice) ...await v.questions.forItem(t['itemId']),
      ];
      final missingQuestions = practice && questions.isEmpty;
      if (questions.isEmpty) {
        questions.add(ReviewQuestion.reading(t['itemId'], t['snapshot']));
      }
      await db.customStatement(
        "INSERT OR IGNORE INTO session_cards(sessionId,taskId,ordinal,questions,missingQuestions) SELECT ?,?,COALESCE(MAX(ordinal),0)+1,?,? FROM session_cards WHERE sessionId=?",
        [
          id,
          taskId,
          jsonEncode(questions.map((q) => q.toJson()).toList()),
          missingQuestions ? 1 : 0,
          id,
        ],
      );
    }
    return load(id);
  });

  @override
  Future<Row> load(String sessionId) => db.transaction(() async {
    final rows = await db.rows(
      """SELECT c.*,t.planId,t.status AS taskStatus,p.status AS planStatus,p.version,p.mode,json_extract(p.settings,'\$.optionalRating') AS optionalRating,n.title,n.id AS noteId,n.trashedAt
      FROM session_cards c JOIN review_tasks t ON t.id=c.taskId JOIN review_plans p ON p.id=t.planId
      JOIN items i ON i.id=p.itemId JOIN notes n ON n.id=i.noteId WHERE c.sessionId=? ORDER BY c.ordinal""",
      [sessionId],
    );
    for (final c in rows) {
      if (c['status'] == 'pending' &&
          (c['taskStatus'] != 'pending' ||
              c['planStatus'] != 'active' ||
              c['trashedAt'] != null)) {
        c['status'] = c['taskStatus'] == 'completed'
            ? 'external'
            : 'unavailable';
        await db.customStatement(
          'UPDATE session_cards SET status=? WHERE sessionId=? AND taskId=?',
          [c['status'], sessionId, c['taskId']],
        );
      }
    }
    final card = rows.where((c) => c['status'] == 'pending').firstOrNull;
    final questions = card == null
        ? null
        : jsonDecode(card['questions']) as List;
    // 只刷新当前卡片的整篇阅读正文。自编题和已提交的历史保持原快照。
    if (card != null &&
        questions!.length == 1 &&
        questions.single['type'] == 'reading') {
      final current = await db.rows(
        'SELECT $_wholeText AS body FROM review_plans p '
        'JOIN items i ON i.id=p.itemId JOIN notes n ON n.id=i.noteId '
        'WHERE p.id=? AND i.id=? AND $_autoWholePlan',
        [card['planId'], questions.single['id']],
      );
      if (current.isNotEmpty) {
        questions.single['prompt'] = current.single['body'];
      }
    }
    return {
      'id': sessionId,
      'total': rows.length,
      'remaining': rows.where((r) => r['status'] == 'pending').length,
      'external': rows.where((r) => r['status'] == 'external').length,
      'unavailable': rows.where((r) => r['status'] == 'unavailable').length,
      'card': card == null
          ? null
          : {
              ...card,
              'questions': questions,
              'answers': jsonDecode(card['answers']),
            },
    };
  });

  Future<Row> card(String id, String task) async => (await db.rows(
    'SELECT * FROM session_cards WHERE sessionId=? AND taskId=?',
    [id, task],
  )).single;
  @override
  Future<void> draft(
    String sessionId,
    String taskId,
    int position,
    String value,
  ) => db.transaction(() async {
    final c = await card(sessionId, taskId);
    if (c['status'] != 'pending') return;
    final answers = jsonDecode(c['answers']) as Row;
    final questions = jsonDecode(c['questions']) as List;
    answers[questions[position]['id']] = value;
    await db.customStatement(
      'UPDATE session_cards SET answers=? WHERE sessionId=? AND taskId=?',
      [jsonEncode(answers), sessionId, taskId],
    );
  });
  @override
  Future<void> position(String sessionId, String taskId, int position) =>
      db.transaction(() async {
        final c = await card(sessionId, taskId);
        if (c['status'] != 'pending') return;
        RangeError.checkValidIndex(
          position,
          jsonDecode(c['questions']) as List,
        );
        await db.customStatement(
          'UPDATE session_cards SET position=? WHERE sessionId=? AND taskId=?',
          [position, sessionId, taskId],
        );
      });
  @override
  Future<void> moveLast(String sessionId, String taskId) => db.customStatement(
    "UPDATE session_cards SET ordinal=(SELECT MAX(ordinal)+1 FROM session_cards WHERE sessionId=?) WHERE sessionId=? AND taskId=? AND status='pending'",
    [sessionId, sessionId, taskId],
  );
  @override
  Future<void> complete(
    String sessionId,
    String taskId,
    int version, {
    String? rating,
    DateTime? at,
  }) => db.transaction(() async {
    final c = await card(sessionId, taskId);
    if (c['status'] == 'done') return;
    final t = (await db.rows(
      'SELECT planId,status FROM review_tasks WHERE id=?',
      [taskId],
    )).single;
    if (c['status'] != 'pending' || t['status'] != 'pending') {
      throw StateError('task changed');
    }
    final answers = jsonDecode(c['answers']) as Row;
    final results = <String, bool?>{};
    for (final raw in jsonDecode(c['questions']) as List) {
      final q = ReviewQuestion.fromJson(raw);
      final answer = jsonDecode(answers[q.id] ?? '{}') as Row;
      results[q.id] = q.type == QuestionType.dictation
          ? answer['self'] as bool?
          : q.grade(
              answer['text'] ?? '',
              Set<String>.from(answer['selected'] ?? []),
            );
    }
    await v.schedules.act(
      planId: t['planId'],
      action: 'complete',
      taskId: taskId,
      commandId: 'study/$sessionId/$taskId',
      expectedVersion: version,
      rating: rating,
      at: at,
    );
    await db.customStatement(
      "UPDATE session_cards SET status='done',rating=?,results=? WHERE sessionId=? AND taskId=?",
      [rating, jsonEncode(results), sessionId, taskId],
    );
  });
}
