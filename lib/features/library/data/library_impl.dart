import '../../exchange/safe_zip.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../stats/study_report.dart';
import '../../focus/focus_store.dart';

import 'package:crypto/crypto.dart';
import 'package:drift/drift.dart' hide Column;
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import 'package:sqlite3/sqlite3.dart' as native;

import 'dart:isolate';
import 'dart:math';

import '../../review/data/archive_store.dart';
import '../../review/data/session_store.dart';
import '../../review/data/question_store.dart';

import 'library_store.dart';
import '../../review/data/schedule_store.dart';
import '../../review/domain/scheduler.dart';
part 'library_backup.dart';
part 'vault_schedule.dart';
part 'vault_archive.dart';
part 'vault_statistics.dart';
part 'vault_focus.dart';
part 'vault_sessions.dart';
part 'vault_questions.dart';

const _uuid = Uuid();
String _now() => DateTime.now().toUtc().toIso8601String();
String _name(String value) {
  if (value.trim().isEmpty) throw ArgumentError('empty name');
  return value.trim();
}

class _Db extends GeneratedDatabase {
  _Db(File file, this.tables) : super(NativeDatabase.createInBackground(file));
  final List<String> tables;
  @override
  int get schemaVersion => identical(tables, _schema) ? 4 : 1;
  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => [];
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      for (final ddl in tables) {
        await customStatement(ddl);
      }
    },
    onUpgrade: (m, from, to) async {
      if ((from < 1 || from > 3) || to != 4 || !identical(tables, _schema)) {
        throw StateError('unsupported schema $from');
      }
      await transaction(() async {
        for (final sql in [
          if (from == 1) ..._scheduleSchema,
          if (from < 3) ..._studySchema,
          ..._focusSchema,
          ..._creationSchema,
        ]) {
          await customStatement(sql);
        }
        if ((await rows('PRAGMA foreign_key_check')).isNotEmpty) {
          throw StateError('foreign keys');
        }
      });
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys=ON');
      if ((await customSelect(
            'PRAGMA foreign_keys',
          ).getSingle()).data.values.single !=
          1) {
        throw StateError('foreign keys disabled');
      }
    },
  );
  Future<List<Row>> rows(String sql, [List<Object> args = const []]) async =>
      (await customSelect(
        sql,
        variables: [
          for (final v in args)
            if (v is int)
              Variable.withInt(v)
            else
              Variable.withString(v as String),
        ],
      ).get()).map((r) => Map<String, dynamic>.from(r.data)).toList();
}

