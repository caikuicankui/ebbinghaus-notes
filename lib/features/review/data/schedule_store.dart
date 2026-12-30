typedef ScheduleRow = Map<String, dynamic>;

abstract class ScheduleStore {
  Future<void> restartSelected(
    List<ScheduleRow> plans,
    ScheduleRow settings,
    String day,
    String commandId,
  );
  Future<void> setPractice(String itemId, String practice);
  Future<String> start({
    required String noteId,
    String? itemId,
    required ScheduleRow settings,
    required String learningDay,
    required String commandId,
    bool restart = false,
    String? previousPlanId,
    int? expectedVersion,
    DateTime? at,
  });
  Future<String> saveNoteAndStart(
    ScheduleRow fields, {
    String? draftKey,
    required ScheduleRow settings,
    required String learningDay,
    required String commandId,
    DateTime? at,
  });
  Future<List<ScheduleRow>> plans({
    String? noteId,
    String? itemId,
    bool includeSnapshot = true,
  });
  Future<List<ScheduleRow>> tasks({
    String? planId,
    bool includeSnapshot = true,
  });
  Future<List<ScheduleRow>> widgetCounts();
  Future<List<ScheduleRow>> history(String planId);
  Future<List<ScheduleRow>> tasksForDay(
    String day, {
    bool includeSnapshot = true,
  });
  Future<int> newNotes(String day);
  Future<void> act({
    required String planId,
    required String action,
    required String commandId,
    required int expectedVersion,
    String? taskId,
    String? date,
    String? rating,
    DateTime? at,
    String? localDay,
  });
}
