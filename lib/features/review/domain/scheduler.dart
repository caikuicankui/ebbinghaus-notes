import 'dart:math' as math;

import 'package:fsrs/fsrs.dart' as fsrs;

const fixedOffsets = [1, 2, 4, 7, 15, 30];

// 每轮从上一个计划日算起，存储时仍使用相对学习日的累计天数。
const ebbinghausGaps = [1, 3, 7, 14, 30];
final ebbinghausOffsets = List<int>.unmodifiable(
  ebbinghausGaps.fold<List<int>>([], (days, gap) {
    days.add((days.lastOrNull ?? 0) + gap);
    return days;
  }),
);

String dateOnly(DateTime value) {
  if (value.year < 1 || value.year > 9999) {
    throw RangeError.range(value.year, 1, 9999, 'year');
  }
  return value.toIso8601String().substring(0, 10);
}

// 用 UTC 零点表示年月日，避免将夏令时的 23/25 小时误作天数。
DateTime _day(String text) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) {
    throw FormatException('Invalid calendar day', text);
  }
  final day = DateTime.parse('${text}T00:00:00Z');
  if (dateOnly(day) != text) {
    throw FormatException('Invalid calendar day', text);
  }
  return day;
}

String addDays(String day, int days) {
  if (days.abs() > 3660000) throw RangeError.value(days);
  return dateOnly(_day(day).add(Duration(days: days)));
}

int daysBetween(String first, String last) =>
    _day(last).difference(_day(first)).inDays;

void validateReviewOffsets(List<int> offsets) {
  if (offsets.isEmpty) throw ArgumentError('Empty offsets');
  var previous = 0;
  for (final offset in offsets) {
    if (offset <= previous) {
      throw ArgumentError('Offsets must strictly increase');
    }
    previous = offset;
  }
}

List<String> initialDates(
  String mode,
  String learningDay, {
  List<int>? offsets,
}) {
  _day(learningDay);
  if (mode == 'smart') return [learningDay];
  final days = switch (mode) {
    'fixed' => fixedOffsets,
    'custom' => offsets ?? const <int>[],
    _ => throw ArgumentError.value(mode),
  };
  validateReviewOffsets(days);
  return [for (final day in days) addDays(learningDay, day)];
}

List<String> recalculateDates(
  List<int> offsets,
  int completedIndex,
  String actualDay,
) {
  validateReviewOffsets(offsets);
  final current = offsets[completedIndex];
  return [
    for (final next in offsets.skip(completedIndex + 1))
      addDays(actualDay, next - current),
  ];
}

double estimatedRetention(int elapsed, int halfLife) =>
    math.pow(2, -math.max(0, elapsed) / math.max(1, halfLife)).toDouble();

Map<String, dynamic> rateSmart({
  required DateTime at,
  required String localDay,
  required String rating,
  Map<String, dynamic>? previous,
  double retention = .90,
  int minStreak = 3,
  int minInterval = 30,
}) {
  final grade = fsrs.Rating.values.byName(rating);
  if (!(retention > 0 && retention < 1) || minStreak < 1 || minInterval < 1) {
    throw ArgumentError('Invalid FSRS settings');
  }
  final instant = at.toUtc();
  final scheduler = previous == null
      ? fsrs.Scheduler(
          desiredRetention: retention,
          learningSteps: const [],
          relearningSteps: const [],
          enableFuzzing: false,
        )
      : fsrs.Scheduler.fromMap(previous['scheduler'] as Map<String, dynamic>);
  final before = previous == null
      ? fsrs.Card(cardId: 1, due: instant)
      : fsrs.Card.fromMap(previous['card'] as Map<String, dynamic>);
  if (before.lastReview != null && instant.isBefore(before.lastReview!)) {
    throw ArgumentError('Rating predates last review');
  }
  final card = scheduler
      .reviewCard(before, grade, reviewDateTime: instant)
      .card;
  final interval = card.due.difference(instant).inDays;
  final streak = grade == fsrs.Rating.good || grade == fsrs.Rating.easy
      ? (previous?['streak'] as int? ?? 0) + 1
      : 0;
  return {
    'algorithm': 'FSRS-6',
    'version': '2.0.1',
    'scheduler': scheduler.toMap(),
    'card': card.toMap(),
    'streak': streak,
    'due': addDays(localDay, interval),
    'interval': interval,
    'archived': streak >= minStreak && interval >= minInterval,
  };
}

double smartRetention(Map<String, dynamic> snapshot, DateTime at) =>
    fsrs.Scheduler.fromMap(snapshot['scheduler'] as Map<String, dynamic>)
        .getCardRetrievability(
          fsrs.Card.fromMap(snapshot['card'] as Map<String, dynamic>),
          currentDateTime: at.toUtc(),
        );
