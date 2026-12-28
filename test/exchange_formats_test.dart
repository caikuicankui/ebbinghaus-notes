import 'dart:convert';
import 'dart:io';

import 'package:ebbinghaus_notes/features/exchange/exchange_formats.dart';
import 'package:ebbinghaus_notes/features/exchange/exchange_file.dart';
import 'package:ebbinghaus_notes/features/exchange/exchange_library.dart';
import 'package:ebbinghaus_notes/features/exchange/safe_zip.dart';
import 'package:ebbinghaus_notes/features/library/data/library_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('五种格式预览确认、附件导出及重复更新保留 ID', () async {
    final root = await Directory.systemTemp.createTemp('exchange');
    final store = await LibraryStore.open(root);
    try {
      final v = await store.vault(await store.activeVault());
      final lib = ExchangeLibrary(v);
      await lib.load();
      final zip = SafeZip.encode({
        'Science/Topic.md': utf8.encode(
          '---\ntags: [bio]\n---\n![[sound.wav]]',
        ),
        'Science/sound.wav': utf8.encode('RIFF0000WAVEfmt '),
      });
      final sheet = SafeZip.encode({
        'xl/worksheets/sheet1.xml': utf8.encode(
          '<worksheet><sheetData><row><c t="inlineStr"><is><t>Title</t></is></c><c t="inlineStr"><is><t>Body</t></is></c></row><row><c t="inlineStr"><is><t>Formula</t></is></c><c><f>1+2</f></c></row></sheetData></worksheet>',
        ),
      });
      final preview = parseExchange([
        ExchangeFile('text.txt', utf8.encode('plain')),
        ExchangeFile('math.md', utf8.encode('**x**')),
        ExchangeFile('terms.csv', utf8.encode('title,body\r\nGeo,"a,b"')),
        ExchangeFile('book.xlsx', sheet),
        ExchangeFile('vault.zip', zip),
      ]);
      expect(preview.errors, isEmpty);
      expect(await v.notes(), isEmpty);
      expect(preview.all.length, 5);
      for (final n in preview.all) {
        expect(await lib.write(n, 'skip', null), true);
        expect(await lib.write(n, 'skip', null), false);
      }
      final formula = (await v.notes(query: 'Formula')).single;
      expect(formula['body'], '=1+2');
      final output = ExchangeLibrary(v);
      await output.load();
      expect(utf8.decode(await output.export('csv')), contains("'=1+2"));
      final archive = SafeZip.decode(await output.export('zip'));
      expect(archive.containsKey('Science/Topic.md'), true);
      expect(archive.keys.any((k) => k.endsWith('sound.wav')), true);
      await lib.write(
        ExchangeNote('edit', 'Formula', 'updated'),
        'update',
        null,
      );
      expect((await v.note(formula['id']))!['body'], 'updated');
    } finally {
      await store.close();
      await root.delete(recursive: true);
    }
  });
}
