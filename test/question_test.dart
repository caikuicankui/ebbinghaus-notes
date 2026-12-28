import 'package:ebbinghaus_notes/features/review/data/question_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('练习判分使用去空格文本或选项 ID 集合', () {
    const fill = ReviewQuestion(
      id: '1',
      type: QuestionType.fill,
      prompt: 'A?',
      reference: ' a ',
    );
    expect(fill.grade('a ', {}), true);
    expect(fill.grade('A', {}), false);
    const multi = ReviewQuestion(
      id: '2',
      type: QuestionType.multiple,
      prompt: 'B?',
      options: {'1': 'same', '2': 'same', '3': 'other'},
      correct: ['1', '2'],
    );
    expect(multi.valid, true);
    expect(multi.grade('', {'2', '1'}), true);
    expect(multi.grade('', {'1', '3'}), false);
    expect(ReviewQuestion.fromJson(multi.toJson()).toJson(), multi.toJson());
    expect(ReviewQuestion.reading('3', 'read').grade('', {}), isNull);
  });
}
