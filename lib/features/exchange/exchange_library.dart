import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../library/data/library_store.dart';
import 'exchange_formats.dart';
import 'safe_zip.dart';

class ExchangeLibrary {
  ExchangeLibrary(this.vault);
  final VaultStore vault;
  final folders = <String, String>{}, paths = <String, String>{};
  final known = <String, List<Row>>{};
  late List<Row> notes;
  Future<void> load() async {
    final dirs = await vault.folders();
    final byId = {for (final f in dirs) f['id'] as String: f};
    String pathOf(String id, Set<String> visited) {
      if (paths.containsKey(id)) return paths[id]!;
      if (!visited.add(id) || visited.length > 100) {
        throw const FormatException('folder depth');
      }
      final f = byId[id]!, parent = f['parentId'] as String?;
      final path = [
        if (parent != null) pathOf(parent, visited),
        f['name'],
      ].join('/');
      folders[path] = id;
      return paths[id] = path;
    }

    for (final id in byId.keys) {
      pathOf(id, {});
    }
    notes = await vault.notes(limit: 2147483647);
    for (final n in notes) {
      (known[key(paths[n['folderId']] ?? '', n['title'])] ??= []).add(n);
    }
  }

  String key(String path, String title) => jsonEncode([path, title.trim()]);
  Future<String?> folder(String path) async {
    if (path.isEmpty) return null;
    String? parent;
    var prefix = '';
    for (final segment in path.split('/')) {
      prefix = prefix.isEmpty ? segment : '$prefix/$segment';
      parent = folders[prefix] ??= await vault.createFolder(
        segment,
        parentId: parent,
      );
    }
    return parent;
  }

  Future<bool> write(
    ExchangeNote note,
    String policy,
    Map<String, dynamic>? plan,
  ) async {
    final k = key(note.folder, note.title);
    final matches = known[k] ?? [];
    if (matches.isNotEmpty && policy == 'skip') return false;
    final old = matches.isNotEmpty && policy == 'update'
        ? matches.single
        : null;
    final draft = const Uuid().v4();
    try {
      var body = note.body;
      final media = <ExchangeFileKey, String>{};
      for (final entry in note.assets.entries) {
        final asset = entry.value;
        final assetKey = (asset.name, asset.bytes);
        String id;
        try {
          id = media[assetKey] ??=
              (await vault.importAttachment(
                    draft,
                    asset.name,
                    Stream.value(asset.bytes),
                  ))['id']
                  as String;
        } on FormatException {
          note.warnings.add(asset.name);
          continue;
        }
        body = body.replaceAll(
          entry.key,
          '![${asset.name.replaceAll(RegExp(r'[\[\]\n\r]'), '')}](attachment:$id)',
        );
      }
      final fields = <String, dynamic>{
        ...?old,
        'title': note.title,
        'body': body,
        'folderId': await folder(note.folder),
        'tags': note.tags,
        if (plan != null) 'learningDate': plan['day'],
      };
      final id = plan == null
          ? await vault.saveNote(fields, draftKey: draft)
          : await vault.schedules.saveNoteAndStart(
              fields,
              draftKey: draft,
              settings: plan,
              learningDay: plan['day'],
              commandId: draft,
            );
      if (old != null) matches.remove(old);
      (known[k] ??= []).add((await vault.note(id))!);
      return true;
    } finally {
      await vault.discardDraft(draft);
    }
  }

  Future<Uint8List> export(String format) async {
    if (format == 'csv') return utf8.encode(exportCsv(notes));
    if (format == 'md') {
      return utf8.encode(
        notes.map((n) => "# ${n['title']}\n\n${n['body']}").join('\n\n---\n\n'),
      );
    }
    final files = <String, Uint8List>{};
    var total = 0;
    String segment(String s) {
      final v = s
          .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_')
          .replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
      return v.isEmpty ? '_' : v;
    }

    void add(String path, Uint8List bytes) {
      total += bytes.length;
      if (total > SafeZip.maxTotal ||
          bytes.length > SafeZip.maxFile ||
          files.length >= SafeZip.maxFiles) {
        throw const FormatException('ZIP limit');
      }
      files[path] = bytes;
    }

    for (final n in notes) {
      final dir = (paths[n['folderId']] ?? '')
          .split('/')
          .where((s) => s.isNotEmpty)
          .map(segment)
          .join('/');
      final base = p.posix.join(dir, segment(n['title']));
      var path = '$base.md', i = 1;
      while (files.containsKey(path)) {
        path = '$base (${++i}).md';
      }
      var body = n['body'] as String;
      for (final m in RegExp(
        r'attachment:([a-fA-F0-9-]{36})',
      ).allMatches(n['body'])) {
        final a = await vault.attachment(m[1]!);
        if (a == null) throw const FormatException('missing attachment');
        final name = 'attachments/${a['id']}-${segment(a['name'])}';
        if (!files.containsKey(name)) {
          final file = File(a['path']);
          if (await file.length() > SafeZip.maxFile) {
            throw const FormatException('ZIP limit');
          }
          add(name, await file.readAsBytes());
        }
        body = body.replaceAll(
          m[0]!,
          Uri(path: p.posix.relative(name, from: p.posix.dirname(path)))
              .toString(),
        );
      }
      add(path, utf8.encode(body));
    }
    return _zip(files);
  }
}

typedef ExchangeFileKey = (String, Uint8List);
Future<Uint8List> _zip(Map<String, Uint8List> files) =>
    Isolate.run(() => SafeZip.encode(files));
