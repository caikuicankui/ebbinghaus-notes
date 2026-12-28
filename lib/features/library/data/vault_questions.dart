part of 'library_impl.dart';

const _questionSchema = [
  'CREATE TABLE questions(id TEXT PRIMARY KEY,itemId TEXT NOT NULL REFERENCES items(id) ON DELETE CASCADE,content TEXT NOT NULL)',
  'CREATE INDEX questions_by_item ON questions(itemId)',
];

class _Questions implements QuestionStore {
  _Questions(this.vault);
  final _Vault vault;
  @override
  Future<List<ReviewQuestion>> forItem(String itemId) async => [
    for (final r in await vault.db.rows(
      'SELECT content FROM questions WHERE itemId=? ORDER BY rowid',
      [itemId],
    ))
      ReviewQuestion.fromJson(jsonDecode(r['content'])),
  ];
  @override
  Future<void> save(String itemId, ReviewQuestion question) async {
    if (!question.valid || question.id.isEmpty) {
      throw ArgumentError('invalid question');
    }
    await vault.db.transaction(() async {
      final owner = (await vault.db.rows(
        'SELECT itemId FROM questions WHERE id=?',
        [question.id],
      )).firstOrNull;
      if (owner != null && owner['itemId'] != itemId) {
        throw StateError('question belongs to another item');
      }
      await vault.db.customStatement(
        'INSERT INTO questions(id,itemId,content) VALUES(?,?,?) ON CONFLICT(id) DO UPDATE SET content=excluded.content',
        [question.id, itemId, jsonEncode(question.toJson())],
      );
    });
  }
}
