import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../l10n/app_localizations.dart';
import '../ai/ai_settings_page.dart';
import '../exchange/backup_page.dart';
import '../exchange/exchange_page.dart';
import '../focus/focus_page.dart';
import '../library/library_context.dart';
import '../reminders/reminder_settings.dart';
import '../review/domain/scheduler.dart';
import '../review/presentation/plan_form.dart';
import '../stats/report_page.dart';
import '../updates/update_page.dart';
import '../widgets/widget_page.dart';
import 'display_page.dart';
import 'settings.dart';

class SettingsPanel extends ConsumerWidget {
  const SettingsPanel({super.key});
  static const instantSettings = RouteSettings(name: '/settings/instant');

  Future<void> exchange(
    BuildContext context,
    WidgetRef ref,
    bool backup,
  ) async {
    try {
      final c = await ref.read(catalogProvider.future);
      final v = await c.store.vault(c.active);
      if (!context.mounted) return;
      await Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => backup
              ? BackupPage(catalog: c)
              : ExchangePage(
                  vault: v,
                  vaultName: c.choices.firstWhere((e) => e.id == v.id).name,
                ),
        ),
      );
      if (context.mounted) {
        ref.invalidate(catalogProvider);
        notifyLibraryChanged(ref);
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.exFailed)),
        );
      }
    }
  }

  Future<void> openFeature(
    BuildContext context,
    WidgetRef ref,
    bool focus, {
    bool reportsOnly = false,
  }) async {
    try {
      final catalog = await ref.read(catalogProvider.future);
      final vault = await catalog.store.vault(catalog.active);
      if (!context.mounted) return;
      await Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => focus
              ? FocusPage(
                  vault: vault,
                  onChanged: () => notifyLibraryChanged(ref),
                )
              : ReportPage(
                  vault: vault,
                  library: catalog.store,
                  reportsOnly: reportsOnly,
                ),
        ),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.rbFailed)),
        );
      }
    }
  }

  Future<void> applyPlans(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context)!;
    try {
      final catalog = await ref.read(catalogProvider.future);
      final store = (await catalog.store.vault(catalog.active)).schedules;
      final plans = (await store.plans())
          .where((p) => p['status'] == 'active')
          .toList();
      final pending = (await store.tasks(includeSnapshot: false))
          .where((t) => t['status'] == 'pending')
          .toList();
      if (!context.mounted) return;
      if (plans.isEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.calendarEmpty)));
        return;
      }
      final options = await choosePlan(
        context,
        day: dateOnly(DateTime.now()),
        vaultId: catalog.active,
      );
      if (options == null || !context.mounted) return;
      final dates = initialDates(
        options['mode'],
        options['day'],
        offsets: (options['offsets'] as List).cast<int>(),
      );
      final chosen = <String>{};
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) => AlertDialog(
            title: Text(l.rvBatch),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(l.rvBatchPreview),
                  for (final p in plans)
                    CheckboxListTile(
                      title: Text(p['title']),
                      subtitle: Text(
                        "${p['snapshot']}\n${pending.where((t) => t['planId'] == p['id']).map((t) => t['due']).join(', ')} → ${dates.join(', ')}",
                      ),
                      value: chosen.contains(p['id']),
                      onChanged: (yes) => update(() {
                        if (yes == true) {
                          chosen.add(p['id']);
                        } else {
                          chosen.remove(p['id']);
                        }
                      }),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(l.vaultCancel),
              ),
              FilledButton(
                onPressed: chosen.isEmpty
                    ? null
                    : () => Navigator.pop(ctx, true),
                child: Text('${l.vaultConfirm} (${chosen.length})'),
              ),
            ],
          ),
        ),
      );
      if (confirmed != true || !context.mounted) return;
      await store.restartSelected(
        plans.where((p) => chosen.contains(p['id'])).toList(),
        options,
        options['day'],
        const Uuid().v4(),
      );
      if (context.mounted) notifyLibraryChanged(ref);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.rbFailed)));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context)!;
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final themes = {
      ThemeMode.system: strings.system,
      ThemeMode.light: strings.light,
      ThemeMode.dark: strings.dark,
    };
    final languages = <String?, String>{
      null: strings.system,
      'zh': strings.chinese,
      'en': strings.english,
    };
    final colors = Theme.of(context).colorScheme;
    void open(Widget page) {
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          settings: page is AiSettingsPage ? null : instantSettings,
          builder: (_) => page,
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        _Group(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Shortcut(
                  icon: Icons.bar_chart_rounded,
                  color: colors.primary,
                  title: strings.sixStats,
                  onTap: () => openFeature(context, ref, false),
                ),
                _Shortcut(
                  icon: Icons.description_outlined,
                  color: _purple,
                  title: strings.sixReports,
                  onTap: () =>
                      openFeature(context, ref, false, reportsOnly: true),
                ),
                _Shortcut(
                  icon: Icons.timer_outlined,
                  color: _orange,
                  title: strings.sixFocus,
                  onTap: () => openFeature(context, ref, true),
                ),
              ],
            ),
          ],
        ),
        _Group(
          label: strings.appearance,
          children: [
            _ChoiceTile<ThemeMode>(
              icon: Icons.contrast_rounded,
              color: _graphite,
              title: strings.theme,
              value: settings.themeMode,
              choices: themes,
              save: controller.setTheme,
            ),
            _ChoiceTile<String?>(
              icon: Icons.language_rounded,
              color: colors.primary,
              title: strings.language,
              value: settings.languageCode,
              choices: languages,
              save: controller.setLanguage,
            ),
            _SettingRow(
              icon: Icons.text_fields_rounded,
              color: _purple,
              title: strings.displayOptions,
              onTap: () => open(const DisplayPage()),
            ),
          ],
        ),
        _Group(
          label: strings.settingsLearning,
          children: [
            _SettingRow(
              icon: Icons.event_repeat_rounded,
              color: colors.primary,
              title: strings.rvDefaults,
              onTap: () => choosePlan(
                context,
                day: dateOnly(DateTime.now()),
                defaults: true,
              ),
            ),
            _SettingRow(
              icon: Icons.playlist_add_check_rounded,
              color: _teal,
              title: strings.rvBatch,
              onTap: () => applyPlans(context, ref),
            ),
            _SettingRow(
              icon: Icons.notifications_rounded,
              color: _orange,
              title: strings.sixReminders,
              onTap: () => open(const ReminderSettings()),
            ),
            _SettingRow(
              icon: Icons.widgets_rounded,
              color: _purple,
              title: strings.widgetSettings,
              onTap: () => open(const WidgetPage()),
            ),
          ],
        ),
        _Group(
          label: strings.settingsData,
          children: [
            _SettingRow(
              icon: Icons.swap_vert_rounded,
              color: colors.primary,
              title: strings.exExchange,
              onTap: () => exchange(context, ref, false),
            ),
            _SettingRow(
              icon: Icons.restore_rounded,
              color: _teal,
              title: strings.exBackup,
              onTap: () => exchange(context, ref, true),
            ),
            _SettingRow(
              icon: Icons.auto_awesome_rounded,
              color: _purple,
              title: strings.stageAi,
              onTap: () => open(const AiSettingsPage()),
            ),
          ],
        ),
        _Group(
          label: strings.about,
          children: [
            _SettingRow(
              icon: Icons.privacy_tip_outlined,
              color: _teal,
              title: strings.privacyTitle,
              onTap: () => open(
                Scaffold(
                  appBar: AppBar(title: Text(strings.privacyTitle)),
                  body: SafeArea(
                    child: ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        for (final text in [
                          strings.privacyLocal,
                          strings.privacySharing,
                          strings.privacyNetwork,
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Text(
                              text,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            ValueListenableBuilder(
              valueListenable: latestRelease,
              builder: (_, release, _) => _SettingRow(
                icon: Icons.system_update_alt_rounded,
                color: colors.primary,
                title: release?.newer == true
                    ? '${strings.upNew} · ${release!.tag}'
                    : strings.upTitle,
                onTap: () => open(const UpdatePage()),
              ),
            ),
            _SettingRow(
              icon: Icons.description_rounded,
              color: _graphite,
              title: strings.licenses,
              onTap: () => showLicensePage(
                context: context,
                applicationName: strings.appTitle,
                applicationLegalese: '${strings.copyright}\nMIT',
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        Text(
          '${strings.appTitle} · MIT\n${strings.copyright}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: colors.onSurfaceVariant, height: 1.6),
        ),
      ],
    );
  }
}

const _teal = Color(0xff087c73);
const _purple = Color(0xff7352bd);
const _orange = Color(0xffc76016);
const _graphite = Color(0xff566074);

class _Group extends StatelessWidget {
  const _Group({this.label, required this.children});
  final String? label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (label != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 24, 12, 8),
            child: Semantics(
              header: true,
              child: Text(
                label!,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        Material(
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          color: theme.colorScheme.surface,
          child: Column(
            children: [
              for (final (i, child) in children.indexed) ...[
                if (i != 0)
                  Divider(
                    height: 1,
                    thickness: 0.5,
                    indent: 60,
                    color: theme.colorScheme.outlineVariant,
                  ),
                child,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    required this.icon,
    required this.title,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final tint = dark ? Color.lerp(color, Colors.white, 0.38)! : color;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 16),
          child: Column(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tint.withValues(alpha: dark ? 0.18 : 0.10),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Icon(icon, size: 26, color: tint),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.color,
    required this.onTap,
    this.value,
  });
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground =
        ThemeData.estimateBrightnessForColor(color) == Brightness.light
        ? const Color(0xff18181b)
        : Colors.white;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 20, color: foreground),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(title, style: theme.textTheme.bodyLarge),
                  if (value != null)
                    Text(
                      value!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              color: colors.onSurfaceVariant,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _ChoiceTile<T> extends StatelessWidget {
  const _ChoiceTile({
    required this.color,
    required this.icon,
    required this.title,
    required this.value,
    required this.choices,
    required this.save,
  });
  final IconData icon;
  final String title;
  final T value;
  final Map<T, String> choices;
  final Color color;
  final Future<void> Function(T) save;

  Future<void> _choose(BuildContext context) async {
    Future<Object?>? dismissed;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final chosen = await showModalBottomSheet<MapEntry<T, String>>(
      context: context,
      sheetAnimationStyle: reduced
          ? AnimationStyle.noAnimation
          : const AnimationStyle(reverseDuration: Duration(milliseconds: 160)),
      showDragHandle: true,
      useRootNavigator: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          children: [
            Semantics(
              header: true,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ),
            for (final choice in choices.entries)
              ListTile(
                selected: choice.key == value,
                title: Text(choice.value),
                trailing: choice.key == value
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () {
                  dismissed = ModalRoute.of(context)?.completed;
                  Navigator.pop(context, choice);
                },
              ),
          ],
        ),
      ),
    );
    if (chosen == null || chosen.key == value || !context.mounted) return;
    // 等菜单完全收起再取旧主题的最后一帧，避免把遮罩留在过渡画面里。
    if (chosen.key is ThemeMode) await dismissed;
    if (!context.mounted) return;
    try {
      await save(chosen.key);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.saveError)),
      );
    }
  }

  @override
  Widget build(BuildContext context) => _SettingRow(
    icon: icon,
    color: color,
    title: title,
    value: choices[value],
    onTap: () => _choose(context),
  );
}
