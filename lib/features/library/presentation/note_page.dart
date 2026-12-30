import '../data/library_store.dart' as db;

/// 多读一行来判断是否还有下一页。探测行不进入列表，也不计入下一次查询的偏移量。
class NotePage {
  const NotePage._(this.rows, this.hasMore);
  final List<db.Row> rows;
  final bool hasMore;

  static Future<NotePage> load(
    Future<List<db.Row>> Function(int offset, int limit) read, {
    NotePage? previous,
  }) async {
    const size = 50;
    final earlier = previous?.rows ?? const <db.Row>[];
    final page = await read(earlier.length, size + 1);
    return NotePage._([...earlier, ...page.take(size)], page.length > size);
  }
}
