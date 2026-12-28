import 'dart:convert';

import 'interval_templates.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../settings/settings.dart';
import '../application/plan_defaults.dart';
import '../domain/scheduler.dart';

export '../application/plan_defaults.dart' show PlanOptions;

Future<PlanOptions?> choosePlan(
  BuildContext context, {
  required String day,
  String vaultId = '',
  String subject = '',
  bool defaults = false,
  bool restarting = false,
}) => showDialog<PlanOptions>(
  context: context,
  builder: (_) => _PlanForm(
    day: day,
    vaultId: vaultId,
    subject: subject,
    defaults: defaults,
    restarting: restarting,
  ),
);

class _PlanForm extends ConsumerStatefulWidget {
  const _PlanForm({
    required this.day,
    required this.vaultId,
    required this.subject,
    required this.defaults,
    required this.restarting,
  });
  final String day, vaultId, subject;
  final bool defaults, restarting;
  @override
  ConsumerState<_PlanForm> createState() => _FormState();
}

class _FormState extends ConsumerState<_PlanForm> {
  late String day, mode, policy;
  late TextEditingController offsets, streak, interval;
  String? error;
  bool writing = false;
  late bool optionalRating, longEnabled;
  late String practice;
  late TextEditingController period;
  String get subjectKey => subjectPlanKey(widget.vaultId, widget.subject);
  @override
  void initState() {
    super.initState();
    final v = planDefaults(
      ref.read(sharedPreferencesProvider).getString,
      vaultId: widget.vaultId,
      subject: widget.subject,
    );
    optionalRating = v['optionalRating'];
    longEnabled = v['longEnabled'];
    period = TextEditingController(text: v['longDays'].toString());
    practice = v['practice'];
    day = widget.day;
    mode = planSelection(v);
    policy = v['policy'];
    offsets = TextEditingController(text: (v['offsets'] as List).join(', '));
    streak = TextEditingController(text: v['minStreak'].toString());
    interval = TextEditingController(text: v['minInterval'].toString());
  }

  @override
  void dispose() {
    period.dispose();
    offsets.dispose();
    streak.dispose();
    interval.dispose();
    super.dispose();
  }

  PlanOptions get cycle => planCycle(
    mode,
    offsets.text
        .split(RegExp(r'[,，]'))
        .map((s) => int.tryParse(s.trim()) ?? 0)
        .toList(),
  );
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    List<String>? dates;
    try {
      final settings = cycle;
      dates = initialDates(settings['mode'], day, offsets: settings['offsets']);
    } catch (_) {}
    final valid =
        dates != null &&
        (int.tryParse(period.text) ?? 0) > 0 &&
        (int.tryParse(period.text) ?? 0) <= 36500 &&
        (mode != 'smart' ||
            ((int.tryParse(streak.text) ?? 0) > 0 &&
                (int.tryParse(interval.text) ?? 0) > 0));
    return AlertDialog(
      title: Text(widget.defaults ? l.rvDefaults : l.rvPreview),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: practice,
              decoration: InputDecoration(labelText: l.stPractice),
              items: [
                DropdownMenuItem(value: 'reading', child: Text(l.stRead)),
                DropdownMenuItem(
                  value: 'questions',
                  child: Text(l.stExercises),
                ),
              ],
              onChanged: (v) => setState(() => practice = v!),
            ),
            if (widget.restarting) Text(l.rvRestartHint),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: mode,
              decoration: InputDecoration(labelText: l.rvMode),
              items: [
                for (final e in {
                  'ebbinghaus': l.rvEbbinghaus,
                  'fixed': l.rvFixed,
                  'custom': l.rvCustom,
                  'smart': l.rvSmart,
                }.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => mode = v!),
            ),
            if (mode == 'ebbinghaus') Text(l.rvEbbinghausHint),
            if (mode == 'custom')
              TextField(
                controller: offsets,
                decoration: InputDecoration(
                  labelText: l.rvOffsets,
                  errorText: dates == null ? l.rvInvalid : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
            if (mode == 'custom' && widget.vaultId.isNotEmpty)
              IntervalTemplates(
                vaultId: widget.vaultId,
                offsets: offsets.text,
                onUse: (s) => setState(() => offsets.text = s),
              ),
            if (mode != 'smart')
              SwitchListTile.adaptive(
                title: Text(l.rvOptional),
                value: optionalRating,
                onChanged: (v) => setState(() => optionalRating = v),
              ),
            if (mode == 'smart') ...[
              TextField(
                controller: streak,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l.rvThreshold),
                onChanged: (_) => setState(() {}),
              ),
              TextField(
                controller: interval,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l.rvDays),
                onChanged: (_) => setState(() {}),
              ),
            ],
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: policy,
              decoration: InputDecoration(labelText: l.rvPolicy),
              items: [
                for (final e in {
                  'keep': l.rvKeep,
                  'defer': l.rvPostpone,
                  'recalculate': l.rvRecalc,
                }.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) => setState(() => policy = v!),
            ),
            ExpansionTile(
              title: Text(l.stPeriod),
              children: [
                SwitchListTile.adaptive(
                  title: Text(l.stLongEnabled),
                  value: longEnabled,
                  onChanged: (v) => setState(() => longEnabled = v),
                ),
                TextField(
                  controller: period,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: l.stDays),
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
            if (!widget.defaults)
              ListTile(
                title: Text(l.rvStartDay),
                subtitle: Text(day),
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: DateTime.parse(day),
                    firstDate: DateTime(1),
                    lastDate: DateTime(9999, 12, 31),
                  );
                  if (d != null && mounted) setState(() => day = dateOnly(d));
                },
              ),
            if (widget.defaults)
              Text(l.rvSettingsHint)
            else if (dates != null)
              Text(dates.join(' · ')),
            if (error != null) Text(error!),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: writing ? null : () => Navigator.pop(context),
          child: Text(l.vaultCancel),
        ),
        FilledButton(
          onPressed: !valid || writing
              ? null
              : () async {
                  final values = {
                    ...cycle,
                    'policy': policy,
                    'practice': practice,
                    'longDays': int.parse(period.text),
                    'longEnabled': longEnabled,
                    'optionalRating': optionalRating,
                    'minStreak': int.tryParse(streak.text) ?? 3,
                    'minInterval': int.tryParse(interval.text) ?? 30,
                  };
                  if (widget.defaults) {
                    setState(() => writing = true);
                    try {
                      if (!await ref
                          .read(sharedPreferencesProvider)
                          .setString(
                            widget.subject.isEmpty
                                ? 'review.defaults'
                                : subjectKey,
                            jsonEncode(values),
                          )) {
                        throw StateError('write');
                      }
                    } catch (_) {
                      if (mounted) {
                        setState(() {
                          writing = false;
                          error = l.saveError;
                        });
                      }
                      return;
                    }
                  }
                  if (context.mounted) {
                    Navigator.pop(context, {...values, 'day': day});
                  }
                },
          child: Text(l.vaultConfirm),
        ),
      ],
    );
  }
}
