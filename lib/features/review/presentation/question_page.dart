import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../l10n/app_localizations.dart';
import '../../library/data/library_store.dart' show VaultStore;
import '../data/question_store.dart';

String _type(BuildContext c, QuestionType t) {
  final l = AppLocalizations.of(c)!;
  return [
    l.questionReading,
    l.questionFlashcard,
    l.questionFill,
    l.questionSingle,
    l.questionMultiple,
    l.questionDictation,
  ][t.index];
}

class QuestionPage extends StatefulWidget {
  const QuestionPage({super.key, required this.vault, required this.itemId});
  final VaultStore vault;
  final String itemId;
  @override
  State<QuestionPage> createState() => _QuestionPageState();
}

class _QuestionPageState extends State<QuestionPage> {
  late Future<List<ReviewQuestion>> questions = widget.vault.questions.forItem(
    widget.itemId,
  );
  late Future<String?> practice = loadPractice();
  bool changing = false;
  Future<String?> loadPractice() async {
    final plans = await widget.vault.schedules.plans(itemId: widget.itemId);
    final current = plans
        .where((p) => p['status'] == 'active' || p['status'] == 'paused')
        .firstOrNull;
    return current == null
        ? null
        : (current['settings']['practice'] as String? ?? 'reading');
  }

  Future<void> setPractice(bool enabled) async {
    setState(() => changing = true);
    try {
      await widget.vault.schedules.setPractice(
        widget.itemId,
        enabled ? 'questions' : 'reading',
      );
      if (mounted) setState(() => practice = loadPractice());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.questionCouldNotSaveQuestion,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => changing = false);
    }
  }

  Future<void> edit([ReviewQuestion? q]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _Editor(
          question: q,
          save: (next) => widget.vault.questions.save(widget.itemId, next),
        ),
      ),
    );
    if (changed == true && mounted) {
      setState(() => questions = widget.vault.questions.forItem(widget.itemId));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(AppLocalizations.of(context)!.questionPracticeQuestions),
    ),
    floatingActionButton: FloatingActionButton(
      onPressed: edit,
      tooltip: AppLocalizations.of(context)!.questionAddQuestion,
      child: const Icon(Icons.add),
    ),
    body: Column(
      children: [
        FutureBuilder<String?>(
          future: practice,
          builder: (c, s) {
            if (s.hasError) {
              return Text(
                AppLocalizations.of(c)!.questionCouldNotLoadQuestions,
              );
            }
            if (!s.hasData) return const SizedBox.shrink();
            return Card(
              margin: const EdgeInsets.all(16),
              child: SwitchListTile.adaptive(
                title: Text(AppLocalizations.of(c)!.questionUsePractice),
                value: s.data == 'questions',
                onChanged: changing ? null : setPractice,
              ),
            );
          },
        ),
        Expanded(
          child: FutureBuilder(
            future: questions,
            builder: (c, s) {
              if (s.hasError) {
                return Center(
                  child: Text(
                    AppLocalizations.of(c)!.questionCouldNotLoadQuestions,
                  ),
                );
              }
              if (!s.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (s.data!.isEmpty) {
                return Center(
                  child: Text(
                    AppLocalizations.of(c)!.questionNoPracticeQuestionsYet,
                  ),
                );
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                children: [
                  for (final q in s.data!)
                    Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        title: Text(
                          q.prompt,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(_type(c, q.type)),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => edit(q),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _Editor extends StatefulWidget {
  const _Editor({required this.question, required this.save});
  final ReviewQuestion? question;
  final Future<void> Function(ReviewQuestion) save;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  late final id = widget.question?.id ?? const Uuid().v4();
  late QuestionType type = widget.question?.type ?? QuestionType.reading;
  late String prompt = widget.question?.prompt ?? '',
      reference = widget.question?.reference ?? '';
  late final options = <String, String>{...?widget.question?.options};
  late final correct = <String>{...?widget.question?.correct};
  bool busy = false;
  bool get choice =>
      type == QuestionType.single || type == QuestionType.multiple;
  void ensureOptions() {
    while (options.length < 2) {
      options[const Uuid().v4()] = '';
    }
  }

  Future<void> save() async {
    final q = ReviewQuestion(
      id: id,
      type: type,
      prompt: prompt,
      reference: choice ? '' : reference,
      options: choice ? options : {},
      correct: choice ? correct.toList() : [],
    );
    if (!q.valid) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.questionCompleteThePromptAnswer,
          ),
        ),
      );
      return;
    }
    setState(() => busy = true);
    try {
      await widget.save(q);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.questionCouldNotSaveQuestion,
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: Text(AppLocalizations.of(c)!.questionEditQuestion)),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButton<QuestionType>(
          value: type,
          isExpanded: true,
          items: [
            for (final t in QuestionType.values)
              DropdownMenuItem(value: t, child: Text(_type(c, t))),
          ],
          onChanged: (t) {
            if (t != null) {
              setState(() {
                type = t;
                if (choice) ensureOptions();
                if (t == QuestionType.single && correct.length > 1) {
                  correct.clear();
                }
              });
            }
          },
        ),
        const SizedBox(height: 12),
        TextFormField(
          initialValue: prompt,
          maxLines: null,
          decoration: InputDecoration(
            labelText: AppLocalizations.of(c)!.questionPromptOrReadingText,
          ),
          onChanged: (s) => prompt = s,
        ),
        const SizedBox(height: 12),
        if (!choice && type != QuestionType.reading)
          TextFormField(
            initialValue: reference,
            maxLines: null,
            decoration: InputDecoration(
              labelText: AppLocalizations.of(c)!.questionReferenceAnswer,
            ),
            onChanged: (s) => reference = s,
          ),
        if (choice) ...[
          for (final k in options.keys)
            Row(
              key: ValueKey(k),
              children: [
                Checkbox(
                  semanticLabel: AppLocalizations.of(c)!.questionCorrectChoice,
                  value: correct.contains(k),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      if (type == QuestionType.single) correct.clear();
                      correct.add(k);
                    } else {
                      correct.remove(k);
                    }
                  }),
                ),
                Expanded(
                  child: TextFormField(
                    initialValue: options[k],
                    decoration: InputDecoration(
                      labelText: AppLocalizations.of(c)!.questionChoice,
                    ),
                    onChanged: (s) => options[k] = s,
                  ),
                ),
                IconButton(
                  tooltip: AppLocalizations.of(c)!.questionRemoveChoice,
                  onPressed: options.length < 3
                      ? null
                      : () => setState(() {
                          options.remove(k);
                          correct.remove(k);
                        }),
                  icon: const Icon(Icons.remove_circle_outline),
                ),
              ],
            ),
          TextButton(
            onPressed: () => setState(() => options[const Uuid().v4()] = ''),
            child: Text(AppLocalizations.of(c)!.questionAddChoice),
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: busy ? null : save,
          child: Text(AppLocalizations.of(c)!.questionSave),
        ),
      ],
    ),
  );
}

class QuestionAnswer extends StatefulWidget {
  const QuestionAnswer({
    super.key,
    required this.question,
    required this.value,
    required this.onChanged,
  });
  final ReviewQuestion question;
  final String value;
  final ValueChanged<String> onChanged;
  @override
  State<QuestionAnswer> createState() => _AnswerState();
}

class _AnswerState extends State<QuestionAnswer> {
  late Map<String, dynamic> answer;
  void load() {
    answer = widget.value.isEmpty
        ? {}
        : Map<String, dynamic>.from(jsonDecode(widget.value));
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void didUpdateWidget(QuestionAnswer old) {
    super.didUpdateWidget(old);
    if (old.question.id != widget.question.id) load();
  }

  void update(String key, dynamic value) {
    setState(() => answer[key] = value);
    widget.onChanged(jsonEncode(answer));
  }

  @override
  Widget build(BuildContext c) {
    final q = widget.question,
        selected = Set<String>.from(answer['selected'] ?? []),
        revealed = answer['revealed'] == true;
    final grade = q.grade(answer['text'] ?? '', selected);
    return Column(
      key: ValueKey(q.id),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          q.prompt,
          style: Theme.of(c).textTheme.bodyLarge
              ?.copyWith(fontSize: 18, height: 1.6),
        ),
        if (q.type != QuestionType.reading) const SizedBox(height: 16),
        if (q.type == QuestionType.fill || q.type == QuestionType.dictation)
          TextFormField(
            initialValue: answer['text'] ?? '',
            maxLines: null,
            decoration: InputDecoration(
              labelText: AppLocalizations.of(c)!.questionYourAnswer,
            ),
            onChanged: (s) => update('text', s),
          ),
        if (q.choice)
          for (final o in q.options.entries)
            CheckboxListTile(
              value: selected.contains(o.key),
              title: Text(o.value),
              onChanged: (v) {
                if (q.type == QuestionType.single) selected.clear();
                if (v == true) {
                  selected.add(o.key);
                } else {
                  selected.remove(o.key);
                }
                update('selected', selected.toList());
              },
            ),
        if (q.type != QuestionType.reading)
          TextButton(
            onPressed: () => update('revealed', !revealed),
            child: Text(
              revealed
                  ? AppLocalizations.of(c)!.questionHideAnswer
                  : AppLocalizations.of(c)!.questionShowAnswer,
            ),
          ),
        AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(c)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          alignment: Alignment.topCenter,
          curve: Curves.easeOutCubic,
          child: revealed
              ? Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Theme.of(c).colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        q.choice
                            ? q.correct.map((id) => q.options[id]).join('、')
                            : q.reference,
                      ),
                      if (grade != null)
                        Text(
                          grade
                              ? AppLocalizations.of(c)!.questionCorrect
                              : AppLocalizations.of(c)!.questionIncorrect,
                        ),
                      if (q.type == QuestionType.dictation)
                        Wrap(
                          children: [
                            for (final result in [true, false])
                              ChoiceChip(
                                label: Text(
                                  result
                                      ? AppLocalizations.of(c)!
                                            .questionRecalledCorrectly
                                      : AppLocalizations.of(c)!
                                            .questionNeedsPractice,
                                ),
                                selected: answer['self'] == result,
                                onSelected: (_) => update('self', result),
                              ),
                          ],
                        ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
