part of 'library_impl.dart';

const _focusSchema = [
  """CREATE TABLE study_sessions(id TEXT PRIMARY KEY,active INTEGER UNIQUE CHECK(active=1),mode TEXT NOT NULL,kind TEXT NOT NULL,target INTEGER,subject TEXT,itemId TEXT REFERENCES items(id) ON DELETE SET NULL,elapsed INTEGER NOT NULL DEFAULT 0,start INTEGER,boot INTEGER,tick INTEGER,warning INTEGER NOT NULL DEFAULT 0)""",
  """CREATE TABLE focus_segments(session TEXT NOT NULL REFERENCES study_sessions(id),day TEXT NOT NULL,milliseconds INTEGER NOT NULL)""",
  'CREATE INDEX focus_segment_day ON focus_segments(day)',
];

class _Focus implements FocusStore {
  _Focus(this.v);
  final _Vault v;
  _Db get db => v.db;
  Future<Row?> _latest() async => (await db.rows(
    'SELECT * FROM study_sessions ORDER BY rowid DESC LIMIT 1',
  )).firstOrNull;
  int _delta(Row r, FocusInstant at) {
    if (r['start'] == null) return 0;
    final wall = at.wall.millisecondsSinceEpoch - (r['start'] as int);
    final sameBoot =
        at.boot != null &&
        at.boot! >= 0 &&
        at.boot == r['boot'] &&
        at.tick != null &&
        r['tick'] != null;
    final delta = sameBoot ? at.tick! - (r['tick'] as int) : wall;
    if (delta < 0 ||
        (sameBoot && (delta - wall).abs() > 60000) ||
        (!sameBoot && wall > const Duration(days: 7).inMilliseconds)) {
      r['warning'] = 1;
    }
    final remaining = r['target'] == null
        ? null
        : (r['target'] as int) - (r['elapsed'] as int);
    return max(0, remaining == null ? delta : min(remaining, delta));
  }

  Iterable<Row> _split(int start, int length) sync* {
    var cursor = DateTime.fromMillisecondsSinceEpoch(start);
    final end = start + length;
    while (cursor.millisecondsSinceEpoch < end) {
      // 按下一当地午夜分段，夏令时切换日可以不是 24 小时。
      final next = min(
        end,
        DateTime(
          cursor.year,
          cursor.month,
          cursor.day + 1,
        ).millisecondsSinceEpoch,
      );
      yield {
        'day': cursor.toIso8601String().substring(0, 10),
        'milliseconds': next - cursor.millisecondsSinceEpoch,
      };
      cursor = DateTime.fromMillisecondsSinceEpoch(next);
    }
  }

  Future<void> _settle(Row r, int delta, bool finish) async {
    if (r['start'] != null) {
      for (final part in _split(r['start'], delta)) {
        await db.customStatement('INSERT INTO focus_segments VALUES(?,?,?)', [
          r['id'],
          part['day'],
          part['milliseconds'],
        ]);
      }
    }
    await db.customStatement(
      'UPDATE study_sessions SET start=NULL,boot=NULL,tick=NULL,elapsed=elapsed+?,active=?,warning=? WHERE id=?',
      [delta, finish ? null : 1, r['warning'], r['id']],
    );
  }

  Future<Row?> _snapshot(FocusInstant at) async {
    var r = await _latest();
    if (r == null) return null;
    var delta = _delta(r, at);
    if (r['active'] == 1 &&
        r['target'] != null &&
        r['elapsed'] + delta >= r['target']) {
      await _settle(r, delta, true);
      r = (await _latest())!;
      delta = 0;
    }
    return {...r, 'total': r['elapsed'] + delta};
  }

  @override
  Future<Row?> current({FocusInstant? at}) async {
    final instant = at ?? await FocusInstant.now();
    return db.transaction(() => _snapshot(instant));
  }

  @override
  Future<List<Row>> items() => db.rows(
    'SELECT i.id,CASE WHEN $_autoWholeItem THEN $_wholeText ELSE i.snapshot END AS snapshot,n.title FROM items i JOIN notes n ON n.id=i.noteId WHERE n.trashedAt IS NULL ORDER BY n.title,i.start',
  );
  @override
  Future<DateTime?> deadline() async {
    final now = await FocusInstant.now();
    final row = await current(at: now);
    if (row == null || row['start'] == null || row['target'] == null) {
      return null;
    }
    return now.wall.add(Duration(milliseconds: row['target'] - row['total']));
  }

  @override
  Future<void> start({
    required String id,
    required String mode,
    required String kind,
    int? minutes,
    String? subject,
    String? itemId,
    FocusInstant? at,
  }) async {
    if (!['up', 'down', 'pomodoro'].contains(mode) ||
        !['study', 'review'].contains(kind) ||
        (mode != 'up' && (minutes == null || minutes < 1 || minutes > 1440))) {
      throw ArgumentError('timer');
    }
    final now = at ?? await FocusInstant.now();
    await db.transaction(() async {
      if ((await _snapshot(now))?['active'] == 1) return;
      await db.customStatement(
        'INSERT INTO study_sessions(id,active,mode,kind,target,subject,itemId,start,boot,tick) VALUES(?,1,?,?,?,?,?,?,?,?) ON CONFLICT(id) DO NOTHING',
        [
          id,
          mode,
          kind,
          mode == 'up' ? null : minutes! * 60000,
          subject,
          itemId,
          now.wall.millisecondsSinceEpoch,
          now.boot,
          now.tick,
        ],
      );
    });
  }

  @override
  Future<void> change(String id, String action, {FocusInstant? at}) async {
    final now = at ?? await FocusInstant.now();
    await db.transaction(() async {
      final r = await _snapshot(now);
      if (r == null || r['id'] != id || r['active'] != 1) return;
      if (action == 'resume' && r['start'] == null) {
        await db.customStatement(
          'UPDATE study_sessions SET start=?,boot=?,tick=? WHERE id=?',
          [now.wall.millisecondsSinceEpoch, now.boot, now.tick, id],
        );
      } else if (action == 'finish' ||
          (action == 'pause' && r['start'] != null)) {
        await _settle(r, _delta(r, now), action == 'finish');
      }
    });
  }

  @override
  Future<List<Row>> days({FocusInstant? at}) async {
    final now = at ?? await FocusInstant.now();
    return db.transaction(() async {
      final r = await _snapshot(now);
      final rows = await db.rows(
        'SELECT day,kind,SUM(milliseconds) AS milliseconds FROM focus_segments JOIN study_sessions ON id=session GROUP BY day,kind',
      );
      if (r != null && r['start'] != null) {
        for (final part in _split(r['start'], _delta(r, now))) {
          final match = rows
              .where((e) => e['day'] == part['day'] && e['kind'] == r['kind'])
              .firstOrNull;
          if (match == null) {
            rows.add({...part, 'kind': r['kind']});
          } else {
            match['milliseconds'] += part['milliseconds'];
          }
        }
      }
      return rows;
    });
  }
}
