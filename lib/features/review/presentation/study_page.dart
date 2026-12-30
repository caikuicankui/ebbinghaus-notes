import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../editor/note_preview.dart';
import '../../library/data/library_store.dart' as data;
import '../data/question_store.dart';
import 'question_page.dart';

class StudyPage extends StatefulWidget {
  const StudyPage({
    super.key,
    required this.vault,
    required this.taskIds,
    required this.onCompleted,
  });
  static String routeName(String vaultId) => '/study/$vaultId';
  final VoidCallback onCompleted;
  final data.VaultStore vault;
  final List<String> taskIds;
  @override
  State<StudyPage> createState() => _StudyState();
}

class _StudyState extends State<StudyPage> {
  data.Row? session;
  bool busy = true, failed = false;
  String? rating;
  Future<void> writes = Future.value();
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    try {
      final row = session == null
          ? await widget.vault.sessions.open(widget.taskIds)
          : await widget.vault.sessions.load(session!['id']);
      if (mounted) {
        setState(() {
          session = row;
          busy = false;
          failed = false;
          rating = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          failed = true;
          busy = false;
        });
      }
    }
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await writes;
      await action();
      await refresh();
    } catch (_) {
      await refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.rbFailed)),
        );
      }
    }
  }

  Future<void> original(String noteId) async {
    final n = await widget.vault.note(noteId);
    if (!mounted) return;
    if (n == null || n['trashedAt'] != null) {
      await refresh();
      return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(n['title'])),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [NotePreview(vault: widget.vault, body: n['body'])],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final s = session, c = s?['card'] as data.Row?;
    final theme = Theme.of(context);
    final content = <Widget>[
      if ((s?['external'] ?? 0) > 0)
        Text('${t.studyCompletedElsewhere} · ${s!['external']}'),
      if ((s?['unavailable'] ?? 0) > 0)
        Text('${t.studyNoLongerAvailable} · ${s!['unavailable']}'),
    ];
    if (failed) {
      content.add(TextButton(onPressed: refresh, child: Text(t.rbFailed)));
    } else if (busy && s == null) {
      content.add(const LinearProgressIndicator());
    } else if (c == null) {
      content.add(
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
            child: Column(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 54,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  t.studyNoCardsLeftToReview,
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    MaterialLocalizations.of(context).closeButtonLabel,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } else {
      final id = s!['id'] as String, task = c['taskId'] as String;
      final i = c['position'] as int, qs = c['questions'] as List;
      final q = ReviewQuestion.fromJson(qs[i]);
      final store = widget.vault.sessions;
      final progress =
          (s['total'] - s['remaining'] + i / qs.length) / s['total'];
      content.addAll([
        Text(
          '${t.studyTask} ${s['total'] - s['remaining'] + 1}/${s['total']} · ${t.studyQuestion} ${i + 1}/${qs.length}',
        ),
        const SizedBox(height: 10),
        TweenAnimationBuilder<double>(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 240),
          tween: Tween(end: progress as double),
          builder: (_, value, _) =>
              LinearProgressIndicator(value: value, minHeight: 6),
        ),
        const SizedBox(height: 24),
        Text(c['title'], style: theme.textTheme.headlineSmall),
        const SizedBox(height: 12),
        if (c['missingQuestions'] == 1) Text(t.studyThisItemHasNoPractice),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: QuestionAnswer(
              key: ValueKey((task, q.id)),
              question: q,
              value: c['answers'][q.id] ?? '',
              onChanged: (value) {
                writes = writes.then((_) => store.draft(id, task, i, value));
                writes.catchError((Object _) {
                  if (mounted) setState(() => failed = true);
                });
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.end,
          children: [
            if (i > 0)
              TextButton(
                onPressed: () => run(() => store.position(id, task, i - 1)),
                child: Text(t.studyPreviousQuestion),
              ),
            if (i + 1 < qs.length)
              FilledButton(
                onPressed: () => run(() => store.position(id, task, i + 1)),
                child: Text(t.studyNextQuestion),
              ),
          ],
        ),
        if (i + 1 == qs.length) ...[
          if (c['mode'] == 'smart' || c['optionalRating'] == 1)
            Text(t.rbRating, style: theme.textTheme.titleMedium),
          if (c['mode'] == 'smart' || c['optionalRating'] == 1)
            Wrap(
              spacing: 8,
              children: [
                for (final entry in {
                  'again': t.rbAgain,
                  'hard': t.rbHard,
                  'good': t.rbGood,
                  'easy': t.rbEasy,
                }.entries)
                  ChoiceChip(
                    label: Text(entry.value),
                    selected: rating == entry.key,
                    onSelected: (v) =>
                        setState(() => rating = v ? entry.key : null),
                  ),
              ],
            ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: c['mode'] == 'smart' && rating == null
                ? null
                : () => run(() async {
                    await store.complete(
                      id,
                      task,
                      c['version'],
                      rating: rating,
                    );
                    if (mounted) widget.onCompleted();
                  }),
            child: Text(t.rbComplete),
          ),
        ],
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton(
              onPressed: () => original(c['noteId']),
              child: Text(t.studyViewOriginalNote),
            ),
            if (s['remaining'] > 1)
              TextButton(
                onPressed: () => run(() => store.moveLast(id, task)),
                child: Text(t.studyMoveCardToEnd),
              ),
            TextButton(
              onPressed: () async {
                await writes;
                if (context.mounted) Navigator.pop(context);
              },
              child: Text(t.studyPauseReview),
            ),
          ],
        ),
      ]);
    }
    return Scaffold(
      appBar: AppBar(title: Text(t.studyStudySession)),
      body: SafeArea(
        top: false,
        child: AbsorbPointer(
          absorbing: busy,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: content,
          ),
        ),
      ),
    );
  }
}