const _creationSchema = [
  'CREATE TABLE note_creation_days(noteId TEXT PRIMARY KEY REFERENCES notes(id) ON DELETE CASCADE,day TEXT NOT NULL)',
  "INSERT INTO note_creation_days SELECT id,date(createdAt,'localtime') FROM notes",
  "CREATE TRIGGER note_local_day AFTER INSERT ON notes BEGIN INSERT INTO note_creation_days VALUES(NEW.id,date(NEW.createdAt,'localtime')); END",
];
const _studySchema = [..._archiveSchema, ..._questionSchema, ..._sessionSchema];
const _schema = [
  'CREATE TABLE vault(id TEXT PRIMARY KEY)',
  'CREATE TABLE folders(id TEXT PRIMARY KEY,name TEXT NOT NULL,parentId TEXT REFERENCES folders(id))',
  '''CREATE TABLE notes(id TEXT PRIMARY KEY,title TEXT NOT NULL,body TEXT NOT NULL,folderId TEXT REFERENCES folders(id),subject TEXT NOT NULL,chapter TEXT NOT NULL,tags TEXT NOT NULL,importance TEXT NOT NULL,difficulty TEXT NOT NULL,learningDate TEXT NOT NULL,favorite INTEGER NOT NULL,version INTEGER NOT NULL,createdAt TEXT NOT NULL,updatedAt TEXT NOT NULL,trashedAt TEXT)''',
  'CREATE INDEX timeline ON notes(trashedAt,updatedAt,id)',
  'CREATE TABLE drafts(key TEXT PRIMARY KEY,data TEXT NOT NULL)',
  'CREATE TABLE items(id TEXT PRIMARY KEY,noteId TEXT REFERENCES notes(id) ON DELETE CASCADE,start INTEGER,end INTEGER,snapshot TEXT, UNIQUE(noteId,start,end,snapshot))',
  'CREATE TABLE links(noteId TEXT REFERENCES notes(id) ON DELETE CASCADE,raw TEXT NOT NULL,targetId TEXT REFERENCES notes(id) ON DELETE SET NULL,PRIMARY KEY(noteId,raw))',
  'CREATE INDEX reverse_links ON links(targetId)',
  'CREATE TABLE attachments(id TEXT PRIMARY KEY,name TEXT NOT NULL,mime TEXT NOT NULL,size INTEGER NOT NULL,digest TEXT NOT NULL)',
  'CREATE TABLE refs(noteId TEXT REFERENCES notes(id) ON DELETE CASCADE,attachmentId TEXT REFERENCES attachments(id),PRIMARY KEY(noteId,attachmentId))',
  ..._scheduleSchema,
  ..._studySchema,
  ..._focusSchema,
  ..._creationSchema,
  'CREATE TABLE draft_refs(key TEXT REFERENCES drafts(key) ON DELETE CASCADE,attachmentId TEXT REFERENCES attachments(id),PRIMARY KEY(key,attachmentId))',
];
Future<LibraryStore> openLibrary(Directory root) async {
  await root.create(recursive: true);
  final store = _Store(
    root,
    _Db(File(p.join(root.path, 'catalog.sqlite')), [
      'CREATE TABLE vaults(id TEXT PRIMARY KEY,name TEXT NOT NULL)',
      'CREATE TABLE active(slot INTEGER PRIMARY KEY CHECK(slot=1),id TEXT REFERENCES vaults(id))',
    ]),
  );
  try {
    if ((await store.vaults()).isEmpty) await store.createVault('知识库');
    return store;
  } catch (_) {
    await store.close();
    rethrow;
  }
}

class _Store implements LibraryStore {
  _Store(this.root, this.db);
  final Directory root;
  final _Db db;
  final opened = <String, Future<_Vault>>{};
  @override
  Future<List<Row>> vaults() => db.rows('SELECT * FROM vaults ORDER BY rowid');
  @override
  Future<String> activeVault() async =>
      (await db.rows('SELECT id FROM active')).single['id'] as String;
  @override
  Future<void> selectVault(String id) =>
      db.customStatement('INSERT OR REPLACE INTO active VALUES(1,?)', [id]);
  @override
  Future<void> renameVault(String id, String name) => db.customStatement(
    'UPDATE vaults SET name=? WHERE id=?',
    [_name(name), id],
  );
  @override
  Future<String> createVault(String name) async {
    final id = _uuid.v4();
    final vault = await _open(id, true);
    try {
      await db.transaction(() async {
        await db.customStatement('INSERT INTO vaults VALUES(?,?)', [
          id,
          _name(name),
        ]);
        await selectVault(id);
      });
      opened[id] = Future.value(vault);
      return id;
    } catch (_) {
      await vault.db.close();
      rethrow;
    }
  }

