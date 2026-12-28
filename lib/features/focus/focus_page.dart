import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoSlidingSegmentedControl;
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../l10n/app_localizations.dart';
import '../library/data/library_store.dart' as db;

class FocusPage extends StatefulWidget {
  const FocusPage({super.key, required this.vault, this.onChanged});
  final db.VaultStore vault;
  final VoidCallback? onChanged;
  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> with WidgetsBindingObserver {
  final minutes = TextEditingController(text: '25'),
      subject = TextEditingController();
  String mode = 'up', kind = 'study';
  String? item;
  db.Row? record;
  List<db.Row> choices = [];
  Timer? ticker;
  bool loading = true,
      busy = false,
      error = false,
      invalid = false,
      reading = false;
  int generation = 0;
  AppLocalizations get l => AppLocalizations.of(context)!;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
    tick();
  }

  void tick() {
    ticker?.cancel();
    ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!busy && !reading && record?['start'] != null) refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      refresh();
      tick();
    } else {
      ticker?.cancel();
    }
  }

  Future<void> load() async {
    try {
      choices = await widget.vault.focus.items();
      await refresh();
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          error = true;
        });
      }
    }
  }

  Future<void> refresh() async {
    final token = ++generation;
    reading = true;
    try {
      final latest = await widget.vault.focus.current();
      if (mounted && generation == token) {
        setState(() {
          record = latest;
          error = false;
          loading = false;
        });
      }
    } catch (_) {
      if (mounted && generation == token) {
        setState(() {
          error = true;
          loading = false;
        });
      }
    } finally {
      if (generation == token) reading = false;
    }
  }

  Future<void> act(String action) async {
    if (busy) return;
    final n = int.tryParse(minutes.text.trim());
    if (action == 'start' && mode != 'up' && (n == null || n < 1 || n > 1440)) {
      setState(() => invalid = true);
      return;
    }
    setState(() => busy = true);
    ++generation;
    try {
      if (action == 'start') {
        await widget.vault.focus.start(
          id: const Uuid().v4(),
          mode: mode,
          kind: kind,
          minutes: n,
          subject: subject.text.trim().isEmpty ? null : subject.text.trim(),
          itemId: item,
        );
      } else {
        await widget.vault.focus.change(record!['id'], action);
      }
      widget.onChanged?.call();
      await refresh();
    } catch (_) {
      if (mounted) setState(() => error = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    minutes.dispose();
    subject.dispose();
    super.dispose();
  }

  String duration(int ms) {
    final secs = ms ~/ 1000;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(secs ~/ 3600)}:${two(secs ~/ 60 % 60)}:${two(secs % 60)}';
  }

  @override
  Widget build(BuildContext context) {
    final r = record, active = r?['active'] == 1;
    final names = {
      'up': l.focusUp,
      'down': l.focusDown,
      'pomodoro': l.focusPomodoro,
    };
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final paused = active && r!['start'] == null;
    final currentMode = active ? r!['mode'] as String : mode;
    final elapsed = active ? r!['total'] as int : 0;
    final planned = int.tryParse(minutes.text.trim());
    final target = active
        ? r!['target'] as int?
        : mode == 'up' || planned == null || planned < 1 || planned > 1440
        ? null
        : planned * 60000;
    final time = target == null ? elapsed : target - elapsed;
    final subjectName = active ? r!['subject'] as String? : null;
    return Scaffold(
      appBar: AppBar(title: Text(l.focusTitle)),
      body: SafeArea(
        child: loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  if (error)
                    TextButton(onPressed: load, child: Text(l.focusRetry)),
                  if (!active)
                    _ChoiceBar(
                      options: names,
                      value: mode,
                      onChanged: (value) => setState(() {
                        mode = value;
                        if (mode == 'pomodoro') minutes.text = '25';
                        invalid = false;
                      }),
                    ),
                  SizedBox(height: active ? 40 : 24),
                  Center(
                    child: AnimatedContainer(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      width: active ? 296 : 224,
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: CustomPaint(
                          painter: _Dial(
                            elapsed: elapsed,
                            target: target,
                            accent: colors.primary,
                            track: colors.outlineVariant,
                            face: colors.surface,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    paused
                                        ? Icons.pause_rounded
                                        : Icons.timer_outlined,
                                    color: colors.primary,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    currentMode != 'up' && target == null
                                        ? '–:–'
                                        : duration(time),
                                    style: theme.textTheme.displaySmall
                                        ?.copyWith(
                                          fontSize: active ? 48 : 36,
                                          fontWeight: FontWeight.w600,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                  ),
                                  if (active) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      names[currentMode]!,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            color: colors.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (subjectName != null && subjectName.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text(
                        subjectName,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                  if (r?['warning'] == 1)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text(
                        l.focusWarning,
                        style: TextStyle(color: colors.error),
                      ),
                    ),
                  const SizedBox(height: 24),
                  if (active) ...[
                    FilledButton.icon(
                      onPressed: busy
                          ? null
                          : () => act(paused ? 'resume' : 'pause'),
                      icon: Icon(
                        paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                      ),
                      label: Text(paused ? l.focusResume : l.focusPause),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: busy ? null : () => act('finish'),
                      child: Text(l.focusFinish),
                    ),
                  ] else ...[
                    if (mode != 'up') ...[
                      TextField(
                        controller: minutes,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {
                          invalid = false;
                        }),
                        decoration: InputDecoration(
                          prefixIcon: const Icon(Icons.schedule_rounded),
                          labelText: l.focusMinutes,
                          errorText: invalid ? l.focusMinutes : null,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    FilledButton.icon(
                      onPressed: busy ? null : () => act('start'),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(l.focusStart),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _ChoiceBar(
                            options: {
                              'study': l.focusStudy,
                              'review': l.focusReview,
                            },
                            value: kind,
                            onChanged: (value) => setState(() => kind = value),
                          ),
                          const SizedBox(height: 16),
                          TextField(
                            controller: subject,
                            decoration: InputDecoration(
                              labelText: l.focusSubject,
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: item ?? '',
                            isExpanded: true,
                            decoration: InputDecoration(labelText: l.focusItem),
                            items: [
                              DropdownMenuItem(
                                value: '',
                                child: Text(l.focusNone),
                              ),
                              for (final k in choices)
                                DropdownMenuItem<String>(
                                  value: k['id'],
                                  child: Text(
                                    "${k['title']} · ${k['snapshot']}",
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) =>
                                setState(() => item = v == '' ? null : v),
                          ),
                        ],
                      ),
                    ),
                    if (r != null) ...[
                      ListTile(
                        title: Text(l.focusCompleted),
                        subtitle: Text(duration(r['total'])),
                        leading: const Icon(Icons.history_rounded),
                      ),
                      if (r['mode'] == 'pomodoro')
                        ListTile(
                          title: Text(l.focusBreak),
                          subtitle: Text(l.focusBreakHint),
                          leading: const Icon(Icons.coffee_outlined),
                        ),
                    ],
                  ],
                ],
              ),
      ),
    );
  }
}

class _ChoiceBar extends StatelessWidget {
  const _ChoiceBar({
    required this.options,
    required this.value,
    required this.onChanged,
  });
  final Map<String, String> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return CupertinoSlidingSegmentedControl<String>(
      groupValue: value,
      thumbColor: colors.surface,
      backgroundColor: colors.onSurface.withValues(alpha: 0.08),
      onValueChanged: (next) {
        if (next != null) onChanged(next);
      },
      children: {
        for (final option in options.entries)
          option.key: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text(
              option.value,
              style: theme.textTheme.labelMedium,
              textAlign: TextAlign.center,
            ),
          ),
      },
    );
  }
}

class _Dial extends CustomPainter {
  const _Dial({
    required this.elapsed,
    required this.target,
    required this.accent,
    required this.track,
    required this.face,
  });
  final int elapsed;
  final int? target;
  final Color accent, track, face;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 4;
    final paint = Paint()..color = face;
    canvas.drawCircle(center, radius, paint);
    paint
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, paint);
    const turn = math.pi * 2;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    paint.strokeWidth = 1.5;
    for (var i = 0; i < 60; i++) {
      final major = i % 5 == 0;
      canvas.drawLine(
        Offset(0, -radius + 10),
        Offset(0, -radius + (major ? 17 : 13)),
        paint,
      );
      canvas.rotate(turn / 60);
    }
    canvas.restore();
    paint.color = accent;
    if (target != null) {
      final remaining = (1 - elapsed / target!).clamp(0.0, 1.0);
      paint.strokeWidth = 5;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        turn * remaining,
        false,
        paint,
      );
    } else {
      // 正向计时只指示当前秒数，不虚构完成目标。
      final angle = (elapsed % 60000) / 60000 * turn - math.pi / 2;
      final marker = center + Offset.fromDirection(angle, radius);
      paint.style = PaintingStyle.fill;
      canvas.drawCircle(marker, 4, paint);
    }
  }

  @override
  bool shouldRepaint(_Dial old) =>
      elapsed != old.elapsed ||
      target != old.target ||
      accent != old.accent ||
      track != old.track ||
      face != old.face;
}
