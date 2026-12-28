import 'dart:convert';

import 'package:ebbinghaus_notes/features/review/application/plan_defaults.dart';
import 'package:ebbinghaus_notes/features/review/domain/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('艾宾浩斯预设按前一计划日累计，跨年、逾期重算和旧固定周期互不影响', () {
    final settings = planDefaults((_) => null, vaultId: 'a', subject: '');
    expect(planSelection(settings), 'ebbinghaus');
    expect(settings['policy'], 'keep');
    final dates = initialDates(
      settings['mode'],
      '2026-12-28',
      offsets: settings['offsets'],
    );
    expect(dates, [
      '2026-12-29',
      '2027-01-01',
      '2027-01-08',
      '2027-01-22',
      '2027-02-21',
    ]);
    expect(recalculateDates(settings['offsets'], 1, '2027-01-03'), [
      '2027-01-10',
      '2027-01-24',
      '2027-02-23',
    ]);
    expect(initialDates('fixed', '2026-12-28'), hasLength(6));
  });
  test('学科优先于全局且按库隔离，损坏的自定义周期回退到上一级', () {
    final saved = {
      'review.defaults': '{"mode":"custom","offsets":[2,5],"longEnabled":true}',
      'review.subject.a.英语': '{"mode":"smart","practice":"questions"}',
      'review.subject.b.英语': '{"mode":"custom","offsets":[4,1]}',
    };
    PlanOptions read(String id) =>
        planDefaults((k) => saved[k], vaultId: id, subject: '英语');
    expect(planSelection(read('a')), 'smart');
    expect(read('a')['longEnabled'], true);
    expect(read('a')['practice'], 'questions');
    expect(planSelection(read('b')), 'custom');
    expect(read('b')['offsets'], [2, 5]);
    expect(read('c')['practice'], 'reading');
    saved['review.defaults'] = jsonEncode(planCycle('ebbinghaus', const []));
    expect(planSelection(read('b')), 'ebbinghaus');
    expect(read('b')['offsets'], [1, 4, 11, 25, 55]);
  });
  test('自然日支持闰日、跨年及夏令时切换日期', () {
    expect(initialDates('fixed', '2024-02-28'), [
      '2024-02-29',
      '2024-03-01',
      '2024-03-03',
      '2024-03-06',
      '2024-03-14',
      '2024-03-29',
    ]);
    expect(initialDates('custom', '2023-12-30', offsets: [2, 5, 10]), [
      '2024-01-01',
      '2024-01-04',
      '2024-01-09',
    ]);
    expect(daysBetween('2024-03-09', '2024-03-11'), 2);
    expect(daysBetween('2024-11-02', '2024-11-04'), 2);
    expect(recalculateDates(fixedOffsets, 2, '2024-03-05'), [
      '2024-03-08',
      '2024-03-16',
      '2024-03-31',
    ]);
    expect(estimatedRetention(2, 1), .25);
    expect(estimatedRetention(1, 0), .5);
  });
  test('拒绝无效自然日与非递增偏移', () {
    expect(() => initialDates('fixed', '2023-02-29'), throwsFormatException);
    for (final days in [
      <int>[],
      [0],
      [2, 1],
      [2, 2],
    ]) {
      expect(
        () => initialDates('custom', '2024-02-28', offsets: days),
        throwsArgumentError,
      );
    }
  });
  test('FSRS 四档实际间隔与归档双门槛', () {
    final cases = {
      'again': [1],
      'hard': [1],
      'good good good': [3, 11, 37],
      'easy easy easy': [16, 164, 1534],
      'good hard good easy good': [3, 5, 15, 97, 266],
    };
    for (final entry in cases.entries) {
      Map<String, dynamic>? snapshot;
      var now = DateTime.utc(2024, 2, 28, 4);
      final sequence = entry.key.split(' ');
      for (var i = 0; i < sequence.length; i++) {
        snapshot = rateSmart(
          at: now,
          localDay: dateOnly(now),
          rating: sequence[i],
          previous: snapshot,
        );
        expect(snapshot['interval'], entry.value[i]);
        expect(
          snapshot['archived'],
          sequence.length >= 3 && i == sequence.length - 1,
        );
        expect(smartRetention(snapshot, now), closeTo(1, 1e-9));
        now = now.add(Duration(days: entry.value[i]));
        snapshot = jsonDecode(jsonEncode(snapshot)) as Map<String, dynamic>;
      }
    }
    expect(
      () =>
          rateSmart(at: DateTime.utc(2024), localDay: '2024-01-01', rating: ''),
      throwsArgumentError,
    );
  });
}