  Future<_Vault> _open(String id, bool create) async {
    final dir = Directory(p.join(root.path, id));
    if (create) await dir.create();
    final file = File(p.join(dir.path, 'vault-v4.sqlite'));
    if (!create && !await file.exists()) {
      final previous = File(p.join(dir.path, 'vault-v2.sqlite'));
      final stage5 = File(p.join(dir.path, 'vault-v3.sqlite'));
      final legacy = await stage5.exists()
          ? stage5
          : await previous.exists()
          ? previous
          : File(p.join(dir.path, 'vault.sqlite'));
      if (!await legacy.exists()) throw StateError('missing database');
      final staging = File(p.join(dir.path, 'upgrade-${_uuid.v4()}.sqlite'));
      try {
        // 通过 SQLite 快照包含已提交的 WAL；验证成功后同卷改名，原库留下作恢复点。
        await Isolate.run(() {
          final source = native.sqlite3.open(
            legacy.path,
            mode: native.OpenMode.readOnly,
          );
          try {
            source.execute('VACUUM INTO ?', [staging.path]);
          } finally {
            source.close();
          }
        });
        final candidate = _Db(staging, _schema);
        try {
          if ((await candidate.rows('SELECT id FROM vault')).single['id'] !=
                  id ||
              (await candidate.rows('PRAGMA integrity_check'))
                      .single
                      .values
                      .single !=
                  'ok' ||
              (await candidate.rows('PRAGMA foreign_key_check')).isNotEmpty) {
            throw StateError('invalid migration');
          }
        } finally {
          await candidate.close();
        }
        await staging.rename(file.path);
      } finally {
        if (await staging.exists()) await staging.delete();
      }
    }
    if (!create && !await file.exists()) throw StateError('missing database');
    final vault = _Vault(id, dir, _Db(file, _schema));
    try {
      if (create) {
        await vault.db.customStatement('INSERT INTO vault VALUES(?)', [id]);
      }
      if ((await vault.db.rows('SELECT id FROM vault')).single['id'] != id) {
        throw StateError('vault mismatch');
      }
      await vault.recover();
      return vault;
    } catch (_) {
      await vault.db.close();
      rethrow;
    }
  }

  @override
  Future<VaultStore> vault(String id) async {
    if ((await db.rows('SELECT id FROM vaults WHERE id=?', [id])).isEmpty) {
      throw StateError('unknown vault');
    }
    return opened.putIfAbsent(id, () => _open(id, false));
  }

  @override
  Future<void> deleteVault(String id) async {
    await vault(id);
    if ((await vaults()).length == 1) await createVault('知识库');
    await db.transaction(() async {
      if (await activeVault() == id) {
        await selectVault(
          (await db.rows('SELECT id FROM vaults WHERE id<>? LIMIT 1', [
                id,
              ])).single['id']
              as String,
        );
      }
      await db.customStatement('DELETE FROM vaults WHERE id=?', [id]);
    });
    final v = await opened.remove(id);
    await v?.db.close();
    await Directory(p.join(root.path, id)).delete(recursive: true);
  }

  @override
  Future<void> close() async {
    for (final f in opened.values) {
      await (await f).db.close();
    }
    await db.close();
  }
}

class _Vault implements VaultStore {
  _Vault(this.id, this.dir, this.db);
  @override
  Future<StudyReport> statistics(ReportRange range, String today) =>
      _statistics(this, range, today);
  @override
  late final FocusStore focus = _Focus(this);
  @override
  late final _Schedules schedules = _Schedules(this);
  @override
  final String id;
  @override
  late final ArchiveStore archive = _Archive(this);
  @override
  late final SessionStore sessions = _Sessions(this);
  @override
  late final QuestionStore questions = _Questions(this);
  final Directory dir;
  final _Db db;
  @override
  Future<List<Row>> folders() =>
      db.rows('SELECT * FROM folders ORDER BY name,id');
  @override
  Future<String> createFolder(String name, {String? parentId}) async {
    final key = _uuid.v4();
    await db.customStatement('INSERT INTO folders VALUES(?,?,?)', [
      key,
      _name(name),
      parentId,
    ]);
    return key;
  }

