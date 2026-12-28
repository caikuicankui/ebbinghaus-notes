import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/scheduler.dart';

/// 展示最近一次实际学习后的预测。保留率是模型输出，实际完成日期另列。
class RetentionCurve extends StatelessWidget {
  const RetentionCurve({
    super.key,
    required this.plan,
    required this.tasks,
    required this.history,
  });
  final Map<String, dynamic> plan;
  final List<Map<String, dynamic>> tasks, history;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final completions = history
        .where((e) => e['action'] == 'complete')
        .toList();
    final last = completions.lastOrNull;
    final start = (last?['localDay'] ?? plan['learningDay']) as String;
    final model = plan['smart'] as Map<String, dynamic>?;
    final smart = plan['mode'] == 'smart';
    if (smart && model == null) {
      return ListTile(
        title: Text(text.rvEstimate),
        subtitle: Text(text.rvEmptyEvents),
      );
    }
    final pending =
        tasks
            .where((t) => t['status'] == 'pending')
            .map((t) => t['due'] as String)
            .toList()
          ..sort();
    final remaining = pending.isEmpty ? 30 : daysBetween(start, pending.first);
    final halfLife = last == null ? 1 : math.max(1, remaining);
    final horizon = math.max(1, smart ? model!['interval'] as int : remaining);
    final at = smart
        ? DateTime.parse(model!['card']['lastReview'] as String)
        : null;
    double retention(int offset) => smart
        ? smartRetention(model!, at!.add(Duration(days: offset)))
        : estimatedRetention(offset, halfLife);
    final widthDays = math.min(horizon, 365);
    final values = [for (var i = 0; i <= widthDays; i++) retention(i)];
    final color = Theme.of(context).colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(text.rvEstimate, style: Theme.of(context).textTheme.titleMedium),
        Text('${text.rvEvents} · ${last?['localDay'] ?? text.rvEmptyEvents}'),
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: SizedBox(
            height: 96,
            child: CustomPaint(painter: _CurvePainter(values, color)),
          ),
        ),
        Text(
          '${text.rvFuture} · ${[
            for (final i in {0, widthDays ~/ 2, widthDays}) "${addDays(start, i)}  ${(100 * values[i]).round()}%",
          ].join("  /  ")}',
        ),
      ],
    );
  }
}

class _CurvePainter extends CustomPainter {
  _CurvePainter(this.values, this.color);
  final List<double> values;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final axis = Paint()..color = color.withValues(alpha: .3);
    canvas.drawLine(Offset(1, 2), Offset(1, size.height - 2), axis);
    canvas.drawLine(
      Offset(1, size.height - 2),
      Offset(size.width - 1, size.height - 2),
      axis,
    );
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = 1 + (size.width - 2) * i / (values.length - 1);
      final y = 2 + (size.height - 4) * (1 - values[i].clamp(0, 1));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = color;
    for (final metric in path.computeMetrics()) {
      for (double p = 0; p < metric.length; p += 9) {
        canvas.drawPath(
          metric.extractPath(p, math.min(p + 6, metric.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_CurvePainter old) =>
      old.color != color || old.values != values;
}
