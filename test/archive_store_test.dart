import 'dart:io';
import 'dart:math';

import 'package:ebbinghaus_notes/features/library/data/library_store.dart';
import 'package:ebbinghaus_notes/features/review/data/archive_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('长期未巩固优先且无放回，相同种子可复现', () {
    final rows = [
      for (var i = 0; i < 5; i++)
        {
          'itemId': 'i$i',
          'id': 'p$i',
          'lastCheck': i == 4 ? '2024-01-01' : '2024-02-01',
        },
    ];
    final sample = sampleArchives([...rows, rows.first], 8, true, Random(7));
    expect(sample.first, 'p4');
    expect(sample.toSet().length, 5);
    expect(sample, sampleArchives(rows, 9, true, Random(7)));
  });
  test('归档抽查恢复、重复提交与失败重启保留原知识点', () async {
    final dir = await Directory.systemTemp.createTemp('archive-test');
    var store = await LibraryStore.open(dir);
    try {
      final vaultId = await store.activeVault();
      var vault = await store.vault(vaultId);
      for (final name in ['a', 'b', 'c']) {
        final note = await vault.schedules.saveNoteAndStart(
          {
            'title': name,
            'body': 'body $name',
            'tags': ['test'],
          },
          settings: {
            'mode': 'custom',
            'offsets': [1],
          },
          learningDay: '2024-02-28',
          commandId: name,
        );
        final p = (await vault.schedules.plans(noteId: note)).single;
        final t = (await vault.schedules.tasks(planId: p['id'])).single;
        await vault.schedules.act(
          planId: p['id'],
          action: 'complete',
          commandId: 'finish$name',
          expectedVersion: 1,
          taskId: t['id'],
          localDay: '2024-02-29',
        );
      }
      final rows = await vault.archive.candidates();
      expect(rows.first['next'], '2024-03-30');
      final draw = (await vault.archive.begin(
        rows.map((r) => r['id'] as String).toList(),
        5,
        oldest: true,
        random: Random(42),
      ))!;
      expect(draw['total'], 3);
      await vault.archive.answer(
        draw['id'],
        draw['planId'],
        false,
        at: DateTime(2024, 3, 2),
      );
      await vault.archive.answer(
        draw['id'],
        draw['planId'],
        true,
        at: DateTime(2024, 3, 4),
      );
      final missed = (await vault.archive.candidates()).singleWhere(
        (r) => r['id'] == draw['planId'],
      );
      expect(missed['mastered'], 0);
      expect(missed['lastMastered'], '2024-02-29');
      expect(missed['next'], '2024-04-01');
      await vault.archive.setPeriod(missed['id'], 7, false);
      expect(
        (await vault.archive.candidates()).singleWhere(
          (r) => r['id'] == missed['id'],
        )['next'],
        isNull,
      );
      final next = await vault.archive.current();
      await store.close();
      store = await LibraryStore.open(dir);
      vault = await store.vault(vaultId);
      expect(await vault.archive.current(), next);
      await vault.archive.answer(
        next!['id'],
        next['planId'],
        false,
        restart: {'day': '2024-03-04', 'mode': 'fixed'},
        at: DateTime(2024, 3, 4),
      );
      final old = rows.singleWhere((r) => r['id'] == next['planId']);
      final rounds = await vault.schedules.plans(itemId: old['itemId']);
      expect(rounds.map((r) => r['status']), ['active', 'closed']);
      expect(
        (await vault.schedules.history(old['id'])).map((r) => r['action']),
        ['start', 'complete', 'close'],
      );
      expect((await vault.notes()).length, 3);
      final last = (await vault.archive.current())!;
      await vault.archive.answer(
        last['id'],
        last['planId'],
        true,
        at: DateTime(2024, 3, 4),
      );
      expect(await vault.archive.current(), isNull);
      expect((await vault.archive.candidates()).length, 2);
    } finally {
      await store.close();
      await dir.delete(recursive: true);
    }
  });
}
