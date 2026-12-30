part of 'library_impl.dart';

enum RestoreMode { newVaults, merge, overwrite, replaceAll }

// 读写备份共用白名单。旧备份缺失的显示字段不填默认值，保留本机选择。
bool supportedDisplaySetting(String key, Object? value) => switch (key) {
  'display.accent' => const {
    'blue',
    'indigo',
    'teal',
    'berry',
    'amber',
  }.contains(value),
  'display.size' => value is int && value >= 0 && value <= 2,
  'display.reduced' => value is bool,
  _ => false,
};

typedef _Tables = Map<String, List<Row>>;

// 表名及字段只能来自应用内的建表语句。外部数据不能参与 SQL 拼接。
final _backupTables = [
  for (final sql in _schema)
    if (sql.startsWith('CREATE TABLE ') &&
        !sql.startsWith('CREATE TABLE vault('))
      sql.substring(13, sql.indexOf('(')),
];
final _safeId = RegExp(r'^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$');
Never _invalid() => throw const FormatException('Invalid backup');
Uint8List _jsonBytes(Object value) =>
    Uint8List.fromList(utf8.encode(jsonEncode(value)));
Row _jsonMap(Uint8List bytes) => jsonDecode(utf8.decode(bytes)) as Row;

class BackupPreview {
  BackupPreview._(
    this._bundle,
    this._mode,
    this._target,
    this._baseline,
    this.added,
    this.skipped,
    this.conflicts,
  );
  final _BackupBundle _bundle;
  final String _baseline;
  final RestoreMode _mode;
  final String? _target;
  final int added, skipped, conflicts;
  List<String> get names => [for (final v in _bundle.vaults) v.name];
  int get notes => _count('notes');
  int get attachments => _count('attachments');
  int _count(String t) =>
      _bundle.vaults.fold(0, (n, v) => n + v.tables[t]!.length);
  Map<String, dynamic> get settings => Map.unmodifiable(_bundle.settings);
}

class _BackupVault {
  _BackupVault(this.id, this.name, this.tables, this.media);
  final String id, name;
  final _Tables tables;
  final Map<String, Uint8List> media;
}

class _BackupBundle {
  _BackupBundle(this.vaults, this.settings, this.active);
  final List<_BackupVault> vaults;
  final Row settings;
  final String active;
}

class BackupService {
  BackupService(LibraryStore store) : _store = store as _Store;
  final _Store _store;
  final _lockedZones = <_Db, Zone>{};

  Future<Uint8List> export({
    Set<String>? vaultIds,
    Map<String, dynamic> settings = const {},
  }) => _locked(vaultIds, (bundle) async => _encode(bundle, settings));

  // 按固定顺序持有读写事务，保证导出期间各库和附件登记对应同一快照。
  Future<T> _locked<T>(
    Set<String>? ids,
    Future<T> Function(_BackupBundle) action,
  ) => _store.db.transaction(() async {
    final all = await _store.vaults();
    final rows = all.where((r) => ids == null || ids.contains(r['id'])).toList()
      ..sort((a, b) => (a['id'] as String).compareTo(b['id']));
    if (rows.isEmpty || (ids != null && ids.length != rows.length)) _invalid();
    final catalogZone = Zone.current;
    final collected = <_BackupVault>[];
    final active = await _store.activeVault();
    Future<T> next(int index) async {
      if (index == rows.length) {
        return catalogZone.run(
          () => action(
            _BackupBundle(
              collected,
              {},
              collected.any((v) => v.id == active)
                  ? active
                  : collected.first.id,
            ),
          ),
        );
      }
      final r = rows[index],
          v = await catalogZone.run(() => _store.vault(r['id'])) as _Vault;
      return v.db.transaction(() async {
        _lockedZones[v.db] = Zone.current;
        final tables = {
          for (final t in _backupTables)
            t: await v.db.rows('SELECT * FROM $t ORDER BY rowid'),
        };
        final media = <String, Uint8List>{};
        int bytes = 0;
        for (final a in tables['attachments']!) {
          final id = a['id'] as String;
          if (!_safeId.hasMatch(id)) _invalid();
          final file = File(p.join(v.media.path, id));
          bytes += await file.length();
          if (bytes > 128 * 1024 * 1024) _invalid();
          final content = await file.readAsBytes();
          _checkMedia(a, content, v);
          media[id] = content;
        }
        collected.add(_BackupVault(v.id, r['name'], tables, media));
        try {
          return await next(index + 1);
        } finally {
          _lockedZones.remove(v.db);
        }
      });
    }

    return next(0);
  });

