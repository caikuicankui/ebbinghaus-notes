enum ReportPeriod { day, week, month, year }

/// 使用 UTC 表示纯日历日期，避免夏令时改变一周的长度。
class ReportRange {
  ReportRange(this.start, this.end);
  final DateTime start, end;
  String get first => start.toIso8601String().split('T').first;
  String get until => end.toIso8601String().split('T').first;

  factory ReportRange.forDay(DateTime anchor, ReportPeriod period) {
    final d = DateTime.utc(anchor.year, anchor.month, anchor.day);
    return switch (period) {
      ReportPeriod.day => ReportRange(d, d.add(const Duration(days: 1))),
      ReportPeriod.week => ReportRange(
        d.subtract(Duration(days: d.weekday - 1)),
        d.add(Duration(days: 8 - d.weekday)),
      ),
      ReportPeriod.month => ReportRange(
        DateTime.utc(d.year, d.month),
        DateTime.utc(d.year, d.month + 1),
      ),
      ReportPeriod.year => ReportRange(
        DateTime.utc(d.year),
        DateTime.utc(d.year + 1),
      ),
    };
  }
}

class StudyReport {
  final totals = <String, int>{};
  final subjects = <String, int>{};
  final difficulties = <String, int>{};
  final ratings = <String, int>{};
  final checks = <String, int>{};
  final trend = <String, int>{};
  int get completed => trend.values.fold(0, (a, b) => a + b);
  double? get rate => (totals['due'] ?? 0) == 0
      ? null
      : (totals['doneDue'] ?? 0) / totals['due']!;
  bool get empty =>
      completed == 0 && totals.values.every((n) => n == 0) && checks.isEmpty;
  void combine(StudyReport other) {
    void add(Map<String, int> target, Map<String, int> source) {
      for (final e in source.entries) {
        target.update(e.key, (n) => n + e.value, ifAbsent: () => e.value);
      }
    }

    add(totals, other.totals);
    add(subjects, other.subjects);
    add(difficulties, other.difficulties);
    add(ratings, other.ratings);
    add(checks, other.checks);
    add(trend, other.trend);
  }
}
