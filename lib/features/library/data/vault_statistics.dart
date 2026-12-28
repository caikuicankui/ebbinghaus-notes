part of 'library_impl.dart';

Future<StudyReport> _statistics(
  _Vault v,
  ReportRange range,
  String today,
) => v.db.transaction(() async {
  final report = StudyReport();
  final bounds = [range.first, range.until];
  final db = v.db;
  final notes = await db.rows(
    '''SELECT n.subject,n.difficulty,count(*) amount FROM notes n
  JOIN note_creation_days c ON n.id=c.noteId WHERE n.trashedAt IS NULL AND c.day>=? AND c.day<? GROUP BY n.subject,n.difficulty''',
    bounds,
  );
  for (final row in notes) {
    final amount = row['amount'] as int;
    report.totals.update('new', (n) => n + amount, ifAbsent: () => amount);
    for (final (group, key) in [
      (report.subjects, 'subject'),
      (report.difficulties, 'difficulty'),
    ]) {
      group.update(row[key], (n) => n + amount, ifAbsent: () => amount);
    }
  }
  const joins = _Schedules.joins;
  final tasks = await db.rows(
    """SELECT count(*) due,count(CASE WHEN t.status='completed' THEN 1 END) doneDue,
  count(CASE WHEN t.status='pending' AND t.due<? THEN 1 END) overdue
  $joins JOIN review_tasks t ON t.planId=p.id WHERE n.trashedAt IS NULL AND t.due>=? AND t.due<?
  AND (t.status='completed' OR (p.status='active' AND t.status='pending'))""",
    [today, ...bounds],
  );
  for (final key in ['due', 'doneDue', 'overdue']) {
    report.totals[key] = tasks.single[key];
  }
  final events = await db.rows(
    """SELECT e.localDay,json_extract(e.details,'\$.rating') rating,count(*) amount
  $joins JOIN review_events e ON e.planId=p.id WHERE n.trashedAt IS NULL AND e.action='complete'
  AND e.localDay>=? AND e.localDay<? GROUP BY e.localDay,rating""",
    bounds,
  );
  for (final row in events) {
    final n = row['amount'] as int;
    report.trend.update(row['localDay'], (x) => x + n, ifAbsent: () => n);
    if (row['rating'] != null) {
      report.ratings.update(row['rating'], (x) => x + n, ifAbsent: () => n);
    }
  }
  final archived = await db.rows(
    """SELECT coalesce(a.mastered,1) mastered,count(*) amount $joins
  LEFT JOIN archive_state a ON a.planId=p.id WHERE n.trashedAt IS NULL AND p.status='archived'
  AND p.archiveDay>=? AND p.archiveDay<? GROUP BY coalesce(a.mastered,1)""",
    bounds,
  );
  for (final row in archived) {
    report.totals[row['mastered'] == 1 ? 'mastered' : 'reinforce'] =
        row['amount'];
  }
  final draws = await db.rows(
    """SELECT d.result,count(*) amount $joins JOIN archive_draws d ON d.planId=p.id
  WHERE n.trashedAt IS NULL AND d.localDay>=? AND d.localDay<? AND d.result IN ('mastered','reinforce') GROUP BY d.result""",
    bounds,
  );
  for (final row in draws) {
    report.checks[row['result']] = row['amount'];
  }
  for (final day in await v.focus.days()) {
    final date = day['day'] as String;
    if (date.compareTo(range.first) >= 0 && date.compareTo(range.until) < 0) {
      final ms = day['milliseconds'] as int;
      report.totals.update(day['kind'], (n) => n + ms, ifAbsent: () => ms);
    }
  }
  return report;
});