  static void _checkMedia(Row a, Uint8List content, _Vault v) {
    if (content.isEmpty ||
        content.length != a['size'] ||
        sha256.convert(content).toString() != a['digest'] ||
        v._mime(content) != a['mime'] ||
        a['mime'] == null) {
      _invalid();
    }
  }

  static Row _settings(Row source, Set<String> ids) {
    final result = <String, dynamic>{};
    for (final e in source.entries) {
      final k = e.key, v = e.value;
      if (supportedDisplaySetting(k, v) ||
          k == 'themeMode' && const ['system', 'light', 'dark'].contains(v) ||
          k == 'languageCode' && const ['zh', 'en'].contains(v) ||
          k == 'onboarded' && v is bool ||
          RegExp(
                r'^reminder\.(enabled|due|daily|overdue|archive|focus|task|sound|vibrate|quiet)$',
              ).hasMatch(k) &&
              v is bool ||
          RegExp(r'^reminder\.(minute|from|until)$').hasMatch(k) &&
              v is int &&
              v >= 0 &&
              v < 1440 ||
          (k == 'review.limit.new' || k == 'review.limit.tasks') &&
              v is int &&
              v >= 0) {
        result[k] = v;
      } else if ((k == 'review.defaults' ||
              ids.any(
                (id) =>
                    k == 'review.templates.$id' ||
                    k.startsWith('review.subject.$id.'),
              )) &&
          v is String &&
          jsonDecode(v) is Map) {
        result[k] = v;
      }
    }
    return result;
  }

  Uint8List _encode(_BackupBundle bundle, Row settings) {
    final files = <String, Uint8List>{};
    for (final v in bundle.vaults) {
      files['vaults/${v.id}/data.json'] = _jsonBytes(v.tables);
      for (final a in v.media.entries) {
        files['vaults/${v.id}/media/${a.key}'] = a.value;
      }
    }
    files['catalog.json'] = _jsonBytes({
      'active': bundle.active,
      'vaults': [
        for (final v in bundle.vaults) {'id': v.id, 'name': v.name},
      ],
      'settings': _settings(settings, bundle.vaults.map((v) => v.id).toSet()),
    });
    files['manifest.json'] = _jsonBytes({
      'formatVersion': 1,
      'databaseVersion': 4,
      'createdAt': _now(),
      'files': {
        for (final f in files.entries)
          f.key: {
            'size': f.value.length,
            'sha256': sha256.convert(f.value).toString(),
          },
      },
    });
    return SafeZip.encode(files);
  }

