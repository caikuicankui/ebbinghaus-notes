import 'dart:convert';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';
import 'package:xml/xml_events.dart';

import 'exchange_file.dart';
import 'safe_zip.dart';

class ExchangeNote {
  ExchangeNote(
    this.source,
    this.title,
    this.body, {
    this.folder = '',
    this.tags = const [],
    this.assets = const {},
    this.warnings = const [],
  });
  final String source, title, body, folder;
  final List<String> tags, warnings;
  final Map<String, ExchangeFile> assets;
}

class ExchangeTable {
  ExchangeTable(this.source, this.rows);
  final String source;
  final List<List<String>> rows;
  int title = 0, body = 1;
  Iterable<ExchangeNote> notes() sync* {
    for (var i = 1; i < rows.length; i++) {
      String cell(int n) => n < rows[i].length ? rows[i][n] : '';
      yield ExchangeNote('$source #${i + 1}', cell(title), cell(body));
    }
  }
}

class ImportPreview {
  final notes = <ExchangeNote>[];
  final tables = <ExchangeTable>[];
  final errors = <String>[];
  Iterable<ExchangeNote> get all sync* {
    yield* notes;
    for (final t in tables) {
      yield* t.notes();
    }
  }
}

String _text(Uint8List b) {
  if (b.length > 8 * 1024 * 1024) throw const FormatException('text limit');
  return utf8.decode(b);
}

List<List<String>> readCsv(String s) {
  final rows = <List<String>>[];
  var row = <String>[], field = StringBuffer(), quoted = false, closed = false;
  void endField() {
    row.add(field.toString());
    field = StringBuffer();
    closed = false;
    if (row.length > 256) throw const FormatException('column limit');
  }

  void endRow() {
    endField();
    rows.add(row);
    row = [];
    if (rows.length > 10001) throw const FormatException('row limit');
  }

  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (quoted) {
      if (c == '"') {
        if (i + 1 < s.length && s[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          quoted = false;
          closed = true;
        }
      } else {
        field.write(c);
      }
    } else if (c == ',') {
      endField();
    } else if (c == '\r' || c == '\n') {
      if (c == '\r' && i + 1 < s.length && s[i + 1] == '\n') i++;
      endRow();
    } else if (c == '"' && field.isEmpty && !closed) {
      quoted = true;
    } else if (closed || c == '"') {
      throw const FormatException('CSV quoting');
    } else {
      field.write(c);
    }
  }
  if (quoted) throw const FormatException('CSV quoting');
  if (field.isNotEmpty || row.isNotEmpty || closed) endRow();
  return rows;
}

XmlDocument _xml(Uint8List bytes) {
  final s = _text(bytes);
  if (RegExp(r'<!\s*(DOCTYPE|ENTITY)', caseSensitive: false).hasMatch(s)) {
    throw const FormatException('DTD');
  }
  var depth = 0, nodes = 0;
  for (final event in parseEvents(s, validateNesting: true)) {
    if (++nodes > 250000) throw const FormatException('XML node limit');
    if (event is XmlStartElementEvent && !event.isSelfClosing && ++depth > 64) {
      throw const FormatException('XML depth');
    }
    if (event is XmlEndElementEvent) depth--;
  }
  final doc = XmlDocument.parse(s);
  return doc;
}

List<List<String>> _sheet(Uint8List bytes, List<String> strings) {
  final rows = <List<String>>[];
  for (final row in _xml(bytes).findAllElements('row')) {
    final cells = <String>[];
    for (final cell in row.findElements('c')) {
      final ref = cell.getAttribute('r');
      var index = cells.length;
      if (ref != null) {
        final m = RegExp(r'^([A-Z]{1,3})[0-9]+$').firstMatch(ref);
        if (m == null) throw const FormatException('cell address');
        index = 0;
        for (final c in m[1]!.codeUnits) {
          index = index * 26 + c - 64;
        }
        index--;
      }
      if (index >= 256 || index < cells.length) {
        throw const FormatException('column limit');
      }
      while (cells.length < index) {
        cells.add('');
      }
      final formula = cell.getElement('f');
      final v = cell.getElement('v')?.innerText ?? '';
      cells.add(
        formula != null
            ? '=${formula.innerText}'
            : switch (cell.getAttribute('t')) {
                's' => strings[int.parse(v)],
                'inlineStr' =>
                  cell.findAllElements('t').map((e) => e.innerText).join(),
                _ => v,
              },
      );
    }
    rows.add(cells);
    if (rows.length > 10001) throw const FormatException('row limit');
  }
  return rows;
}

