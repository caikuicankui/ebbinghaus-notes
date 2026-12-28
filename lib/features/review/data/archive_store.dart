import 'dart:math';

typedef ArchiveRow = Map<String, dynamic>;

abstract class ArchiveStore {
  Future<List<ArchiveRow>> candidates();
  Future<ArchiveRow?> current();
  Future<ArchiveRow?> begin(
    List<String> planIds,
    int count, {
    required bool oldest,
    Random? random,
  });
  Future<void> answer(
    String session,
    String plan,
    bool mastered, {
    Map<String, dynamic>? restart,
    DateTime? at,
  });
  Future<void> setPeriod(String plan, int days, bool enabled);
}

List<String> sampleArchives(
  List<ArchiveRow> rows,
  int count,
  bool oldest,
  Random random,
) {
  if (count < 1) throw ArgumentError.value(count);
  final candidates = {
    for (final row in rows) row['itemId'] as String: row,
  }.values.toList()..shuffle(random);
  if (!oldest) {
    return candidates.take(count).map((r) => r['id'] as String).toList();
  }
  final groups = <String, List<String>>{};
  for (final row in candidates) {
    (groups[row['lastCheck'] as String] ??= []).add(row['id'] as String);
  }
  final days = groups.keys.toList()..sort();
  return days.expand((day) => groups[day]!).take(count).toList();
}
