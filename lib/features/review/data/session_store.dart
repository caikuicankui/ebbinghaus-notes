typedef SessionRow = Map<String, dynamic>;

abstract class SessionStore {
  Future<bool> hasActive();

  /// An empty list resumes the most recent unfinished queue.
  Future<SessionRow?> open(List<String> taskIds);
  Future<SessionRow> load(String sessionId);
  Future<void> draft(
    String sessionId,
    String taskId,
    int position,
    String value,
  );
  Future<void> position(String sessionId, String taskId, int position);
  Future<void> moveLast(String sessionId, String taskId);
  Future<void> complete(
    String sessionId,
    String taskId,
    int version, {
    String? rating,
    DateTime? at,
  });
}
