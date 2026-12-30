part of 'library_impl.dart';

// 首次自动保存时可能只有标题。整篇计划读当前正文，不改写手动切片的快照或唯一键。
const _isWhole =
    'EXISTS(SELECT 1 FROM whole_items w WHERE w.itemId=i.id AND w.noteId=i.noteId)';
const _autoWholeSetting = r"json_type(p.settings,'$.autoWhole')='true'";
const _autoWholePlan = '$_autoWholeSetting AND $_isWhole';
const _autoWholeItem =
    '''i.id IN (
  SELECT w.itemId FROM whole_items w JOIN review_plans p ON w.itemId=p.itemId
  WHERE p.status<>'closed' AND $_autoWholeSetting
)''';
const _wholeText = """CASE WHEN trim(n.body,char(9,10,11,12,13,32,12288))=''
  THEN n.title ELSE n.body END""";
const _planSnapshot =
    'CASE WHEN $_autoWholePlan THEN $_wholeText ELSE i.snapshot END AS snapshot';

const _scheduleSchema = [
  'CREATE TABLE review_plans(id TEXT PRIMARY KEY, itemId TEXT NOT NULL REFERENCES items(id) ON DELETE CASCADE, learningDay TEXT NOT NULL, mode TEXT NOT NULL, settings TEXT NOT NULL,status TEXT NOT NULL,version INTEGER NOT NULL DEFAULT 1, pausedDay TEXT, smart TEXT, archiveDay TEXT)',
  "CREATE UNIQUE INDEX one_live_plan ON review_plans(itemId) WHERE status IN ('active','paused')",
  'CREATE TABLE review_tasks(id TEXT PRIMARY KEY,planId TEXT NOT NULL REFERENCES review_plans(id) ON DELETE CASCADE,node INTEGER NOT NULL,attempt INTEGER NOT NULL,originalDue TEXT NOT NULL,due TEXT NOT NULL,status TEXT NOT NULL,completedDay TEXT,UNIQUE(planId,node,attempt))',
  'CREATE INDEX review_due ON review_tasks(status,due)',
  'CREATE TABLE review_events(commandId TEXT PRIMARY KEY,planId TEXT NOT NULL REFERENCES review_plans(id) ON DELETE CASCADE,taskId TEXT,action TEXT NOT NULL,localDay TEXT NOT NULL,at TEXT NOT NULL,details TEXT NOT NULL)',
  "CREATE UNIQUE INDEX one_completion ON review_events(taskId) WHERE action='complete'",
  'CREATE TABLE whole_items(noteId TEXT PRIMARY KEY REFERENCES notes(id) ON DELETE CASCADE,itemId TEXT UNIQUE NOT NULL REFERENCES items(id) ON DELETE CASCADE)',
];

class _Schedules implements ScheduleStore {
  _Schedules(this.v);
  final _Vault v;
  _Db get db => v.db;
  static const joins =
      ' FROM review_plans p JOIN items i ON p.itemId=i.id JOIN notes n ON i.noteId=n.id ';
  Row decode(Row r) => {
    ...r,
    'settings': jsonDecode(r['settings']),
    if (r['smart'] != null) 'smart': jsonDecode(r['smart']),
  };
  @override
  Future<void> setPractice(String itemId, String practice) =>
      db.transaction(() async {
        if (!['reading', 'questions'].contains(practice)) {
          throw ArgumentError.value(practice);
        }
        final p = (await plans(itemId: itemId))
            .singleWhere((r) => ['active', 'paused'].contains(r['status']));
        final settings = {...p['settings'] as Row, 'practice': practice};
        await db.customStatement(
          'UPDATE review_plans SET settings=?,version=version+1 WHERE id=?',
          [jsonEncode(settings), p['id']],
        );
      });
  @override
  Future<List<Row>> plans({
    String? noteId,
    String? itemId,
    bool includeSnapshot = true,
  }) async => (await db.rows(
    'SELECT p.*,COALESCE((SELECT a.mastered FROM archive_state a WHERE a.planId=p.id),1) AS mastered,n.title,n.subject,n.id AS noteId,${includeSnapshot ? "$_planSnapshot," : ""}$_isWhole AS isWhole $joins WHERE n.trashedAt IS NULL AND (?="" OR n.id=?) AND (?="" OR i.id=?) ORDER BY p.rowid DESC'
        .replaceAll('""', "''"),
    [noteId ?? '', noteId ?? '', itemId ?? '', itemId ?? ''],
  )).map(decode).toList();
  @override
  Future<List<Row>> tasks({String? planId, bool includeSnapshot = true}) =>
      _tasks(planId: planId, includeSnapshot: includeSnapshot);

