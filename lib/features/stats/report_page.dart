import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../library/data/library_store.dart' hide Row;
import 'study_report.dart';

class ReportPage extends StatefulWidget {
  const ReportPage({
    super.key,
    required this.vault,
    this.library,
    this.reportsOnly = false,
    this.clock = DateTime.now,
  });
  final VaultStore vault;
  final LibraryStore? library;
  final bool reportsOnly;
  final DateTime Function() clock;
  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  late DateTime anchor = widget.clock();
  ReportPeriod period = ReportPeriod.day;
  bool all = false;
  ReportRange get range => ReportRange.forDay(anchor, period);
  late Future<StudyReport> report = load();

  Future<StudyReport> load() async {
    final selected = range;
    final today = ReportRange.forDay(widget.clock(), ReportPeriod.day).first;
    final library = widget.library;
    if (!all || library == null) {
      return widget.vault.statistics(selected, today);
    }
    final combined = StudyReport();
    for (final entry in await library.vaults()) {
      final vault = await library.vault(entry['id']);
      combined.combine(await vault.statistics(selected, today));
    }
    return combined;
  }

  void update(VoidCallback change) => setState(() {
    change();
    report = load();
  });
  @override
  void didUpdateWidget(ReportPage old) {
    super.didUpdateWidget(old);
    if (old.vault != widget.vault || old.library != widget.library) {
      report = load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final date = DateFormat.yMMMd(locale);
    final selected = range;
    final last = selected.end.subtract(const Duration(days: 1));
    final periods = {
      ReportPeriod.day: l.reportDay,
      ReportPeriod.week: l.rbWeek,
      ReportPeriod.month: l.rbMonth,
      if (!widget.reportsOnly) ReportPeriod.year: l.reportYear,
    };
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dateLabel = period == ReportPeriod.day
        ? date.format(anchor)
        : '${date.format(selected.start)} – ${date.format(last)}';
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.reportsOnly ? l.sixReports : l.reportStats),
        actions: [
          TextButton(
            onPressed: () => update(() => anchor = widget.clock()),
            child: Text(l.rbToday),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            CupertinoSlidingSegmentedControl<ReportPeriod>(
              groupValue: period,
              thumbColor: colors.surface,
              backgroundColor: colors.onSurface.withValues(alpha: 0.08),
              onValueChanged: (value) {
                if (value != null) update(() => period = value);
              },
              children: {
                for (final e in periods.entries)
                  e.key: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      e.value,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: l.rbPrev,
                    onPressed: () => update(
                      () => anchor = selected.start.subtract(
                        const Duration(days: 1),
                      ),
                    ),
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Text(
                      dateLabel,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: l.rbForward,
                    onPressed: () => update(() => anchor = selected.end),
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
            ),
            if (widget.library != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Material(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: SwitchListTile.adaptive(
                    secondary: Icon(
                      Icons.layers_outlined,
                      color: colors.primary,
                    ),
                    title: Text(l.rbAll),
                    value: all,
                    onChanged: (value) => update(() => all = value),
                  ),
                ),
              ),
            FutureBuilder<StudyReport>(
              future: report,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (snapshot.hasError) {
                  return TextButton(
                    onPressed: () => update(() {}),
                    child: Text(l.retry),
                  );
                }
                final data = snapshot.requireData;
                if (data.empty) {
                  return _Panel(
                    children: [
                      const SizedBox(height: 28),
                      Icon(
                        Icons.bar_chart_rounded,
                        size: 44,
                        color: colors.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        l.reportNone,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 28),
                    ],
                  );
                }
                final totals = data.totals;
                final archiveNames = {
                  'mastered': l.rbMastered,
                  'reinforce': l.stReinforce,
                };
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Summary(data),
                    _Breakdown(l.reportTrend, data.trend, dates: true),
                    _Breakdown(l.reportArchive, {
                      'mastered': totals['mastered'] ?? 0,
                      'reinforce': totals['reinforce'] ?? 0,
                    }, names: archiveNames),
                    _Breakdown(l.reportSubjects, data.subjects),
                    _Breakdown(l.reportDifficulties, data.difficulties),
                    _Breakdown(
                      l.reportChecks,
                      data.checks,
                      names: archiveNames,
                    ),
                    _Breakdown(
                      l.reportRatings,
                      data.ratings,
                      names: {
                        'again': l.rbAgain,
                        'hard': l.rbHard,
                        'good': l.rbGood,
                        'easy': l.rbEasy,
                      },
                      empty: l.reportUnrated,
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surface,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

class _Summary extends StatelessWidget {
  const _Summary(this.data);
  final StudyReport data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final totals = data.totals;
    final rate = data.rate;
    String duration(int milliseconds) {
      final d = Duration(milliseconds: milliseconds);
      return '${d.inMinutes} ${l.reportMinutes} ${d.inSeconds % 60} ${l.reportSeconds}';
    }

    return _Panel(
      children: [
        Text(l.reportDue, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (rate == null)
          Text(
            l.reportNoDue,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          )
        else ...[
          Wrap(
            spacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                NumberFormat.percentPattern(locale).format(rate),
                style: theme.textTheme.headlineLarge?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                "${totals['doneDue'] ?? 0} / ${totals['due']}",
                style: theme.textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: rate,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
          ),
        ],
        const Divider(height: 32),
        for (final entry in {
          l.reportNew: '${totals['new'] ?? 0}',
          l.reportDone: '${data.completed}',
          l.reportLate: '${totals['overdue'] ?? 0}',
          l.reportStudy: duration(totals['study'] ?? 0),
          l.reportReview: duration(totals['review'] ?? 0),
        }.entries)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(
                  entry.key,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                Text(entry.value, style: theme.textTheme.titleSmall),
              ],
            ),
          ),
      ],
    );
  }
}

class _Breakdown extends StatefulWidget {
  const _Breakdown(
    this.label,
    this.values, {
    this.names = const {},
    this.dates = false,
    this.empty,
  });
  final String label;
  final Map<String, int> values;
  final Map<String, String> names;
  final bool dates;
  final String? empty;

  @override
  State<_Breakdown> createState() => _BreakdownState();
}

class _BreakdownState extends State<_Breakdown> {
  int limit = 7;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context)!;
    final keys = widget.values.keys.toList()..sort();
    final maximum = widget.values.values.fold(0, (a, b) => a > b ? a : b);
    final date = DateFormat.yMMMd(
      Localizations.localeOf(context).toLanguageTag(),
    );
    String nameOf(String key) => widget.dates
        ? date.format(DateTime.parse(key))
        : widget.names[key] ?? (key.isEmpty ? l.reportUnset : key);

    return _Panel(
      children: [
        Semantics(
          header: true,
          child: Text(widget.label, style: theme.textTheme.titleMedium),
        ),
        if (keys.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              widget.empty ?? l.reportNone,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final key in keys.take(limit))
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(nameOf(key))),
                      const SizedBox(width: 8),
                      Text(
                        '${widget.values[key]}',
                        style: theme.textTheme.titleSmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ExcludeSemantics(
                    child: LinearProgressIndicator(
                      value: maximum == 0 ? 0 : widget.values[key]! / maximum,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(8),
                      backgroundColor: theme.colorScheme.onSurface.withValues(
                        alpha: 0.08,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (keys.length > limit)
          TextButton(
            onPressed: () => setState(() => limit += 14),
            child: Text(l.kbMore),
          ),
      ],
    );
  }
}
