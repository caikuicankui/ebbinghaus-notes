import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/inset_group.dart';
import '../../l10n/app_localizations.dart';
import '../library/library_context.dart';
import '../settings/settings.dart';
import 'reminder_platform.dart';
import 'reminder_sync.dart';

class ReminderSettings extends ConsumerStatefulWidget {
  const ReminderSettings({super.key});
  @override
  ConsumerState<ReminderSettings> createState() => _ReminderSettingsState();
}

class _ReminderSettingsState extends ConsumerState<ReminderSettings> {
  bool? granted;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    check();
  }

  Future<void> check() async {
    try {
      final allowed = await ReminderPlatform.permission();
      if (mounted) setState(() => granted = allowed);
    } catch (_) {
      if (mounted) setState(() => granted = false);
    }
  }

  Future<void> change(String key, Object value) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      if (key == 'enabled' && value == true) {
        if (await enablePlanRemindersOnce(prefs)) {
          granted = await ReminderPlatform.permission();
          if (mounted) notifyLibraryChanged(ref);
          return;
        }
        granted = await ReminderPlatform.requestPermission();
      }
      final ok = value is bool
          ? await prefs.setBool('reminder.$key', value)
          : await prefs.setInt('reminder.$key', value as int);
      if (!ok) throw StateError('preferences');
      if (mounted) notifyLibraryChanged(ref);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.saveError)),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!,
        prefs = ref.watch(sharedPreferencesProvider);
    final enabled = prefs.getBool('reminder.enabled') ?? false;
    return Scaffold(
      appBar: AppBar(title: Text(l.sixReminders)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: SwitchListTile.adaptive(
              title: Text(l.sixEnable),
              value: enabled,
              onChanged: busy ? null : (v) => change('enabled', v),
            ),
          ),
          const SizedBox(height: 16),
          InsetGroup(
            dividers: true,
            children: [
              for (final e in {
                'due': l.sixDue,
                'daily': l.sixDaily,
                'overdue': l.sixOverdue,
                'archive': l.sixLong,
                'focus': l.sixTimer,
                'task': l.sixItem,
                'sound': l.sixSound,
                'vibrate': l.sixVibrate,
                'quiet': l.sixQuiet,
              }.entries)
                SwitchListTile.adaptive(
                  title: Text(e.value),
                  value: reminderOption(prefs, e.key),
                  onChanged: busy || !enabled ? null : (v) => change(e.key, v),
                ),
            ],
          ),
          if (enabled && granted == false)
            TextButton(
              onPressed: () => change('enabled', true),
              child: Text(l.sixDenied),
            ),
          const SizedBox(height: 16),
          InsetGroup(
            dividers: true,
            children: [
              for (final e in {
                'minute': l.sixTime,
                if (prefs.getBool('reminder.quiet') == true)
                  'from': l.sixQuietFrom,
                if (prefs.getBool('reminder.quiet') == true)
                  'until': l.sixQuietUntil,
              }.entries)
                Builder(
                  builder: (ctx) {
                    final m =
                        prefs.getInt('reminder.${e.key}') ??
                        ({'minute': 540, 'from': 1320, 'until': 420}[e.key]!);
                    final t = TimeOfDay(hour: m ~/ 60, minute: m % 60);
                    return ListTile(
                      title: Text(e.value),
                      subtitle: Text(t.format(context)),
                      onTap: busy
                          ? null
                          : () async {
                              final next = await showTimePicker(
                                context: context,
                                initialTime: t,
                              );
                              if (next != null && mounted) {
                                await change(
                                  e.key,
                                  next.hour * 60 + next.minute,
                                );
                              }
                            },
                    );
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
