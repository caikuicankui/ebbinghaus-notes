import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoTheme, CupertinoThemeData;
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../settings/settings_panel.dart';
import '../library/vault_host.dart';
import '../review/presentation/review_board.dart';

enum NotesSection {
  home('/home', Icons.home_outlined, Icons.home_rounded),
  calendar(
    '/calendar',
    Icons.calendar_today_outlined,
    Icons.calendar_month_rounded,
  ),
  add('/add', Icons.add_rounded, Icons.add_rounded),
  library('/library', Icons.auto_stories_outlined, Icons.auto_stories_rounded),
  me('/me', Icons.person_outline_rounded, Icons.person_rounded);

  const NotesSection(this.path, this.icon, this.activeIcon);
  final String path;
  final IconData icon, activeIcon;

  String title(AppLocalizations strings) => switch (this) {
    home => strings.home,
    calendar => strings.calendar,
    add => strings.add,
    library => strings.library,
    me => strings.me,
  };

  String label(AppLocalizations strings) => switch (this) {
    calendar => strings.navCalendar,
    add => strings.navAdd,
    me => strings.navMe,
    _ => title(strings),
  };
}

class NotesShell extends StatelessWidget {
  const NotesShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    final writing = shell.currentIndex == NotesSection.add.index;
    return Scaffold(
      body: shell,
      bottomNavigationBar: writing ? null : _BottomTabs(shell: shell),
    );
  }
}

class _BottomTabs extends StatelessWidget {
  const _BottomTabs({required this.shell});
  final StatefulNavigationShell shell;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final strings = AppLocalizations.of(context)!;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    return Material(
      color: colors.surface,
      child: SafeArea(
        top: false,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: colors.outlineVariant, width: .6),
            ),
          ),
          child: Row(
            children: [
              for (final section in NotesSection.values)
                Expanded(
                  child: Tooltip(
                    message: section.title(strings),
                    excludeFromSemantics: true,
                    child: _TabItem(
                      section: section,
                      selected: shell.currentIndex == section.index,
                      label: section.label(strings),
                      title: section.title(strings),
                      duration: duration,
                      onTap: () {
                        if (shell.currentIndex == section.index) return;
                        FocusManager.instance.primaryFocus?.unfocus();
                        HapticFeedback.selectionClick();
                        shell.goBranch(section.index);
                      },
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

class _TabItem extends StatelessWidget {
  const _TabItem({
    required this.section,
    required this.selected,
    required this.label,
    required this.title,
    required this.duration,
    required this.onTap,
  });

  final NotesSection section;
  final bool selected;
  final String label, title;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final add = section == NotesSection.add;
    final tint = selected || add ? colors.primary : colors.onSurfaceVariant;
    final icon = add
        ? DecoratedBox(
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
              child: Icon(section.icon, color: colors.onPrimary, size: 29),
            ),
          )
        : AnimatedScale(
            duration: duration,
            scale: selected ? 1.08 : 1,
            curve: Curves.easeOutCubic,
            child: Icon(
              selected ? section.activeIcon : section.icon,
              color: tint,
              size: 25,
            ),
          );
    return Semantics(
      selected: selected,
      button: true,
      label: title,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: 36, child: Center(child: icon)),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 11.5,
                  color: tint,
                  letterSpacing: 0,
                  fontWeight: selected || add
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// 各分支保留自己的 Navigator、滚动位置和输入，离屏时停止内部动画。
class SectionStack extends StatefulWidget {
  const SectionStack({super.key, required this.index, required this.children});
  final int index;
  final List<Widget> children;

  @override
  State<SectionStack> createState() => _SectionStackState();
}

class _SectionStackState extends State<SectionStack> {
  bool returningFromEditor = false;

  @override
  void didUpdateWidget(SectionStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index) {
      returningFromEditor = oldWidget.index == NotesSection.add.index;
    }
  }

  @override
  Widget build(BuildContext context) {
    final index = widget.index;
    final children = widget.children;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final duration = reduced
        ? Duration.zero
        : const Duration(milliseconds: 210);
    // 新页面覆盖旧页面，切换中间帧也有内容。键固定在各分支上，避免重建导航栈。
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final i in [
          for (var i = 0; i < children.length; i++)
            if (i != index) i,
          index,
        ])
          TweenAnimationBuilder<double>(
            key: ValueKey(i),
            tween: Tween(end: i == index ? 1 : 0),
            duration: duration,
            curve: Curves.easeOutCubic,
            builder: (context, value, child) {
              final active = i == index;
              final editor = i == NotesSection.add.index;
              // 新建页退出时会清空输入并立即隐藏。下一页从首帧就要可见。
              final reveal = active && returningFromEditor;
              final distance = reveal ? -12.0 : (editor ? 36.0 : 8.0);
              return Offstage(
                offstage: !active && (value == 0 || editor || reduced),
                child: IgnorePointer(
                  ignoring: !active,
                  child: ExcludeSemantics(
                    excluding: !active,
                    child: Opacity(
                      opacity: reveal ? 1 : value,
                      child: Transform.translate(
                        offset: Offset(0, reduced ? 0 : (1 - value) * distance),
                        child: child,
                      ),
                    ),
                  ),
                ),
              );
            },
            child: TickerMode(
              enabled: i == index,
              child: _SectionTheme(active: i == index, child: children[i]),
            ),
          ),
      ],
    );
  }
}

// 隐藏的导航栈保留上一次显示的配色，重新显示时再同步，避免同时重建五个页面。
class _SectionTheme extends StatefulWidget {
  const _SectionTheme({required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  State<_SectionTheme> createState() => _SectionThemeState();
}

class _SectionThemeState extends State<_SectionTheme> {
  (ThemeData, CupertinoThemeData)? _lastVisible;

  @override
  Widget build(BuildContext context) {
    if (widget.active || _lastVisible == null) {
      _lastVisible = (Theme.of(context), CupertinoTheme.of(context));
    }
    final (material, cupertino) = _lastVisible!;
    return CupertinoTheme(
      data: cupertino,
      child: Theme(data: material, child: widget.child),
    );
  }
}

class SectionPage extends StatelessWidget {
  const SectionPage({super.key, required this.section});
  final NotesSection section;

  @override
  Widget build(BuildContext context) {
    final page = switch (section) {
      NotesSection.home => const ReviewBoard(calendar: false),
      NotesSection.calendar => const ReviewBoard(calendar: true),
      NotesSection.library => const VaultHost(editing: false),
      NotesSection.me => const SettingsPanel(),
      NotesSection.add => const VaultHost(editing: true),
    };
    if (section == NotesSection.add) return page;
    final strings = AppLocalizations.of(context)!;
    final title = section.title(strings);
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        automaticallyImplyLeading: false,
        titleSpacing: 20,
        toolbarHeight: 64,
        title: Text(
          title,
          style: Theme.of(context).textTheme.headlineMedium,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: section == NotesSection.library
            ? const [VaultSwitcher(), SizedBox(width: 12)]
            : null,
      ),
      body: SafeArea(top: false, bottom: false, child: page),
    );
  }
}
