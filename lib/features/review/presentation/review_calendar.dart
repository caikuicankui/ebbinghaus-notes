import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/scheduler.dart';

typedef ReviewDay = ({int total, int completed});

// 保留原生分页的拖动和速度判断，缩短松手后等待任务刷新的时间。
class _CalendarPhysics extends ScrollPhysics {
  const _CalendarPhysics({super.parent});

  @override
  _CalendarPhysics applyTo(ScrollPhysics? ancestor) =>
      _CalendarPhysics(parent: buildParent(ancestor));

  @override
  SpringDescription get spring => SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 180),
  );
}

class ReviewCalendar extends StatefulWidget {
  const ReviewCalendar({
    super.key,
    required this.days,
    required this.today,
    required this.selected,
    required this.monthly,
    required this.limit,
    this.onSelect,
    this.onPickDate,
  });

  final Map<String, ReviewDay> days;
  final String today, selected;
  final bool monthly;
  final int limit;
  final ValueChanged<String>? onSelect;
  final Future<String?> Function(String)? onPickDate;

  @override
  State<ReviewCalendar> createState() => _CalendarState();
}

class _CalendarState extends State<ReviewCalendar> {
  // 公历 1 年 1 月 1 日为周一。只使用 UTC 日期，避开时区和夏令时。
  static final _first = DateTime.utc(1);
  static final _last = DateTime.utc(9999, 12, 31);
  static const _rowHeight = 56.0;
  static const _legendGap = 12.0;
  static const _duration = Duration(milliseconds: 220);
  late DateTime _date = _parse(widget.selected);
  PageController? _controller;
  int? _destination;
  double _drag = 0;

  DateTime _parse(String day) => DateTime.parse('${day}T00:00:00Z');
  int _index(DateTime date) => widget.monthly
      ? (date.year - 1) * 12 + date.month - 1
      : date.difference(_first).inDays ~/ 7;

  DateTime _pageDate(int index) {
    if (widget.monthly) return DateTime.utc(1 + index ~/ 12, index % 12 + 1);
    final day = _first.add(Duration(days: index * 7 + _date.weekday - 1));
    return day.isAfter(_last) ? _last : day;
  }

  PageController get _pages => _controller ??= PageController(
    initialPage: _index(_date),
    keepPage: false,
  );

  void _resetPages() {
    _controller?.dispose();
    _controller = null;
    _destination = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _resetPages();
  }