  // 首页、日历和提醒不展示正文，整篇计划不必为每个复习节点重复读取同一篇长文。
  Future<List<Row>> _tasks({
    String? planId,
    Set<String>? taskIds,
    bool includeSnapshot = true,
  }) async => (await db.rows(
    'SELECT t.*,n.title,n.subject,n.id AS noteId,i.id AS itemId,${includeSnapshot ? "$_planSnapshot," : ""}p.status AS planStatus,p.version,p.mode,p.learningDay,p.settings,p.smart $joins JOIN review_tasks t ON p.id=t.planId WHERE n.trashedAt IS NULL ${planId == null ? '' : 'AND p.id=?'} '
    '${taskIds == null ? "" : "AND t.id IN (SELECT value FROM json_each(?)) "}ORDER BY t.due,t.node,t.attempt',
    [?planId, if (taskIds != null) jsonEncode(taskIds.toList())],
  )).map(decode).toList();
  @override
  Future<List<Row>> widgetCounts() => db.rows(
    "SELECT t.due AS day, SUM(CASE WHEN t.status='pending' AND p.status='active' THEN 1 ELSE 0 END) AS pending, SUM(CASE WHEN t.status='completed' THEN 1 ELSE 0 END) AS done $joins JOIN review_tasks t ON t.planId=p.id WHERE n.trashedAt IS NULL AND (t.status='completed' OR (t.status='pending' AND p.status='active')) GROUP BY t.due ORDER BY t.due",
  );
  @override
  Future<List<Row>> history(String planId) async => [
    for (final r in await db.rows(
      'SELECT * FROM review_events WHERE planId=? ORDER BY rowid',
      [planId],
    ))
      {...r, 'details': jsonDecode(r['details'])},
  ];
  @override
  Future<List<Row>> tasksForDay(String day, {bool includeSnapshot = true}) =>
      db.transaction(() async {
        final rows = await _tasks(includeSnapshot: includeSnapshot);
        final versions = <String, int>{};
        for (final task in rows) {
          if (task['planStatus'] != 'active' ||
              task['status'] != 'pending' ||
              task['settings']['policy'] != 'defer' ||
              (task['due'] as String).compareTo(day) >= 0) {
            continue;
          }
          final id = task['planId'] as String;
          final version = versions[id] ?? task['version'] as int;
          await act(
            planId: id,
            action: 'defer',
            commandId: 'defer/${task['id']}/$day',
            expectedVersion: version,
            taskId: task['id'],
            localDay: day,
          );
          versions[id] = version + 1;
        }
        return versions.isEmpty
            ? rows
            : await _tasks(includeSnapshot: includeSnapshot);
      });
  @override
  Future<int> newNotes(String day) async => (await db.rows(
    "SELECT count(*) AS n FROM notes JOIN note_creation_days d ON d.noteId=notes.id WHERE trashedAt IS NULL AND d.day=?",
    [day],
  )).single['n'];
  Future<Row?> receipt(String key) async => (await db.rows(
    'SELECT * FROM review_events WHERE commandId=?',
    [key],
  )).firstOrNull;
  Future<void> event(
    String key,
    String plan,
    String? task,
    String action,
    String day,
    DateTime at,
    Row details,
  ) => db.customStatement('INSERT INTO review_events VALUES(?,?,?,?,?,?,?)', [
    key,
    plan,
    task,
    action,
    day,
    at.toUtc().toIso8601String(),
    jsonEncode(details),
  ]);
  Future<void> pending(
    String plan,
    int node,
    int attempt,
    String due, {
    String? original,
  }) => db.customStatement(
    "INSERT INTO review_tasks VALUES(?,?,?,?,?,?,'pending',NULL)",
    [_uuid.v4(), plan, node, attempt, original ?? due, due],
  );

  @override
  Future<void> restartSelected(
    List<Row> plans,
    Row settings,
    String day,
    String commandId,
  ) => db.transaction(() async {
    for (final p in plans) {
      await start(
        noteId: p['noteId'],
        itemId: p['itemId'],
        settings: settings,
        learningDay: day,
        commandId: '$commandId/${p['id']}',
        restart: true,
        previousPlanId: p['id'],
        expectedVersion: p['version'],
      );
    }
  });