  @override
  Future<void> updateFolder(String id, String name, {String? parentId}) =>
      db.transaction(() async {
        if (parentId != null &&
            (await db.rows(
              'WITH RECURSIVE child(id) AS (SELECT ? UNION SELECT f.id FROM folders f JOIN child c ON f.parentId=c.id) SELECT id FROM child WHERE id=?',
              [id, parentId],
            )).isNotEmpty) {
          throw StateError('folder cycle');
        }
        await db.customStatement(
          'UPDATE folders SET name=?,parentId=? WHERE id=?',
          [_name(name), parentId, id],
        );
        await _resolve();
      });
  @override
  Future<void> deleteFolder(String id) =>
      db.customStatement('DELETE FROM folders WHERE id=?', [id]);
  Row _note(Row r) => {
    ...r,
    'tags': (jsonDecode(r['tags'] as String) as List).cast<String>(),
    'favorite': r['favorite'] == 1,
  };
  @override
  Future<Row?> note(String id) async {
    final r = await db.rows('SELECT * FROM notes WHERE id=?', [id]);
    return r.isEmpty ? null : _note(r.single);
  }

  @override
  Future<List<Row>> notes({
    String query = '',
    bool trash = false,
    bool favorites = false,
    String? folderId,
    String? tag,
    String? subject,
    String? difficulty,
    String sort = 'updated',
    int limit = 100,
    int offset = 0,
    bool previewOnly = false,
  }) async {
    final clauses = [
      trash ? 'trashedAt IS NOT NULL' : 'trashedAt IS NULL',
      if (favorites) 'favorite=1',
      if (folderId != null) 'folderId=?',
      if (tag != null)
        'EXISTS(SELECT 1 FROM json_each(notes.tags) WHERE value=?)',
      if (subject != null) 'subject=?',
      if (difficulty != null) 'difficulty=?',
      if (query.isNotEmpty) '(instr(lower(title),lower(?))>0 OR instr(lower(body),lower(?))>0 OR instr(lower(tags),lower(?))>0)',
    ];
    final order = switch (sort) {
      'title' => 'title COLLATE NOCASE',
      'created' => 'createdAt DESC',
      _ => 'updatedAt DESC',
    };
    // 列表不把长文全部搬到界面线程。含附件的笔记保留原文以查找末尾的封面。
    const preview = '''id,title,updatedAt,favorite,
      CASE WHEN EXISTS(SELECT 1 FROM refs WHERE refs.noteId=notes.id)
        THEN body ELSE substr(body,1,512) END AS excerpt''';
    final rows = await db.rows(
      'SELECT ${previewOnly ? preview : "*"} FROM notes WHERE ${clauses.join(" AND ")} ORDER BY $order,id LIMIT ? OFFSET ?',
      [
        ?folderId,
        ?tag,
        ?subject,
        ?difficulty,
        if (query.isNotEmpty) ...[query, query, query],
        limit,
        offset,
      ],
    );
    if (previewOnly) {
      for (final row in rows) {
        row['favorite'] = row['favorite'] == 1;
      }
      return rows;
    }
    return rows.map(_note).toList();
  }

  @override
  Future<Row?> draft(String key) async {
    final r = await db.rows('SELECT data FROM drafts WHERE key=?', [key]);
    return r.isEmpty ? null : jsonDecode(r.single['data'] as String) as Row;
  }

