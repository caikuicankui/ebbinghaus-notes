import 'dart:io';
import 'dart:math';

import 'package:ebbinghaus_notes/features/library/data/library_store.dart';
import 'package:ebbinghaus_notes/features/stats/study_report.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('周从周一开始，月、年跨闰日与年界', () {
    final d = DateTime(2024, 12, 31);
    final week = ReportRange.forDay(d, ReportPeriod.week);
    expect([week.first, week.until], ['2024-12-30', '2025-01-06']);
    expect(ReportRange.forDay(d, ReportPeriod.year).until, '2025-01-01');
    expect(
      ReportRange.forDay(DateTime(2024, 2, 29), ReportPeriod.month).until,
      '2024-03-01',
    );
  });
  test('跨期完成与到期分母独立，多库按节点加权，抽查不充当评分', () async {
    final root = await Directory.systemTemp.createTemp('study-report');
    final library = await LibraryStore.open(root);
    try {
      final first = await library.vault(await library.activeVault());
      final second = await library.vault(await library.createVault('Another'));
      for (final (vault, count) in [(first, 1), (second, 2)]) {
        for (var i = 0; i < count; i++) {
          final note = await vault.schedules.saveNoteAndStart(
            {'title': 'sample $i', 'body': 'body'},
            settings: {
              'mode': 'custom',
              'offsets': [1],
            },
            learningDay: '2024-02-28',
            commandId: 'start$i',
          );
          if (vault == first) {
            final p = (await vault.schedules.plans(noteId: note)).single;
            final t = (await vault.schedules.tasks(planId: p['id'])).single;
            await vault.schedules.act(
              planId: p['id'],
              taskId: t['id'],
              action: 'complete',
              commandId: 'done',
              expectedVersion: 1,
              localDay: '2024-03-01',
            );
            final draw = (await vault.archive.begin(
              [p['id']],
              1,
              oldest: true,
              random: Random(2),
            ))!;
            await vault.archive.answer(
              draw['id'],
              p['id'],
              false,
              at: DateTime(2024, 3, 2),
            );
          }
        }
      }
      final feb = ReportRange.forDay(DateTime(2024, 2, 1), ReportPeriod.month);
      final march = ReportRange.forDay(
        DateTime(2024, 3, 1),
        ReportPeriod.month,
      );
      final combined = await first.statistics(feb, '2024-03-03');
      expect(combined.rate, 1);
      combined.combine(await second.statistics(feb, '2024-03-03'));
      expect(combined.completed, 0);
      expect(combined.rate, 1 / 3);
      expect(combined.totals['overdue'], 2);
      final result = await first.statistics(march, '2024-03-03');
      expect(result.rate, isNull);
      expect(result.trend, {'2024-03-01': 1});
      expect(result.ratings, isEmpty);
      expect(result.checks, {'reinforce': 1});
      expect(result.totals['reinforce'], 1);
      expect((await second.statistics(march, '2024-03-03')).empty, isTrue);
    } finally {
      await library.close();
      await root.delete(recursive: true);
    }
  });
}