ImportPreview parseExchange(List<ExchangeFile> files) {
  final out = ImportPreview();
  if (files.length > 256 ||
      files.fold<int>(0, (n, f) => n + f.bytes.length) > 128 * 1024 * 1024) {
    throw const FormatException('batch limit');
  }
  var expanded = 0, count = 0;
  void table(String name, List<List<String>> rows) {
    if (rows.length < 2 || rows.first.length < 2) {
      throw const FormatException('table headers');
    }
    count += rows.length;
    out.tables.add(ExchangeTable(name, rows));
  }

  for (final f in files) {
    try {
      final ext = p.posix.extension(f.name).toLowerCase();
      if (ext == '.csv') {
        table(f.name, readCsv(_text(f.bytes)));
        continue;
      }
      if (ext == '.xlsx' || ext == '.zip') {
        final entries = SafeZip.decode(f.bytes);
        expanded += entries.values.fold<int>(0, (n, b) => n + b.length);
        if (expanded > 128 * 1024 * 1024) {
          throw const FormatException('batch limit');
        }
        if (ext == '.xlsx') {
          if (entries.keys.any((k) => k.toLowerCase().endsWith('.bin'))) {
            throw const FormatException('macro');
          }
          final shared = entries['xl/sharedStrings.xml'];
          final strings = shared == null
              ? <String>[]
              : _xml(shared)
                    .findAllElements('si')
                    .map(
                      (e) =>
                          e.findAllElements('t').map((t) => t.innerText).join(),
                    )
                    .toList();
          final sheets = entries.keys.where(
            (k) => RegExp(r'^xl/worksheets/[^/]+\.xml$').hasMatch(k),
          );
          if (sheets.isEmpty) throw const FormatException('worksheet');
          for (final key in sheets) {
            try {
              table('${f.name}/$key', _sheet(entries[key]!, strings));
            } catch (_) {
              out.errors.add('${f.name}/$key');
            }
          }
        } else {
          final md = entries.keys
              .where(
                (k) =>
                    k.toLowerCase().endsWith('.md') &&
                    !k.split('/').any((s) => s.startsWith('.')),
              )
              .toList();
          if (md.isEmpty) throw const FormatException('Markdown');
          final names = <String, List<String>>{};
          for (final k in entries.keys) {
            (names[p.posix.basename(k)] ??= []).add(k);
          }
          for (final key in md) {
            try {
              out.notes.add(
                _markdown(key, _text(entries[key]!), entries, names),
              );
              count++;
            } catch (_) {
              out.errors.add(key);
            }
          }
        }
      } else if (ext == '.md' || ext == '.txt' || ext == '.markdown') {
        final s = _text(f.bytes);
        out.notes.add(
          ext == '.txt'
              ? ExchangeNote(
                  f.name,
                  p.posix.basenameWithoutExtension(f.name),
                  s,
                )
              : _markdown(f.name, s, {}, {}),
        );
        count++;
      } else {
        out.errors.add(f.name);
      }
    } catch (_) {
      out.errors.add(f.name);
    }
    if (count > 10000 || expanded > 128 * 1024 * 1024) {
      throw const FormatException('batch limit');
    }
  }
  return out;
}

ExchangeNote _markdown(
  String key,
  String text,
  Map<String, Uint8List> entries,
  Map<String, List<String>> names,
) {
  final assets = <String, ExchangeFile>{}, warnings = <String>{};
  final tags = <String>{};
  final fm = RegExp(r'^---\r?\n([\s\S]*?)\r?\n---(?:\r?\n|$)').firstMatch(text);
  if (fm != null) {
    final tagLine = RegExp(
      r'^tags:[ \t]*(.*)(?:\r?\n[ \t]*-[ \t]+[^\n]*)*',
      multiLine: true,
    ).firstMatch(fm[1]!);
    if (tagLine != null) {
      tags.addAll(
        tagLine[0]!
            .substring(5)
            .replaceAll(RegExp(r'^\s*-\s+', multiLine: true), ',')
            .split(RegExp(r'[,\[\]]'))
            .map((t) => t.trim())
            .where((t) => t.isNotEmpty),
      );
    }
  }
  tags.addAll(
    RegExp(r'(?:^|\s)#([\w\u3400-\u9fff/-]+)')
        .allMatches(text)
        .map((m) => m[1]!),
  );
  for (final m in RegExp(
    r'(!?)\[\[([^\]\n]+)\]\]|!\[[^\]\n]*\]\(([^)\n]+)\)',
  ).allMatches(text)) {
    final raw = (m[2] ?? m[3]!).split('|').first.split('#').first.trim();
    if (raw.isEmpty) continue;
    String name;
    try {
      name = Uri.decodeComponent(raw);
    } on ArgumentError {
      warnings.add(raw);
      continue;
    }
    final isNote = m[1] == '';
    String? resolve(String path) {
      final rel = p.posix.normalize(p.posix.join(p.posix.dirname(key), path));
      if (entries.containsKey(rel)) return rel;
      if (entries.containsKey(path)) return path;
      final matches = names[path];
      return matches?.length == 1 ? matches!.single : null;
    }

    final path = resolve(name) ?? (isNote ? resolve('$name.md') : null);
    if (path == null) {
      warnings.add(raw);
      continue;
    }
    if (!isNote) {
      assets[m[0]!] = ExchangeFile(p.posix.basename(path), entries[path]!);
    }
  }
  for (final fence in RegExp(
    r'^`{3,}(dataviewjs?|tasks|templater)\b',
    multiLine: true,
  ).allMatches(text)) {
    warnings.add(fence[1]!);
  }
  final folder = p.posix.dirname(key);
  return ExchangeNote(
    key,
    p.posix.basenameWithoutExtension(key),
    text,
    folder: folder == '.' ? '' : folder,
    tags: tags.toList(),
    assets: assets,
    warnings: warnings.toList(),
  );
}

String exportCsv(List<Map<String, dynamic>> notes) {
  String quote(String s) {
    if (RegExp(r'^(?:[\t\r\n]|\s*[=+@-])').hasMatch(s)) s = "'$s";
    return '"${s.replaceAll('"', '""')}"';
  }

  return [
    ['title', 'body'],
    for (final n in notes) [n['title'] as String, n['body'] as String],
  ].map((r) => r.map(quote).join(',')).join('\r\n');
}
