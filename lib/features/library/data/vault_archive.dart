part of 'library_impl.dart';

const _archiveSchema = [
  'CREATE TABLE archive_state(planId TEXT PRIMARY KEY REFERENCES review_plans(id) ON DELETE CASCADE, mastered INTEGER NOT NULL,lastMastered TEXT NOT NULL,lastCheck TEXT NOT NULL,period INTEGER NOT NULL,enabled INTEGER NOT NULL)',
  "CREATE TABLE archive_sessions(id TEXT PRIMARY KEY, active INTEGER UNIQUE CHECK(active=1))",
  'CREATE TABLE archive_draws(session TEXT NOT NULL REFERENCES archive_sessions(id) ON DELETE CASCADE,planId TEXT NOT NULL REFERENCES review_plans(id) ON DELETE CASCADE,position INTEGER NOT NULL,result TEXT,at TEXT,localDay TEXT,PRIMARY KEY(session,planId))',
];

class _Archive implements ArchiveStore {
  _Archive(this.v);
  final _Vault v;
  _Db get db => v.db;
  @override
  Future<List<Row>> candidates() async {
    final rows = await db.rows(
      """SELECT p.id,i.id AS itemId,p.version,p.settings,n.id AS noteId,n.title,n.subject,n.chapter,n.folderId,n.tags,n.difficulty,$_planSnapshot,
    COALESCE(a.mastered,1) AS mastered,COALESCE(a.lastMastered,p.archiveDay) AS lastMastered,COALESCE(a.lastCheck,p.archiveDay) AS lastCheck,
    COALESCE(a.period,json_extract(p.settings,'\$.longDays'),30) AS period,COALESCE(a.enabled,json_extract(p.settings,'\$.longEnabled'),1) AS enabled
    FROM review_plans p JOIN items i ON i.id=p.itemId JOIN notes n ON n.id=i.noteId LEFT JOIN archive_state a ON a.planId=p.id
    WHERE p.status='archived' AND n.trashedAt IS NULL ORDER BY n.title,p.id""",
    );
    return [
      for (final r in rows)
        {
          ...r,
          'tags': jsonDecode(r['tags']),
          'next': r['enabled'] == 1
              ? addDays(r['lastCheck'], r['period'])
              : null,
        },
    ];
  }

  @override
  Future<Row?> current() => db.transaction(() async {
    final sid = (await db.rows(
      'SELECT id FROM archive_sessions WHERE active=1',
    )).firstOrNull?['id'];
    if (sid == null) return null;
    // 在恢复时剔除已移入回收站或已由另一入口重启的条目。
    await db.customStatement(
      """UPDATE archive_draws SET result='unavailable' WHERE session=? AND result IS NULL AND planId NOT IN
    (SELECT p.id FROM review_plans p JOIN items i ON i.id=p.itemId JOIN notes n ON n.id=i.noteId WHERE p.status='archived' AND n.trashedAt IS NULL)""",
      [sid],
    );
    final draws = await db.rows(
      'SELECT * FROM archive_draws WHERE session=? ORDER BY position',
      [sid],
    );
    final next = draws.where((r) => r['result'] == null).firstOrNull;
    if (next == null) {
      await db.customStatement(
        'UPDATE archive_sessions SET active=NULL WHERE id=?',
        [sid],
      );
      return null;
    }
    return {
      'id': sid,
      'planId': next['planId'],
      'done': draws.where((r) => r['result'] != null).length,
      'total': draws.length,
    };
  });
  @override
  Future<Row?> begin(
    List<String> planIds,
    int count, {
    required bool oldest,
    Random? random,
  }) => db.transaction(() async {
    final existing = await current();
    if (existing != null) return existing;
    final selected = planIds.toSet();
    final ids = sampleArchives(
      (await candidates()).where((r) => selected.contains(r['id'])).toList(),
      count,
      oldest,
      random ?? Random(),
    );
    if (ids.isEmpty) return null;
    final id = _uuid.v4();
    await db.customStatement('INSERT INTO archive_sessions VALUES(?,1)', [id]);
    for (var i = 0; i < ids.length; i++) {
      await db.customStatement(
        'INSERT INTO archive_draws(session,planId,position) VALUES(?,?,?)',
        [id, ids[i], i],
      );
    }
    return current();
  });
  Future<void> state(
    Row r,
    int mastered,
    String last,
    String check,
    int period,
    int enabled,
  ) => db.customStatement(
    'INSERT OR REPLACE INTO archive_state VALUES(?,?,?,?,?,?)',
    [r['id'], mastered, last, check, period, enabled],
  );
  @override
  Future<void> setPeriod(String plan, int days, bool enabled) =>
      db.transaction(() async {
        if (days < 1 || days > 36500) throw ArgumentError.value(days);
        final r = (await candidates()).singleWhere((e) => e['id'] == plan);
        await state(
          r,
          r['mastered'],
          r['lastMastered'],
          r['lastCheck'],
          days,
          enabled ? 1 : 0,
        );
      });
  @override
  Future<void> answer(
    String session,
    String plan,
    bool mastered, {
    Row? restart,
    DateTime? at,
  }) => db.transaction(() async {
    final draw = (await db.rows(
      'SELECT result FROM archive_draws WHERE session=? AND planId=?',
      [session, plan],
    )).single;
    if (draw['result'] != null) return;
    final active = await current();
    if (active?['id'] != session || active?['planId'] != plan) {
      throw StateError('draw changed');
    }
    final r = (await candidates()).singleWhere((e) => e['id'] == plan);
    final instant = at ?? DateTime.now(), day = dateOnly(instant.toLocal());
    await state(
      r,
      mastered ? 1 : 0,
      mastered ? day : r['lastMastered'],
      day,
      r['period'],
      r['enabled'],
    );
    await db.customStatement(
      'UPDATE archive_draws SET result=?,at=?,localDay=? WHERE session=? AND planId=?',
      [
        mastered ? 'mastered' : 'reinforce',
        instant.toUtc().toIso8601String(),
        day,
        session,
        plan,
      ],
    );
    if (!mastered && restart != null) {
      await v.schedules.start(
        noteId: r['noteId'],
        itemId: r['itemId'],
        settings: restart,
        learningDay: restart['day'],
        commandId: 'archive/$session/$plan',
        previousPlanId: plan,
        expectedVersion: r['version'],
        restart: true,
        at: instant,
      );
    }
    await current();
  });
}
