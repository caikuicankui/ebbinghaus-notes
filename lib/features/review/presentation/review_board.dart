import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;

import 'dart:async';

import 'archive_page.dart';
import 'review_calendar.dart';
import 'study_page.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../l10n/app_localizations.dart';
import '../../library/library_context.dart';
import '../../settings/settings.dart';
import '../data/schedule_store.dart';
import '../domain/scheduler.dart';

typedef _Task = ScheduleRow;
typedef _Data = ({
  List<_Task> tasks,
  List<_Task> plans,
  List<String> failed,
  int added,
  Set<String> unfinished,
});
typedef _Scope = ({String? vault, String day});
final boardClockProvider = Provider<DateTime Function()>((_) => DateTime.now);

final _board = FutureProvider.autoDispose.family<_Data, _Scope>((
  ref,
  scope,
) async {
  ref.watch(libraryRevisionProvider);
  final catalog = await ref.watch(catalogProvider.future);
  final tasks = <_Task>[], plans = <_Task>[], failed = <String>[];
  final unfinished = <String>{};
  var added = 0;
  for (final choice in catalog.choices.where(
    (v) => scope.vault == '*' || v.id == (scope.vault ?? catalog.active),
  )) {
    try {
      final vault = await catalog.store.vault(choice.id);
      if (await vault.sessions.hasActive()) unfinished.add(choice.id);
      final store = vault.schedules;
      final rows = await store.tasksForDay(scope.day, includeSnapshot: false);
      final rounds = await store.plans(includeSnapshot: false);
      added += await store.newNotes(scope.day);
      tasks.addAll(
        rows.map(
          (r) => {
            ...r,
            'vaultId': choice.id,
            'vaultName': choice.name,
            'store': store,
          },
        ),
      );
      plans.addAll(rounds.map((r) => {...r, 'vaultId': choice.id}));
    } catch (_) {
      failed.add(choice.name);
    }
  }
  tasks.sort((a, b) {
    for (final key in ['due', 'vaultId', 'id']) {
      final n = (a[key] as String).compareTo(b[key] as String);
      if (n != 0) return n;
    }
    return 0;
  });
  return (
    tasks: tasks,
    plans: plans,
    added: added,
    failed: failed,
    unfinished: unfinished,
  );
});

bool _pending(_Task t) =>
    t['status'] == 'pending' && t['planStatus'] == 'active';
bool _done(_Task t) => t['status'] == 'completed';

class ReviewBoard extends ConsumerStatefulWidget {
  const ReviewBoard({super.key, required this.calendar});
  final bool calendar;
  @override
  ConsumerState<ReviewBoard> createState() => _BoardState();
}