  @override
  Future<String> saveNoteAndStart(
    Row fields, {
    String? draftKey,
    required Row settings,
    required String learningDay,
    required String commandId,
    DateTime? at,
  }) => db.transaction(() async {
    final old = await receipt(commandId);
    if (old != null) return jsonDecode(old['details'])['noteId'] as String;
    final id = await v.saveNote(fields, draftKey: draftKey);
    await start(
      noteId: id,
      settings: settings,
      learningDay: learningDay,
      commandId: commandId,
      at: at,
    );
    return id;
  });

  @override
  Future<String> start({
    required String noteId,
    String? itemId,
    required Row settings,
    required String learningDay,
    required String commandId,
    bool restart = false,
    String? previousPlanId,
    int? expectedVersion,
    DateTime? at,
  }) => db.transaction(() async {
    final old = await receipt(commandId);
    if (old != null) return old['planId'] as String;
    final n = await v.note(noteId);
    if (n == null || n['trashedAt'] != null) {
      throw StateError('unavailable note');
    }
    var target = itemId;
    if (target == null) {
      target =
          (await db.rows('SELECT itemId FROM whole_items WHERE noteId=?', [
                noteId,
              ])).firstOrNull?['itemId']
              as String?;
      if (target == null) {
        final body = n['body'] as String;
        target = _uuid.v4();
        await db.customStatement(
          'INSERT OR IGNORE INTO items VALUES(?,?,?,?,?)',
          [target, noteId, 0, body.length, body],
        );
        target = (await db.rows(
          'SELECT id FROM items WHERE noteId=? AND start=0 AND end=? AND snapshot=?',
          [noteId, body.length, body],
        )).single['id'];
        await db.customStatement('INSERT INTO whole_items VALUES(?,?)', [
          noteId,
          target,
        ]);
      }
    }
    if ((await db.rows('SELECT id FROM items WHERE id=? AND noteId=?', [
      target!,
      noteId,
    ])).isEmpty) {
      throw StateError('wrong item');
    }
    final mode = settings['mode'] as String;
    final dates = initialDates(
      mode,
      learningDay,
      offsets: (settings['offsets'] as List?)?.cast<int>(),
    );
    final clock = at ?? DateTime.now(), today = dateOnly(clock.toLocal());
    final active = (await plans(itemId: target))
        .where((r) => r['status'] != 'closed')
        .firstOrNull;
    if (active != null) {
      if (!restart ||
          previousPlanId != active['id'] ||
          expectedVersion != active['version']) {
        throw StateError('plan changed');
      }
      await db.customStatement(
        "UPDATE review_tasks SET status='cancelled' WHERE planId=? AND status='pending'",
        [active['id']],
      );
      await db.customStatement(
        "UPDATE review_plans SET status='closed',version=version+1 WHERE id=?",
        [active['id']],
      );
      await event(_uuid.v4(), active['id'], null, 'close', today, clock, {
        'reason': 'restart',
      });
    } else if (restart) {
      throw StateError('missing plan');
    }
    // 重新选择周期或复习方式时，原自动整篇仍应跟随笔记内容。
    final planSettings = active?['settings']['autoWhole'] == true
        ? {...settings, 'autoWhole': true}
        : settings;
    final id = _uuid.v4();
    await db.customStatement(
      "INSERT INTO review_plans(id,itemId,learningDay,mode,settings,status) VALUES(?,?,?,?,?,'active')",
      [id, target, learningDay, mode, jsonEncode(planSettings)],
    );
    for (var i = 0; i < dates.length; i++) {
      await pending(id, i, 0, dates[i]);
    }
    await event(
      commandId,
      id,
      null,
      restart ? 'restart' : 'start',
      today,
      clock,
      {'noteId': noteId, 'learningDay': learningDay, 'settings': planSettings},
    );
    return id;
  });