  @override
  Future<void> saveDraft(String key, Row fields) => db.customStatement(
    'INSERT INTO drafts VALUES(?,?) ON CONFLICT(key) DO UPDATE SET data=excluded.data',
    [key, jsonEncode(fields)],
  );
  @override
  Future<void> discardDraft(String key) =>
      db.customStatement('DELETE FROM drafts WHERE key=?', [key]);
  @override
  Future<String> saveNote(Row fields, {String? draftKey}) =>
      db.transaction(() async {
        final key = fields['id'] as String? ?? _uuid.v4();
        final old = await note(key);
        if (fields['id'] != null &&
            (old == null ||
                old['version'] != fields['version'] ||
                old['trashedAt'] != null)) {
          throw StateError('note changed');
        }
        final r = {...?old, ...fields};
        final now = _now();
        final title = _name(r['title'] as String? ?? '');
        final body = r['body'] as String? ?? '';
        final values = [
          title,
          body,
          r['folderId'],
          r['subject'] ?? '',
          r['chapter'] ?? '',
          jsonEncode(r['tags'] ?? []),
          r['importance'] ?? '',
          r['difficulty'] ?? '',
          r['learningDate'] ?? '',
          r['favorite'] == true ? 1 : 0,
        ];
        if (old == null) {
          await db.customStatement(
            'INSERT INTO notes VALUES(?,?,?,?,?,?,?,?,?,?,?,1,?,?,NULL)',
            [key, ...values, now, now],
          );
        } else {
          await db.customStatement(
            'UPDATE notes SET title=?,body=?,folderId=?,subject=?,chapter=?,tags=?,importance=?,difficulty=?,learningDate=?,favorite=?,version=version+1,updatedAt=? WHERE id=?',
            [...values, now, key],
          );
        }
        await db.customStatement('DELETE FROM refs WHERE noteId=?', [key]);
        for (final m in RegExp(
          r'attachment:([\da-fA-F-]{36})',
        ).allMatches(body)) {
          await db.customStatement('INSERT OR IGNORE INTO refs VALUES(?,?)', [
            key,
            m[1],
          ]);
        }
        final rawLinks = RegExp(r'(?<!!)\[\[([^\]\n]+)\]\]')
            .allMatches(body)
            .map((m) => m[1]!)
            .toSet();
        for (final r in await db.rows('SELECT raw FROM links WHERE noteId=?', [
          key,
        ])) {
          if (!rawLinks.contains(r['raw'])) {
            await db.customStatement(
              'DELETE FROM links WHERE noteId=? AND raw=?',
              [key, r['raw']],
            );
          }
        }
        for (final raw in rawLinks) {
          await db.customStatement(
            'INSERT OR IGNORE INTO links VALUES(?,?,NULL)',
            [key, raw],
          );
        }
        await _resolve();
        if (draftKey != null) await discardDraft(draftKey);
        return key;
      });
  @override
  Future<void> favorite(String id, bool value) => db.customStatement(
    'UPDATE notes SET favorite=?,version=version+1 WHERE id=?',
    [value ? 1 : 0, id],
  );
  @override
  Future<void> trashNote(String id) => db.customStatement(
    'UPDATE notes SET trashedAt=?,version=version+1 WHERE id=? AND trashedAt IS NULL',
    [_now(), id],
  );
  @override
  Future<void> restoreNote(String id) => db.customStatement(
    'UPDATE notes SET trashedAt=NULL,version=version+1 WHERE id=? AND trashedAt IS NOT NULL',
    [id],
  );
  @override
  Future<void> purgeNote(String id) => db.transaction(() async {
    await db.customStatement(
      'DELETE FROM notes WHERE id=? AND trashedAt IS NOT NULL',
      [id],
    );
    await _resolve();
  });
  @override
  Future<String> copyNote(String id) => db.transaction(() async {
    final r = await note(id);
    if (r == null) throw StateError('missing note');
    final copy = await saveNote({...r, 'id': null, 'title': r['title']});
    for (final i in await items(id)) {
      // 整篇的当前文本可能恰好等于一个切片，副本只需保存一份相同的快照。
      await db.customStatement(
        'INSERT INTO items VALUES(?,?,?,?,?) ON CONFLICT(noteId,start,end,snapshot) DO NOTHING',
        [_uuid.v4(), copy, i['start'], i['end'], i['snapshot']],
      );
    }
    return copy;
  });
  @override
  Future<List<Row>> items(String noteId) async {
    final current = await note(noteId);
    if (current == null) return [];
    final body = current['body'] as String;
    return [
      for (final r in await db.rows(
        'SELECT i.*, $_autoWholeItem AS autoWhole FROM items i WHERE i.noteId=? ORDER BY i.start,i.id',
        [noteId],
      ))
        if (r.remove('autoWhole') == 1)
          {
            ...r,
            'start': 0,
            'end': body.length,
            'snapshot': body.trim().isEmpty ? current['title'] : body,
            'stale': false,
          }
        else
          {
            ...r,
            'stale':
                (r['end'] as int) > body.length ||
                body.substring(r['start'] as int, r['end'] as int) !=
                    r['snapshot'],
          },
    ];
  }