class _BoardState extends ConsumerState<ReviewBoard>
    with WidgetsBindingObserver {
  String? vault, subject;
  String completion = 'all', phase = 'all';
  late String today, selected;
  bool monthly = true, busy = false;
  Timer? midnight;
  AppLocalizations get l => AppLocalizations.of(context)!;
  void updateClock() {
    final now = ref.read(boardClockProvider)(), day = dateOnly(now);
    if (today != day) {
      setState(() {
        if (selected == today) selected = day;
        today = day;
      });
    }
    midnight?.cancel();
    midnight = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now).abs() +
          const Duration(seconds: 1),
      updateClock,
    );
  }

  @override
  void initState() {
    super.initState();
    today = selected = dateOnly(ref.read(boardClockProvider)());
    WidgetsBinding.instance.addObserver(this);
    updateClock();
  }

  @override
  void dispose() {
    midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) updateClock();
  }

  Future<String?> pickDate(String initial) async {
    final chosen = await showDatePicker(
      context: context,
      initialDate: DateTime.parse(initial),
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
    );
    return chosen == null ? null : dateOnly(chosen);
  }

  Future<String?> choose(String title, Map<String, String> options) =>
      showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(title),
          children: [
            for (final e in options.entries)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, e.key),
                child: Text(e.value),
              ),
          ],
        ),
      );
  Future<void> action(_Task t, _Data data) async {
    if (busy || !_pending(t)) return;
    setState(() => busy = true);
    try {
      final command = await choose(t['title'], {
        'complete': l.rbComplete,
        'skip': l.rbSkip,
        'postpone': l.rbMove,
      });
      if (command == null || !mounted) return;
      final at = ref.read(boardClockProvider)(), day = dateOnly(at);
      String? rating, target;
      if (command == 'complete' &&
          (t['mode'] == 'smart' || t['settings']['optionalRating'] == true)) {
        rating = await choose(l.rbRating, {
          if (t['mode'] != 'smart') 'none': l.rvUnrated,
          'again': l.rbAgain,
          'hard': l.rbHard,
          'good': l.rbGood,
          'easy': l.rbEasy,
        });
        if (rating == null || !mounted) return;
        if (rating == 'none') rating = null;
      }
      if (command == 'skip' || command == 'postpone') {
        target = await pickDate(command == 'skip' ? addDays(day, 1) : t['due']);
        if (target == null || !mounted) return;
      }
      final settings = t['settings'] as Map;
      final impacts = <String>[
        '${t['vaultName']} · ${t['title']}',
        '${l.rbOriginal} · ${t['originalDue']}',
        '${t['due']} → ${target ?? day}',
      ];
      if (command == 'complete' && t['mode'] == 'smart') {
        final p = data.plans.firstWhere(
          (p) => p['id'] == t['planId'] && p['vaultId'] == t['vaultId'],
        );
        final result = rateSmart(
          at: at,
          localDay: day,
          rating: rating!,
          previous: p['smart'],
          minStreak: settings['minStreak'] ?? 3,
          minInterval: settings['minInterval'] ?? 30,
        );
        impacts.add(
          result['archived'] == true
              ? l.rbArchived
              : '${l.rbNext} · ${result['due']}',
        );
      } else if (command == 'complete' &&
          settings['policy'] == 'recalculate' &&
          day.compareTo(t['due']) > 0) {
        final offsets = List<int>.from(settings['offsets'] ?? fixedOffsets);
        for (final other in data.tasks.where(
          (r) =>
              r['vaultId'] == t['vaultId'] &&
              r['planId'] == t['planId'] &&
              _pending(r) &&
              r['node'] > t['node'],
        )) {
          impacts.add(
            "${other['due']} → ${addDays(day, offsets[other['node']] - offsets[t['node']])}",
          );
        }
      }
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l.rbConfirm),
          content: SingleChildScrollView(child: Text(impacts.join('\n'))),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.vaultCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.vaultConfirm),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      await (t['store'] as ScheduleStore).act(
        planId: t['planId'],
        action: command,
        commandId: const Uuid().v4(),
        expectedVersion: t['version'],
        taskId: t['id'],
        date: target,
        rating: rating,
        at: at,
        localDay: day,
      );
      if (mounted) notifyLibraryChanged(ref);
    } catch (_) {
      if (mounted) {
        notifyLibraryChanged(ref);
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.rbFailed)));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> study(
    List<_Task> queue, {
    bool archive = false,
    Set<String> resume = const {},
  }) async {
    try {
      final catalog = await ref.read(catalogProvider.future);
      if (!mounted) return;
      final ids = queue.map((t) => t['vaultId']).toSet();
      final choices = catalog.choices
          .where(
            (c) => vault == '*'
                ? (archive || resume.contains(c.id) || ids.contains(c.id))
                : c.id == (vault ?? catalog.active),
          )
          .toList();
      if (choices.isEmpty) return;
      final id = choices.length == 1
          ? choices.single.id
          : await choose(l.stSelectVault, {
              for (final c in choices) c.id: c.name,
            });
      if (id == null || !mounted) return;
      final store = await catalog.store.vault(id);
      if (!mounted) return;
      await Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          settings: archive
              ? null
              : RouteSettings(name: StudyPage.routeName(id)),
          builder: (_) => archive
              ? ArchivePage(vault: store)
              : StudyPage(
                  vault: store,
                  onCompleted: () {
                    if (mounted) notifyLibraryChanged(ref);
                  },
                  taskIds: queue
                      .where((t) => t['vaultId'] == id)
                      .map((t) => t['id'] as String)
                      .toList(),
                ),
        ),
      );
      if (mounted) notifyLibraryChanged(ref);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.rbFailed)));
      }
    }
  }

  Future<void> limits() async {
    final prefs = ref.read(sharedPreferencesProvider);
    int? a = prefs.getInt('review.limit.tasks') ?? 0,
        b = prefs.getInt('review.limit.new') ?? 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) => AlertDialog(
          title: Text(l.rbLimits),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.rbUnlimited),
              const SizedBox(height: 12),
              for (final first in [true, false])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextFormField(
                    key: ValueKey(first),
                    initialValue: (first ? a : b) == 0
                        ? ''
                        : '${first ? a : b}',
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: first ? l.rbReviewLimit : l.rbNewLimit,
                    ),
                    onChanged: (s) => change(() {
                      final v = s.isEmpty ? 0 : int.tryParse(s);
                      if (first) {
                        a = v;
                      } else {
                        b = v;
                      }
                    }),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.vaultCancel),
            ),
            FilledButton(
              onPressed: (a ?? -1) < 0 || (b ?? -1) < 0
                  ? null
                  : () => Navigator.pop(ctx, true),
              child: Text(l.vaultConfirm),
            ),
          ],
        ),
      ),
    );
    if (ok == true && mounted) {
      await prefs.setInt('review.limit.tasks', a!);
      await prefs.setInt('review.limit.new', b!);
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final cat = ref.watch(catalogProvider);
    final opts = cat.asData?.value.choices ?? [];
    final validVault = opts.any((e) => e.id == vault) || vault == '*'
        ? vault
        : null;
    final scope = (vault: validVault, day: today);
    final state = ref.watch(_board(scope));
    return state.when(
      error: (_, _) => Center(
        child: TextButton(
          onPressed: () => ref.invalidate(_board(scope)),
          child: Text(l.retry),
        ),
      ),
      loading: () => const Center(child: CircularProgressIndicator()),
      data: (d) {
        final all = d.tasks.where((t) => _pending(t) || _done(t)).toList();
        final current = all.where((t) => t['due'] == today).toList();
        final overdue = all
            .where(
              (t) => _pending(t) && (t['due'] as String).compareTo(today) < 0,
            )
            .toList();
        final subjectNames = {
          for (final t in all)
            if ((t['subject'] ?? '') != '')
              '${t['vaultId']}/${t['subject']}':
                  '${t['vaultName']} · ${t['subject']}',
        };
        final filtered = all
            .where(
              (t) =>
                  (subject == null ||
                      subject == '${t['vaultId']}/${t['subject']}') &&
                  (phase == 'all' || phase == t['planStatus']) &&
                  (completion == 'all' || completion == t['status']),
            )
            .toList();
        final day = widget.calendar ? selected : today;
        final visible = (widget.calendar ? filtered : all)
            .where((t) => t['due'] == day)
            .toList();
        final prefs = ref.watch(sharedPreferencesProvider);
        final reviewLimit = prefs.getInt('review.limit.tasks') ?? 0,
            newLimit = prefs.getInt('review.limit.new') ?? 0;
        final queue = [...overdue, ...current.where(_pending)];
        final completed = current.where(_done).length;
        final days = <String, ReviewDay>{};
        for (final task in widget.calendar ? filtered : all) {
          final due = task['due'] as String;
          final count = days[due] ?? (completed: 0, total: 0);
          days[due] = (
            total: count.total + 1,
            completed: count.completed + (_done(task) ? 1 : 0),
          );
        }
        final loc = MaterialLocalizations.of(context);
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final exceeded =
            (reviewLimit > 0 && visible.length > reviewLimit) ||
            (newLimit > 0 && today == day && d.added > newLimit);
        final hasFilters =
            subject != null || phase != 'all' || completion != 'all';
        final scopes = {
          '': l.rbActive,
          '*': l.rbAll,
          for (final option in opts) option.id: option.name,
        };
        final modes = {true: l.rbMonth, false: l.rbWeek};
        // 分段控件按单行计算高度。窄屏大字时另起一行，允许按钮文字换行。
        final splitModes =
            widget.calendar &&
            (MediaQuery.disableAnimationsOf(context) ||
                MediaQuery.sizeOf(context).width <
                    112 + 18 * MediaQuery.textScalerOf(context).scale(15));
        final grid = ReviewCalendar(
          days: days,
          selected: day,
          today: today,
          monthly: widget.calendar && monthly,
          limit: reviewLimit,
          onPickDate: widget.calendar ? pickDate : null,
          onSelect: widget.calendar
              ? (day) => setState(() => selected = day)
              : null,
        );

        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.list(
                children: [
                  Row(
                    children: [
                      if (!widget.calendar) ...[
                        Expanded(
                          child: Text(
                            loc.formatMediumDate(DateTime.parse(today)),
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: validVault ?? '',
                            isExpanded: true,
                            alignment: widget.calendar
                                ? AlignmentDirectional.centerStart
                                : AlignmentDirectional.centerEnd,
                            borderRadius: BorderRadius.circular(16),
                            icon: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 20,
                              color: colors.primary,
                            ),
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colors.primary,
                            ),
                            selectedItemBuilder: (context) => [
                              for (final name in scopes.values)
                                Align(
                                  alignment: widget.calendar
                                      ? AlignmentDirectional.centerStart
                                      : AlignmentDirectional.centerEnd,
                                  child: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            items: [
                              for (final entry in scopes.entries)
                                DropdownMenuItem(
                                  value: entry.key,
                                  child: Text(
                                    entry.value,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (s) => setState(() {
                              vault = s == '' ? null : s;
                              subject = null;
                            }),
                          ),
                        ),
                      ),
                      if (widget.calendar && !splitModes) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: CupertinoSlidingSegmentedControl<bool>(
                              groupValue: monthly,
                              thumbColor: colors.surface,
                              backgroundColor: colors.surfaceContainerHighest,
                              children: {
                                for (final entry in modes.entries)
                                  entry.key: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    child: Text(
                                      entry.value,
                                      style: theme.textTheme.titleSmall,
                                    ),
                                  ),
                              },
                              onValueChanged: (v) {
                                if (v != null) setState(() => monthly = v);
                              },
                            ),
                          ),
                        ),
                      ],
                      IconButton(
                        onPressed: limits,
                        tooltip: l.rbLimits,
                        icon: const Icon(Icons.tune_rounded, size: 21),
                      ),
                    ],
                  ),
                  if (splitModes) _modeButtons(modes),
                  if (d.failed.isNotEmpty)
                    TextButton.icon(
                      icon: const Icon(Icons.refresh_rounded),
                      onPressed: () => ref.invalidate(_board(scope)),
                      label: Text('${l.rbPartial} · ${d.failed.join(', ')}'),
                    ),
                  if (widget.calendar) ...[
                    const SizedBox(height: 8),
                    _panel(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
                      child: grid,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 4,
                      children: [
                        _filter(subject ?? '', {
                          '': l.rbSubjects,
                          ...subjectNames,
                        }, (v) => subject = v.isEmpty ? null : v),
                        _filter(completion, {
                          'all': l.rbAllStates,
                          'pending': l.rbDue,
                          'completed': l.rbDone,
                        }, (v) => completion = v),
                        _filter(phase, {
                          'all': l.rbState,
                          'active': l.rbLearning,
                          'archived': l.rbArchived,
                        }, (v) => phase = v),
                      ],
                    ),
                  ] else ...[
                    _summary(
                      current.length,
                      completed,
                      overdue.length,
                      queue,
                      d.unfinished,
                    ),
                    _sectionHeader(
                      l.uiWeekOverview,
                      action: IconButton(
                        icon: const Icon(
                          Icons.calendar_month_outlined,
                          size: 21,
                        ),
                        tooltip: l.viewCalendar,
                        onPressed: () => context.go('/calendar'),
                      ),
                    ),
                    _panel(
                      padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
                      child: grid,
                    ),
                  ],
                  if (exceeded)
                    TextButton.icon(
                      icon: const Icon(Icons.info_outline_rounded),
                      onPressed: limits,
                      label: Text(l.rbExceed),
                    ),
                  if (widget.calendar || visible.isNotEmpty)
                    _sectionHeader(
                      widget.calendar
                          ? loc.formatMediumDate(DateTime.parse(day))
                          : l.uiTodayTasks,
                      count: visible.length,
                    ),
                  if (widget.calendar && visible.isEmpty)
                    _panel(
                      child: Column(
                        children: [
                          Icon(
                            Icons.event_note_outlined,
                            size: 32,
                            color: colors.onSurfaceVariant,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            l.calendarEmpty,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          if (hasFilters)
                            TextButton(
                              onPressed: () => setState(() {
                                subject = null;
                                completion = phase = 'all';
                              }),
                              child: Text(l.kbClear),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            _taskList(visible, d),
            if (!widget.calendar && overdue.isNotEmpty) ...[
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverToBoxAdapter(
                  child: _sectionHeader(l.rbLate, count: overdue.length),
                ),
              ),
              _taskList(overdue, d),
            ],
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverList.list(
                children: [
                  if (!widget.calendar) ...[
                    _sectionHeader(l.uiOverview),
                    _panel(
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                        horizontal: 8,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _stat(l.rbNew, d.added),
                          _stat(
                            l.rbMastered,
                            d.plans
                                .where(
                                  (p) =>
                                      p['status'] == 'archived' &&
                                      p['mastered'] != 0,
                                )
                                .length,
                          ),
                          _stat(
                            l.stReinforce,
                            d.plans
                                .where(
                                  (p) =>
                                      p['status'] == 'archived' &&
                                      p['mastered'] == 0,
                                )
                                .length,
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _modeButtons(Map<bool, String> modes) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          for (final mode in modes.entries)
            Expanded(
              child: Semantics(
                selected: monthly == mode.key,
                child: TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    backgroundColor: monthly == mode.key
                        ? colors.surface
                        : null,
                    foregroundColor: colors.onSurface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                    textStyle: theme.textTheme.titleSmall,
                  ),
                  onPressed: () => setState(() => monthly = mode.key),
                  child: Text(mode.value, textAlign: TextAlign.center),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _summary(
    int total,
    int completed,
    int late,
    List<_Task> queue,
    Set<String> unfinished,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final resume = unfinished.isNotEmpty;
    final ready = queue.isNotEmpty || resume;
    final ratio = total == 0 ? 0.0 : completed / total;
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.rbProgress,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (total == 0)
                      Text(
                        l.homeEmpty,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    else
                      Text(
                        '$completed / $total',
                        style: theme.textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 16,
                      runSpacing: 4,
                      children: [
                        Text(
                          '${l.rbDue} ${total - completed}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        Text(
                          '${l.rbLate} $late',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: late > 0
                                ? colors.error
                                : colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (total == 0)
                CircleAvatar(
                  radius: 34,
                  backgroundColor: colors.primary.withValues(alpha: 0.09),
                  child: Icon(
                    Icons.auto_stories_rounded,
                    size: 32,
                    color: colors.primary,
                  ),
                )
              else
                ExcludeSemantics(
                  child: SizedBox.square(
                    dimension: 74,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween(end: ratio),
                          duration: MediaQuery.disableAnimationsOf(context)
                              ? Duration.zero
                              : const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          builder: (_, progress, _) => SizedBox.square(
                            dimension: 68,
                            child: CircularProgressIndicator(
                              value: progress,
                              strokeCap: StrokeCap.round,
                              strokeWidth: 7,
                              backgroundColor: colors.primary.withValues(
                                alpha: 0.11,
                              ),
                              color: colors.primary,
                            ),
                          ),
                        ),
                        if (ratio == 1)
                          Icon(
                            Icons.check_rounded,
                            color: colors.primary,
                            size: 32,
                          )
                        else
                          Padding(
                            padding: const EdgeInsets.all(10),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${(ratio * 100).floor()}%',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          if (ready) ...[
            FilledButton.icon(
              onPressed: busy
                  ? null
                  : () => resume ? study([], resume: unfinished) : study(queue),
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(resume ? l.stResume : l.rbStart),
            ),
            const SizedBox(height: 8),
          ],
          LayoutBuilder(
            builder: (context, box) {
              final add = ready
                  ? TextButton.icon(
                      onPressed: () => context.go('/add'),
                      icon: const Icon(Icons.add_rounded),
                      label: Text(l.add, textAlign: TextAlign.center),
                    )
                  : FilledButton.icon(
                      onPressed: () => context.go('/add'),
                      icon: const Icon(Icons.add_rounded),
                      label: Text(l.add, textAlign: TextAlign.center),
                    );
              final check = TextButton.icon(
                onPressed: () => study([], archive: true),
                icon: const Icon(Icons.shuffle_rounded, size: 20),
                label: Text(l.stCheck, textAlign: TextAlign.center),
              );
              final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
              if (box.maxWidth < 272 * scale) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [add, check],
                );
              }
              return Row(
                children: [
                  Expanded(child: add),
                  const SizedBox(width: 8),
                  Expanded(child: check),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _filter(
    String value,
    Map<String, String> labels,
    ValueChanged<String> set,
  ) => TextButton.icon(
    iconAlignment: IconAlignment.end,
    icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 16),
    label: Text(
      labels[value] ?? labels.values.first,
      overflow: TextOverflow.ellipsis,
    ),
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      foregroundColor: value == '' || value == 'all'
          ? Theme.of(context).colorScheme.onSurfaceVariant
          : null,
    ),
    onPressed: () async {
      final result = await choose(l.rbFilter, labels);
      if (result != null && mounted) setState(() => set(result));
    },
  );

  Widget _panel({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(20),
  }) => Material(
    color: Theme.of(context).colorScheme.surface,
    borderRadius: BorderRadius.circular(20),
    child: Padding(padding: padding, child: child),
  );

  Widget _sectionHeader(String title, {int? count, Widget? action}) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        top: action == null ? 24 : 8,
        bottom: action == null ? 12 : 0,
      ),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          if (count != null)
            Text(
              '$count',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ?action,
        ],
      ),
    );
  }

  Widget _stat(String label, int count) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Text(
            '$count',
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _taskList(List<_Task> tasks, _Data data) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const radius = Radius.circular(16);
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList.builder(
        itemCount: tasks.length,
        itemBuilder: (context, index) {
          final task = tasks[index];
          final done = _done(task);
          final late = !done && (task['due'] as String).compareTo(today) < 0;
          final status = done
              ? l.rbHistory
              : late
              ? l.rbLate
              : l.rbPlan;
          final top = index == 0 ? radius : Radius.zero;
          final bottom = index == tasks.length - 1 ? radius : Radius.zero;
          return Material(
            color: colors.surface,
            borderRadius: BorderRadius.vertical(top: top, bottom: bottom),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                if (index > 0) const Divider(indent: 56, height: 1),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  leading: Icon(
                    done
                        ? Icons.check_circle_rounded
                        : late
                        ? Icons.error_outline_rounded
                        : Icons.circle_outlined,
                    color: done
                        ? _successColor
                        : late
                        ? colors.error
                        : colors.primary,
                  ),
                  title: Text(
                    task['title'],
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    [
                      task['vaultName'],
                      '$status ${task['due']}',
                      if (done && task['completedDay'] != null)
                        '${l.rbActual} ${task['completedDay']}',
                    ].join(' · '),
                  ),
                  trailing: done
                      ? null
                      : const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: busy || !_pending(task)
                      ? null
                      : () => action(task, data),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Color get _successColor => Theme.of(context).brightness == Brightness.dark
      ? const Color(0xff66d993)
      : const Color(0xff168342);
}