  _BackupBundle _decode(Uint8List bytes) {
    final files = Map.of(SafeZip.decode(bytes));
    final manifest = _jsonMap(files.remove('manifest.json') ?? _invalid());
    if (manifest['formatVersion'] != 1 ||
        manifest['databaseVersion'] != 4 ||
        DateTime.tryParse(manifest['createdAt']) == null) {
      _invalid();
    }
    final expected = manifest['files'] as Row;
    if (expected.length != files.length) _invalid();
    for (final f in files.entries) {
      final check = expected[f.key];
      if (check is! Map ||
          check['size'] != f.value.length ||
          check['sha256'] != sha256.convert(f.value).toString()) {
        _invalid();
      }
    }
    final catalog = _jsonMap(files.remove('catalog.json') ?? _invalid());
    final vaults = <_BackupVault>[], ids = <String>{};
    for (final r in catalog['vaults'] as List) {
      final id = r['id'] as String, name = _name(r['name']);
      if (!_safeId.hasMatch(id) || !ids.add(id)) _invalid();
      final raw = _jsonMap(files.remove('vaults/$id/data.json') ?? _invalid());
      if (raw.length != _backupTables.length) _invalid();
      final tables = {
        for (final t in _backupTables) t: (raw[t] as List).cast<Row>(),
      };
      final media = <String, Uint8List>{};
      for (final a in tables['attachments']!) {
        final key = a['id'] as String;
        if (!_safeId.hasMatch(key)) _invalid();
        media[key] = files.remove('vaults/$id/media/$key') ?? _invalid();
      }
      vaults.add(_BackupVault(id, name, tables, media));
    }
    if (files.isNotEmpty || !ids.contains(catalog['active'])) _invalid();
    return _BackupBundle(
      vaults,
      _settings(catalog['settings'], ids),
      catalog['active'],
    );
  }

  Future<_Vault> _stage(_BackupVault source) async {
    final candidate = await _store._open(_uuid.v4(), true);
    try {
      await candidate.db.transaction(() async {
        await candidate.db.customStatement('PRAGMA defer_foreign_keys=ON');
        // 本地日来自原设备；重放笔记时暂停派生触发器，避免时区改变统计。
        await candidate.db.customStatement('DROP TRIGGER note_local_day');
        for (final t in _backupTables) {
          final columns = await candidate.db.rows('PRAGMA table_info($t)');
          final names = [for (final c in columns) c['name'] as String];
          final insert =
              'INSERT INTO $t(${names.join(',')}) VALUES(${List.filled(names.length, '?').join(',')})';
          for (final r in source.tables[t]!) {
            if (r.length != names.length || !names.every(r.containsKey)) {
              _invalid();
            }
            for (final c in columns) {
              final value = r[c['name']];
              if (value == null && (c['notnull'] == 1 || c['pk'] != 0) ||
                  value != null &&
                      (c['type'] == 'TEXT'
                          ? value is! String
                          : value is! int)) {
                _invalid();
              }
            }
            await candidate.db.customStatement(insert, [
              for (final n in names) r[n],
            ]);
          }
        }
        await candidate.db.customStatement(_creationSchema.last);
        if ((await candidate.db.rows('PRAGMA foreign_key_check')).isNotEmpty ||
            (await candidate.db.rows('PRAGMA integrity_check'))
                    .single
                    .values
                    .single !=
                'ok' ||
            source.tables['notes']!.length !=
                source.tables['note_creation_days']!.length ||
            (await candidate.db.rows(
              'SELECT 1 FROM review_events e LEFT JOIN review_tasks t ON t.id=e.taskId WHERE e.taskId IS NOT NULL AND (t.id IS NULL OR t.planId<>e.planId) LIMIT 1',
            )).isNotEmpty) {
          _invalid();
        }
        for (final n in source.tables['notes']!) {
          if (jsonDecode(n['tags']) case List tags
              when tags.every((e) => e is String)) {
            continue;
          }
          _invalid();
        }
        await candidate.media.create(recursive: true);
        for (final a in source.tables['attachments']!) {
          final id = a['id'] as String, data = source.media[id]!;
          _checkMedia(a, data, candidate);
          await File(p.join(candidate.media.path, id))
              .writeAsBytes(data, flush: true);
        }
      });
      return candidate;
    } catch (_) {
      await _discard(candidate);
      rethrow;
    }
  }

  Future<void> _discard(_Vault v) async {
    await v.db.close();
    await v.dir.delete(recursive: true);
  }

  String _fingerprint(_BackupBundle b) => sha256
      .convert(
        _jsonBytes([
          b.active,
          for (final v in b.vaults) [v.id, v.name, v.tables],
        ]),
      )
      .toString();