  @override
  Future<void> act({
    required String planId,
    required String action,
    required String commandId,
    required int expectedVersion,
    String? taskId,
    String? date,
    String? rating,
    DateTime? at,
    String? localDay,
  }) => db.transaction(() async {
    if (await receipt(commandId) != null) return;
    final p = (await db.rows(
      'SELECT p.* $joins WHERE n.trashedAt IS NULL AND p.id=?',
      [planId],
    )).single;
    final clock = at ?? DateTime.now(),
        today = localDay ?? dateOnly(clock.toLocal());
    final config = jsonDecode(p['settings']) as Row;
    final details = <String, dynamic>{};
    final current = p['status'];
    final task = taskId == null
        ? null
        : (await db.rows('SELECT * FROM review_tasks WHERE planId=? AND id=?', [
            planId,
            taskId,
          ])).single;
    if (action == 'complete' && task?['status'] == 'completed') return;
    if (expectedVersion != p['version'] ||
        current != (action == 'resume' ? 'paused' : 'active')) {
      throw StateError('plan changed');
    }
    if (action == 'pause') {
      await db.customStatement(
        "UPDATE review_plans SET status='paused',pausedDay=? WHERE id=?",
        [today, planId],
      );
    } else if (action == 'resume') {
      final delta = daysBetween(p['pausedDay'], today);
      if (delta < 0) throw StateError('resume before pause');
      await db.customStatement(
        "UPDATE review_tasks SET due=date(due,?) WHERE planId=? AND status='pending'",
        ['+$delta days', planId],
      );
      await db.customStatement(
        "UPDATE review_plans SET status='active',pausedDay=NULL WHERE id=?",
        [planId],
      );
      details['shiftDays'] = delta;
    } else {
      if (task == null || task['status'] != 'pending') {
        throw StateError('task unavailable');
      }
      final node = task['node'] as int, due = task['due'] as String;
      details['due'] = due;
      switch (action) {
        case 'skip':
          final next = date ?? addDays(today, 1);
          addDays(next, 0);
          await db.customStatement(
            "UPDATE review_tasks SET status='skipped' WHERE id=?",
            [taskId],
          );
          await pending(
            planId,
            node,
            task['attempt'] + 1,
            next,
            original: task['originalDue'],
          );
          details['nextDue'] = next;
        case 'postpone':
        case 'defer':
          final next = date ?? addDays(today, 1);
          addDays(next, 0);
          if (action == 'defer' && due.compareTo(today) >= 0) {
            throw StateError('not overdue');
          }
          await db.customStatement('UPDATE review_tasks SET due=? WHERE id=?', [
            next,
            taskId,
          ]);
          details['nextDue'] = next;
        case 'complete':
          if (rating != null &&
              !['again', 'hard', 'good', 'easy'].contains(rating)) {
            throw ArgumentError('rating');
          }
          await db.customStatement(
            "UPDATE review_tasks SET status='completed',completedDay=? WHERE id=?",
            [today, taskId],
          );
          details['rating'] = rating;
          if (p['mode'] == 'smart') {
            if (rating == null) throw ArgumentError('rating required');
            final model = rateSmart(
              at: clock,
              localDay: today,
              rating: rating,
              previous: p['smart'] == null ? null : jsonDecode(p['smart']),
              retention: (config['retention'] as num? ?? .9).toDouble(),
              minStreak: config['minStreak'] ?? 3,
              minInterval: config['minInterval'] ?? 30,
            );
            await db.customStatement(
              'UPDATE review_plans SET smart=? WHERE id=?',
              [jsonEncode(model), planId],
            );
            details['smart'] = model;
            if (model['archived'] != true) {
              await pending(planId, node + 1, 0, model['due']);
            }
          } else if (config['policy'] == 'recalculate' &&
              today.compareTo(due) > 0) {
            final offsets = p['mode'] == 'fixed'
                ? fixedOffsets
                : (config['offsets'] as List).cast<int>();
            final dates = recalculateDates(offsets, node, today);
            for (var j = 0; j < dates.length; j++) {
              await db.customStatement(
                "UPDATE review_tasks SET due=? WHERE planId=? AND node=? AND status='pending'",
                [dates[j], planId, node + j + 1],
              );
            }
            details['followingDates'] = dates;
          }
          if ((await db.rows(
            "SELECT id FROM review_tasks WHERE planId=? AND status='pending' LIMIT 1",
            [planId],
          )).isEmpty) {
            await db.customStatement(
              "UPDATE review_plans SET status='archived',archiveDay=? WHERE id=?",
              [today, planId],
            );
          }
        default:
          throw ArgumentError('action');
      }
    }
    await event(commandId, planId, taskId, action, today, clock, details);
    await db.customStatement(
      'UPDATE review_plans SET version=version+1 WHERE id=?',
      [planId],
    );
  });
}