  @override
  void didUpdateWidget(ReviewCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected != widget.selected) _date = _parse(widget.selected);
    if (oldWidget.monthly != widget.monthly ||
        (oldWidget.selected != widget.selected &&
            (_controller?.hasClients != true ||
                _pages.page != _index(_date)))) {
      _resetPages();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _step(int delta) {
    final target = (_destination ?? _index(_date)) + delta;
    if (target < 0 || target > _index(_last)) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      widget.onSelect!(dateOnly(_pageDate(target)));
      return;
    }
    _destination = target;
    _pages.animateToPage(
      target,
      duration: _duration,
      curve: Curves.easeOutCubic,
    );
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _destination = null;
    }
    if (notification is ScrollEndNotification) {
      final page = _pages.page!;
      final target = page.round();
      // 只在停稳后更新当天任务，拖动中途折返不改变原来选中的日期。
      if ((page - target).abs() < 0.000001) {
        _destination = null;
        if (target != _index(_date)) {
          widget.onSelect!(dateOnly(_pageDate(target)));
        }
      }
    }
    return false;
  }

  Widget _header(BuildContext context, AppLocalizations strings) {
    final pick = widget.onPickDate;
    final previous = IconButton(
      tooltip: strings.rbPrev,
      icon: const Icon(Icons.chevron_left_rounded),
      onPressed: _index(_date) == 0 ? null : () => _step(-1),
    );
    final month = TextButton(
      onPressed: pick == null
          ? null
          : () async {
              final result = await pick(widget.selected);
              if (result != null && mounted) widget.onSelect!(result);
            },
      child: Text(
        MaterialLocalizations.of(context).formatMonthYear(_date),
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
    final next = IconButton(
      tooltip: strings.rbForward,
      icon: const Icon(Icons.chevron_right_rounded),
      onPressed: _index(_date) == _index(_last) ? null : () => _step(1),
    );
    final today = TextButton(
      onPressed: () {
        if (_destination != null && _pages.hasClients) {
          _pages.jumpToPage(_index(_date));
        }
        widget.onSelect!(widget.today);
      },
      child: Text(strings.rbToday, textAlign: TextAlign.center),
    );
    return LayoutBuilder(
      builder: (context, box) {
        // 两侧翻页按钮各占 48。空间不足时给月份单独一行，保留字号与点击范围。
        final font = MediaQuery.textScalerOf(context).scale(16);
        if (box.maxWidth < 96 + 12 * font) {
          return Column(
            children: [
              month,
              Row(
                children: [
                  previous,
                  Expanded(child: today),
                  next,
                ],
              ),
            ],
          );
        }
        return Row(
          children: [
            previous,
            Expanded(child: month),
            next,
            today,
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppLocalizations.of(context)!;
    final weekdays = MaterialLocalizations.of(context).narrowWeekdays;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final colors = theme.colorScheme;
    return Column(
      children: [
        if (widget.onSelect != null) ...[
          _header(context, strings),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            for (var i = 1; i <= 7; i++)
              Expanded(
                child: Center(
                  child: Text(
                    weekdays[i % 7],
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (reduced)
          _calendar(true)
        else
          AnimatedSize(
            duration: _duration,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _calendar(false),
          ),
        if (widget.onSelect != null) ...[
          Wrap(
            spacing: 16,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _legend(
                context,
                Icons.circle_outlined,
                colors.primary,
                strings.rbPlan,
              ),
              _legend(
                context,
                Icons.check_circle_rounded,
                _success(colors),
                strings.rbDone,
              ),
              _legend(
                context,
                Icons.error_outline_rounded,
                colors.error,
                strings.rbLate,
              ),
            ],
          ),
        ],
      ],
    );
  }

  int _weeks(DateTime date) {
    if (!widget.monthly) return 1;
    final offset = DateTime.utc(date.year, date.month).weekday - 1;
    final days = DateTime.utc(date.year, date.month + 1, 0).day;
    return (offset + days + 6) ~/ 7;
  }

  Widget _calendar(bool reduced) {
    if (widget.onSelect == null) return _grid(_date);
    if (reduced) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (_) => _drag = 0,
        onHorizontalDragUpdate: (details) => _drag += details.delta.dx,
        onHorizontalDragEnd: (details) {
          final speed = details.primaryVelocity ?? 0;
          if (speed.abs() > 400 || _drag.abs() > 48) {
            _step((speed.abs() > 400 ? -speed : -_drag).sign.toInt());
          }
        },
        child: Padding(
          padding: const EdgeInsets.only(bottom: _legendGap),
          child: _grid(_date),
        ),
      );
    }
    return AnimatedBuilder(
      animation: _pages,
      builder: (context, child) {
        final page = _pages.hasClients
            ? _pages.page!
            : _index(_date).toDouble();
        final left = page.floor();
        // 4、5、6 行月份切换时，随滑动进度调整日历高度。
        final rows = lerpDouble(
          _weeks(_pageDate(left)),
          _weeks(_pageDate(page.ceil())),
          page - left,
        )!;
        // 日期格下方的留白也接收拖动，方便单行周历起手。
        return SizedBox(height: rows * _rowHeight + _legendGap, child: child);
      },
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: PageView.builder(
          key: ObjectKey(_pages),
          physics: const _CalendarPhysics(),
          controller: _pages,
          itemCount: _index(_last) + 1,
          itemBuilder: (context, index) => OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: 0,
            maxHeight: _rowHeight * 6,
            child: _grid(_pageDate(index)),
          ),
        ),
      ),
    );
  }

  Widget _grid(DateTime date) {
    final first = widget.monthly ? DateTime.utc(date.year, date.month) : date;
    final monday = first.day + 1 - first.weekday;
    final weeks = _weeks(date);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var w = 0; w < weeks; w++)
          SizedBox(
            height: _rowHeight,
            child: Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: _cell(
                      context,
                      DateTime.utc(date.year, date.month, monday + w * 7 + i),
                      date.month,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _legend(
    BuildContext context,
    IconData icon,
    Color color,
    String text,
  ) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _cell(BuildContext context, DateTime date, int currentMonth) {
    if (date.year < 1 || date.year > 9999) return const SizedBox.shrink();
    final day = dateOnly(date);
    final count = widget.days[day];
    final total = count?.total ?? 0;
    final completed = count?.completed ?? 0;
    final isSelected = widget.selected == day;
    final isToday = day == widget.today;
    final overLimit = widget.limit > 0 && total > widget.limit;
    final isOverdue = day.compareTo(widget.today) < 0 && completed < total;
    final onSelect = widget.onSelect;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final strings = AppLocalizations.of(context)!;
    final (symbol, color) = isOverdue
        ? (Icons.error_outline_rounded, colors.error)
        : completed == total
        ? (Icons.check_circle_rounded, _success(colors))
        : (Icons.circle_outlined, colors.primary);
    final dayColor = isSelected
        ? colors.onPrimary
        : isToday
        ? colors.primary
        : !widget.monthly || date.month == currentMonth
        ? colors.onSurface
        : colors.onSurfaceVariant;
    return Semantics(
      label: [
        MaterialLocalizations.of(context).formatFullDate(date),
        if (isToday) strings.rbToday,
        if (total == 0)
          strings.calendarEmpty
        else
          '${strings.rbDone} $completed / $total',
        if (isOverdue) strings.rbLate,
        if (overLimit) strings.rbExceed,
      ].join(' · '),
      button: onSelect != null,
      selected: isSelected,
      excludeSemantics: true,
      onTap: onSelect == null ? null : () => onSelect(day),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onSelect == null ? null : () => onSelect(day),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            children: [
              AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                height: 32,
                width: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isSelected ? colors.primary : null,
                  border: isToday && !isSelected
                      ? Border.all(color: colors.primary)
                      : null,
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${date.day}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: dayColor,
                      fontWeight: isSelected || isToday
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 18,
                child: total == 0
                    ? null
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(symbol, color: color, size: 11),
                            const SizedBox(width: 2),
                            Text(
                              '$completed/$total${overLimit ? '!' : ''}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: overLimit
                                    ? colors.error
                                    : colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Color _success(ColorScheme colors) => colors.brightness == Brightness.dark
    ? const Color(0xff66d993)
    : const Color(0xff168342);