  // 合并按归属关系保留本机已有笔记、任务轮次及会话的完整分支。
  // 相同记录跳过；新笔记及其子记录仍可整体加入。
  Future<(_BackupVault, int, int, int)> _merge(
    _BackupVault local,
    _BackupVault incoming,
    _Db schema,
  ) async {
    final tables = <_TableName, List<Row>>{};
    final localIds = <String, Set<dynamic>>{};
    int added = 0, skipped = 0, conflicts = 0;
    final owners = <String, (String, String)>{
      'items': ('notes', 'noteId'),
      'links': ('notes', 'noteId'),
      'refs': ('notes', 'noteId'),
      'whole_items': ('notes', 'noteId'),
      'note_creation_days': ('notes', 'noteId'),
      'draft_refs': ('drafts', 'key'),
      'review_plans': ('items', 'itemId'),
      'review_tasks': ('review_plans', 'planId'),
      'review_events': ('review_plans', 'planId'),
      'archive_state': ('review_plans', 'planId'),
      'archive_draws': ('archive_sessions', 'session'),
      'questions': ('items', 'itemId'),
      'session_cards': ('review_sessions', 'sessionId'),
      'focus_segments': ('study_sessions', 'session'),
    };
    final blocked = <String, Set<dynamic>>{};
    for (final t in _backupTables) {
      final columns = await (_lockedZones[schema] ?? Zone.current).run(
        () => schema.rows('PRAGMA table_info($t)'),
      );
      final keys = [
        for (final c in columns)
          if (c['pk'] != 0) c['name'],
      ];
      String key(Row row) =>
          jsonEncode(keys.isEmpty ? row : [for (final k in keys) row[k]]);
      final existing = {for (final r in local.tables[t]!) key(r): r};
      localIds[t] = {for (final r in local.tables[t]!) r['id'] ?? r['key']};
      blocked[t] = {...localIds[t]!};
      final out = [...local.tables[t]!];
      for (final r in incoming.tables[t]!) {
        final old = existing[key(r)], owner = owners[t];
        if (old != null) {
          if (jsonEncode(old) == jsonEncode(r)) {
            skipped++;
          } else {
            conflicts++;
          }
          continue;
        }
        final dependent =
            owner != null &&
            (blocked[owner.$1]?.contains(r[owner.$2]) ?? false);
        final occupied =
            (r['active'] == 1 && out.any((v) => v['active'] == 1)) ||
            (t == 'session_cards' &&
                blocked['review_tasks']!.contains(r['taskId'])) ||
            (t == 'archive_draws' &&
                blocked['review_plans']!.contains(r['planId']));
        if (dependent || occupied) {
          conflicts++;
          blocked[t]!.add(r['id'] ?? r['key']);
          continue;
        }
        out.add(r);
        added++;
      }
      tables[t] = out;
    }
    return (
      _BackupVault(local.id, local.name, tables, {
        ...incoming.media,
        ...local.media,
      }),
      added,
      skipped,
      conflicts,
    );
  }

  Future<BackupPreview> preview(
    Uint8List bytes, {
    RestoreMode mode = RestoreMode.newVaults,
    String? targetId,
  }) async {
    final bundle = _decode(bytes);
    for (final v in bundle.vaults) {
      await _discard(await _stage(v));
    }
    final targeted = mode == RestoreMode.overwrite || mode == RestoreMode.merge;
    if (targeted && (bundle.vaults.length != 1 || targetId == null)) _invalid();
    if (mode == RestoreMode.newVaults) {
      return BackupPreview._(
        bundle,
        mode,
        null,
        '',
        bundle.vaults.fold<int>(
          0,
          (n, v) => n + v.tables.values.fold<int>(0, (a, b) => a + b.length),
        ),
        0,
        0,
      );
    }
    return _locked(targeted ? {targetId!} : null, (local) async {
      int added = bundle.vaults.fold<int>(
            0,
            (n, v) => n + v.tables.values.fold<int>(0, (a, b) => a + b.length),
          ),
          skipped = 0,
          conflicts = 0;
      if (mode == RestoreMode.merge) {
        final schema = (await _store.vault(targetId!) as _Vault).db;
        final merge = await _merge(
          local.vaults.single,
          bundle.vaults.single,
          schema,
        );
        await _discard(await _stage(merge.$1));
        added = merge.$2;
        skipped = merge.$3;
        conflicts = merge.$4;
      }
      return BackupPreview._(
        bundle,
        mode,
        targetId,
        _fingerprint(local),
        added,
        skipped,
        conflicts,
      );
    });
  }

