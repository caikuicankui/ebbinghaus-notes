import '../../../design/inset_group.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../l10n/app_localizations.dart';
import '../../library/data/library_store.dart' as db;
import '../../library/library_context.dart';
import '../application/plan_defaults.dart';
import '../domain/scheduler.dart';
import 'plan_form.dart';
import 'question_page.dart';
import 'retention_curve.dart';

typedef _Round = ({db.Row plan, List<db.Row> tasks, List<db.Row> history});

class PlanPage extends ConsumerStatefulWidget {
  const PlanPage({
    super.key,
    required this.vault,
    required this.note,
    this.itemId,
  });
  final db.VaultStore vault;
  final db.Row note;
  final String? itemId;
  @override
  ConsumerState<PlanPage> createState() => _PlanState();
}

class _PlanState extends ConsumerState<PlanPage> {
  late Future<List<_Round>> data = load();
  bool busy = false;
  String get today => dateOnly(DateTime.now());
  Future<List<_Round>> load() async {
    final store = widget.vault.schedules;
    final plans = await store.plans(
      noteId: widget.note['id'],
      itemId: widget.itemId,
    );
    return [
      for (final p in plans)
        (
          plan: p,
          tasks: await store.tasks(planId: p['id']),
          history: await store.history(p['id']),
        ),
    ];
  }

  Future<void> change(Future<void> Function() work) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await work();
      if (mounted) notifyLibraryChanged(ref);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.rbFailed)),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          data = load();
        });
      }
    }
  }

  Future<void> start([db.Row? prev]) async {
    final date = widget.note['learningDate'] as String?;
    final opt = await choosePlan(
      context,
      day: prev != null || DateTime.tryParse(date ?? '') == null
          ? today
          : date!,
      vaultId: widget.vault.id,
      subject: widget.note['subject'] ?? '',
      restarting: prev != null,
    );
    if (opt == null || !mounted) return;
    await change(() async {
      await widget.vault.schedules.start(
        noteId: widget.note['id'],
        itemId: prev?['itemId'] ?? widget.itemId,
        settings: opt,
        learningDay: opt['day'],
        commandId: const Uuid().v4(),
        restart: prev != null,
        previousPlanId: prev?['id'],
        expectedVersion: prev?['version'],
      );
    });
  }

  Future<void> pause(_Round r) async {
    final l = AppLocalizations.of(context)!;
    final resume = r.plan['status'] == 'paused', day = today;
    final delta = resume ? daysBetween(r.plan['pausedDay'], day) : 0;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(resume ? l.rvResume : l.rvPause),
        content: SingleChildScrollView(
          child: Text(
            [
              for (final t in r.tasks.where((t) => t['status'] == 'pending'))
                resume ? "${t['due']} → ${addDays(t['due'], delta)}" : t['due'],
            ].join('\n'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l.vaultCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l.vaultConfirm),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      await change(
        () => widget.vault.schedules.act(
          planId: r.plan['id'],
          action: resume ? 'resume' : 'pause',
          commandId: const Uuid().v4(),
          expectedVersion: r.plan['version'],
          localDay: day,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final actions = {
      'complete': l.rbComplete,
      'start': l.rvStart,
      'restart': l.rvRestart,
      'pause': l.rvPause,
      'resume': l.rvResume,
      'skip': l.rbSkip,
      'postpone': l.rbMove,
      'defer': l.rvPostpone,
      'close': l.rvRestart,
    };
    return Scaffold(
      appBar: AppBar(title: Text(l.rvPlan)),
      body: FutureBuilder(
        future: data,
        builder: (ctx, s) {
          if (s.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => data = load()),
                child: Text(l.retry),
              ),
            );
          }
          if (!s.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final rounds = s.requireData;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                widget.note['title'],
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (!rounds.any(
                (r) =>
                    r.plan['status'] != 'closed' &&
                    (widget.itemId != null || r.plan['isWhole'] == 1),
              ))
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: FilledButton(
                    onPressed: busy ? null : () => start(),
                    child: Text(l.rvStart),
                  ),
                ),
              if ((widget.note['subject'] ?? '') != '')
                TextButton(
                  onPressed: () => choosePlan(
                    context,
                    day: today,
                    vaultId: widget.vault.id,
                    subject: widget.note['subject'],
                    defaults: true,
                  ),
                  child: Text(l.rvSubject),
                ),
              for (final item in {
                if (widget.itemId != null) widget.itemId!,
                ...rounds.map((r) => r.plan['itemId'] as String),
              })
                TextButton.icon(
                  icon: const Icon(Icons.quiz_outlined),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          QuestionPage(vault: widget.vault, itemId: item),
                    ),
                  ),
                  label: Text(
                    '${l.stQuestions} · ${rounds.where((r) => r.plan['itemId'] == item).firstOrNull?.plan['snapshot'] ?? widget.note['title']}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              for (final r in rounds) ...[
                const SizedBox(height: 16),
                InsetGroup(
                  padding: const EdgeInsets.all(16),
                  spacing: 8,
                  children: [
                    Text(
                      '${r.plan['learningDay']} · ${{'ebbinghaus': l.rvEbbinghaus, 'fixed': l.rvFixed, 'custom': l.rvCustom, 'smart': l.rvSmart}[planSelection(r.plan['settings'])]}',
                    ),
                    Text(
                      r.plan['snapshot'],
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${l.rvNext} · ${r.tasks.where((t) => t['status'] == 'pending').firstOrNull?['due'] ?? '—'}',
                    ),
                    if (r.plan['status'] != 'closed')
                      Wrap(
                        children: [
                          if (r.plan['status'] != 'archived')
                            TextButton(
                              onPressed: busy ? null : () => pause(r),
                              child: Text(
                                r.plan['status'] == 'paused'
                                    ? l.rvResume
                                    : l.rvPause,
                              ),
                            ),
                          TextButton(
                            onPressed: busy ? null : () => start(r.plan),
                            child: Text(l.rvRestart),
                          ),
                        ],
                      ),
                    ExpansionTile(
                      title: Text(
                        '${l.rvDetails} · ${r.tasks.where((t) => t['status'] == 'completed').length} / ${r.tasks.where((t) => t['status'] == 'completed' || t['status'] == 'pending').length}',
                      ),
                      children: [
                        for (final task in r.tasks)
                          ListTile(
                            title: Text(
                              '${(task['node'] as int) + 1} · ${task['due']}',
                            ),
                            subtitle: Text(
                              '${l.rbOriginal} ${task['originalDue']} · ${{'completed': l.rbDone, 'pending': l.rbDue, 'skipped': l.rbSkipped, 'cancelled': l.rvCancelled}[task['status']]}',
                            ),
                          ),
                      ],
                    ),
                    RetentionCurve(
                      plan: r.plan,
                      tasks: r.tasks,
                      history: r.history,
                    ),
                    ExpansionTile(
                      title: Text(l.rvEvents),
                      children: [
                        for (final e in r.history)
                          ListTile(
                            title: Text(actions[e['action']] ?? e['action']),
                            subtitle: Text(e['at']),
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