  Future<String> _slice(String id, int start, int end) async {
    final body = (await note(id))!['body'] as String;
    if (start < 0 || start >= end || end > body.length) {
      throw RangeError('selection');
    }
    return body.substring(start, end);
  }

  @override
  Future<String> split(String noteId, int start, int end) =>
      db.transaction(() async {
        final text = await _slice(noteId, start, end);
        final key = _uuid.v4();
        await db.customStatement(
          'INSERT OR IGNORE INTO items VALUES(?,?,?,?,?)',
          [key, noteId, start, end, text],
        );
        return (await db.rows(
              'SELECT id FROM items WHERE noteId=? AND start=? AND end=? AND snapshot=?',
              [noteId, start, end, text],
            )).single['id']
            as String;
      });
  @override
  Future<void> rebind(String itemId, int start, int end) =>
      db.transaction(() async {
        final id =
            (await db.rows('SELECT noteId FROM items WHERE id=?', [
                  itemId,
                ])).single['noteId']
                as String;
        await db.customStatement(
          'UPDATE items SET start=?,end=?,snapshot=? WHERE id=?',
          [start, end, await _slice(id, start, end), itemId],
        );
      });
  Future<List<String>> _candidates(String raw) async {
    final path = raw
        .split('|')
        .first
        .split('#')
        .first
        .trim()
        .replaceFirst(RegExp(r'\.md$'), '');
    final parts = path.split('/');
    final rows = await db.rows(
      'SELECT id,folderId FROM notes WHERE title=? AND trashedAt IS NULL ORDER BY id',
      [parts.last],
    );
    if (parts.length == 1) return rows.map((r) => r['id'] as String).toList();
    final folderMap = {for (final f in await folders()) f['id']: f};
    return [
      for (final r in rows)
        if (_folderPath(folderMap, r['folderId']) ==
            parts.take(parts.length - 1).join('/'))
          r['id'] as String,
    ];
  }

  String _folderPath(Map<dynamic, Row> map, dynamic id) {
    final names = <String>[];
    while (id != null) {
      final f = map[id]!;
      names.insert(0, f['name'] as String);
      id = f['parentId'];
    }
    return names.join('/');
  }

  Future<void> _resolve() async {
    for (final r in await db.rows(
      'SELECT * FROM links WHERE targetId IS NULL',
    )) {
      final c = await _candidates(r['raw'] as String);
      if (c.length == 1) {
        await db.customStatement(
          'UPDATE links SET targetId=? WHERE noteId=? AND raw=?',
          [c.single, r['noteId'], r['raw']],
        );
      }
    }
  }

  @override
  Future<List<Row>> links(String noteId) async => [
    for (final r in await db.rows(
      'SELECT * FROM links WHERE noteId=? ORDER BY raw',
      [noteId],
    ))
      {...r, 'candidates': await _candidates(r['raw'] as String)},
  ];
  @override
  Future<List<Row>> backlinks(String noteId) => db.rows(
    'SELECT DISTINCT n.id,n.title FROM notes n JOIN links l ON n.id=l.noteId WHERE l.targetId=? AND n.trashedAt IS NULL ORDER BY n.title,n.id',
    [noteId],
  );
  @override
  Future<void> bindLink(String noteId, String raw, String targetId) =>
      db.transaction(() async {
        if (!(await _candidates(raw)).contains(targetId)) {
          throw StateError('unknown candidate');
        }
        await db.customStatement(
          'UPDATE links SET targetId=? WHERE noteId=? AND raw=?',
          [targetId, noteId, raw],
        );
      });
  Directory get media => Directory(p.join(dir.path, 'media'));
  @override
  Future<Row?> attachment(String id) async {
    final r = await db.rows('SELECT * FROM attachments WHERE id=?', [id]);
    return r.isEmpty ? null : {...r.single, 'path': p.join(media.path, id)};
  }