  Directory get _points =>
      Directory(p.join(_store.root.path, 'recovery-points'));
  Future<List<String>> recoveryPoints() async {
    if (!await _points.exists()) return [];
    final files = await _points
        .list(followLinks: false)
        .where((e) => e is File && e.path.endsWith('.zip'))
        .map((e) => p.basename(e.path))
        .toList();
    return files..sort((a, b) => b.compareTo(a));
  }

  Future<Uint8List> readRecoveryPoint(String name) async {
    if (!(await recoveryPoints()).contains(name)) _invalid();
    return File(p.join(_points.path, name)).readAsBytes();
  }

  Future<void> _savePoint(_BackupBundle local, Row settings) async {
    await _points.create(recursive: true);
    final dest = p.join(
      _points.path,
      '${DateTime.now().toUtc().microsecondsSinceEpoch}-${_uuid.v4()}.zip',
    );
    final temp = File('$dest.part');
    try {
      final content = _encode(local, settings);
      await temp.writeAsBytes(content, flush: true);
      _decode(await temp.readAsBytes());
      await temp.rename(dest);
    } finally {
      if (await temp.exists()) await temp.delete();
    }
  }

  Future<Map<String, String>> restore(
    BackupPreview preview, {
    bool confirmReplace = false,
    Map<String, dynamic> currentSettings = const {},
  }) async {
    final mode = preview._mode, bundle = preview._bundle;
    if (mode == RestoreMode.replaceAll && !confirmReplace) {
      throw StateError('Confirmation required');
    }
    final built = <_Vault>[], mapping = <String, String>{};
    Future<void> commit(_BackupBundle? local) async {
      if (local != null && _fingerprint(local) != preview._baseline) {
        throw StateError('Preview expired');
      }
      if (local != null) await _savePoint(local, currentSettings);
      for (final v in bundle.vaults) {
        var next = v;
        if (mode == RestoreMode.merge) {
          final schema = (await _store.vault(preview._target!) as _Vault).db;
          next = (await _merge(local!.vaults.single, v, schema)).$1;
        }
        final candidate = await _stage(next);
        built.add(candidate);
        mapping[v.id] = candidate.id;
        await _store.db.customStatement('INSERT INTO vaults VALUES(?,?)', [
          candidate.id,
          next.name,
        ]);
      }
      final active = await _store.activeVault();
      if (local == null || local.vaults.any((v) => v.id == active)) {
        await _store.selectVault(mapping[bundle.active]!);
      }
      if (local != null) {
        for (final old in local.vaults) {
          await _store.db.customStatement('DELETE FROM vaults WHERE id=?', [
            old.id,
          ]);
        }
      }
    }

    try {
      if (mode == RestoreMode.newVaults) {
        await _store.db.transaction(() => commit(null));
      } else {
        await _locked(
          mode == RestoreMode.replaceAll ? null : {preview._target!},
          commit,
        );
      }
    } catch (_) {
      for (final v in built) {
        await _discard(v);
      }
      rethrow;
    }
    for (final v in built) {
      _store.opened[v.id] = Future.value(v);
    }
    return mapping;
  }
}

typedef _TableName = String;
