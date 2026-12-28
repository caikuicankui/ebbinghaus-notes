enum QuestionType { reading, flashcard, fill, single, multiple, dictation }

class ReviewQuestion {
  const ReviewQuestion({
    required this.id,
    required this.type,
    required this.prompt,
    this.reference = '',
    this.options = const {},
    this.correct = const [],
  });
  factory ReviewQuestion.reading(String id, String prompt) =>
      ReviewQuestion(id: id, type: QuestionType.reading, prompt: prompt);
  final String id, prompt, reference;
  final QuestionType type;
  final Map<String, String> options;
  final List<String> correct;
  bool get choice =>
      type == QuestionType.single || type == QuestionType.multiple;
  bool get valid =>
      prompt.trim().isNotEmpty &&
      (choice
          ? options.length >= 2 &&
                options.values.every((s) => s.trim().isNotEmpty) &&
                correct.isNotEmpty &&
                correct.toSet().length == correct.length &&
                correct.every(options.containsKey) &&
                (type != QuestionType.single || correct.length == 1)
          : type == QuestionType.reading || reference.trim().isNotEmpty);
  bool? grade(String response, Set<String> selected) {
    if (type == QuestionType.fill) return response.trim() == reference.trim();
    if (choice) {
      return selected.length == correct.length && selected.containsAll(correct);
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'prompt': prompt,
    'reference': reference,
    'options': options,
    'correct': correct,
  };
  factory ReviewQuestion.fromJson(Map<String, dynamic> j) => ReviewQuestion(
    id: j['id'],
    type: QuestionType.values.byName(j['type']),
    prompt: j['prompt'],
    reference: j['reference'],
    options: Map<String, String>.from(j['options']),
    correct: List<String>.from(j['correct']),
  );
}

abstract class QuestionStore {
  Future<List<ReviewQuestion>> forItem(String itemId);
  Future<void> save(String itemId, ReviewQuestion question);
}