  @override
  Future<Row> importAttachment(
    String draftKey,
    String name,
    Stream<List<int>> bytes,
  ) async {
    final key = _uuid.v4();
    final temp = File(p.join(dir.path, '$key.part'));
    final file = File(p.join(media.path, key));
    try {
      final handle = await temp.open(mode: FileMode.write);
      var size = 0;
      try {
        await for (final chunk in bytes) {
          size += chunk.length;
          if (size > 128 * 1024 * 1024) {
            throw FormatException('media too large');
          }
          await handle.writeFrom(chunk);
        }
        await handle.flush();
      } finally {
        await handle.close();
      }
      final reader = await temp.open();
      late Uint8List head;
      try {
        head = await reader.read(32);
      } finally {
        await reader.close();
      }
      final mime = _mime(head);
      if (mime == null) throw FormatException('unsupported media');
      final digest = (await sha256.bind(temp.openRead()).single).toString();
      await media.create(recursive: true);
      try {
        await db.transaction(() async {
          await db.customStatement('INSERT OR IGNORE INTO drafts VALUES(?,?)', [
            draftKey,
            '{}',
          ]);
          await db.customStatement(
            'INSERT INTO attachments VALUES(?,?,?,?,?)',
            [key, p.basename(name), mime, size, digest],
          );
          await db.customStatement('INSERT INTO draft_refs VALUES(?,?)', [
            draftKey,
            key,
          ]);
          // 登记成功才移动文件，移动失败则让事务回滚。
          await temp.rename(file.path);
        });
      } catch (_) {
        // 移动后提交也可能失败。只清除确认未登记的文件，无法核实时由启动恢复处理。
        try {
          if (await file.exists() && await attachment(key) == null) {
            await file.delete();
          }
        } catch (_) {
          // 保留原始导入错误。
        }
        rethrow;
      }
      return (await attachment(key))!;
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }

  String? _mime(List<int> h) {
    bool at(int i, String s) =>
        h.length >= i + s.length &&
        String.fromCharCodes(h.skip(i).take(s.length)) == s;
    if (h.length >= 8 && h[0] == 137 && at(1, 'PNG\r\n\x1a\n')) {
      return 'image/png';
    }
    if (h.length >= 3 && h[0] == 255 && h[1] == 216 && h[2] == 255) {
      return 'image/jpeg';
    }
    if (at(0, 'GIF89a') || at(0, 'GIF87a')) return 'image/gif';
    if (at(0, 'RIFF') && at(8, 'WEBP')) return 'image/webp';
    if (at(0, 'RIFF') && at(8, 'WAVE')) return 'audio/wav';
    if (at(0, 'OggS')) return 'audio/ogg';
    if (at(0, 'fLaC')) return 'audio/flac';
    if (at(0, 'ID3') || (h.length > 1 && h[0] == 255 && (h[1] & 224) == 224)) {
      return 'audio/mpeg';
    }
    if (at(4, 'ftyp') && at(8, 'M4A ')) return 'audio/mp4';
    return null;
  }

  Future<void> recover() async {
    await for (final f in dir.list(followLinks: false)) {
      if (f is File && f.path.endsWith('.part')) await f.delete();
    }
    await db.customStatement(
      'DELETE FROM attachments WHERE NOT EXISTS(SELECT 1 FROM refs WHERE refs.attachmentId=attachments.id) AND NOT EXISTS(SELECT 1 FROM draft_refs WHERE draft_refs.attachmentId=attachments.id)',
    );
    final refs = (await db.rows('SELECT id FROM attachments'))
        .map((r) => r['id'])
        .toSet();
    if (await media.exists()) {
      await for (final f in media.list(followLinks: false)) {
        if (f is File && !refs.contains(p.basename(f.path))) await f.delete();
      }
    }
  }
}
