import '../../design/inset_group.dart';

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';
import '../library/library_context.dart';
import '../library/data/library_impl.dart'
    show BackupService, BackupPreview, RestoreMode, supportedDisplaySetting;
import '../settings/display_page.dart' show displayProvider;
import '../settings/settings.dart';
import 'exchange_platform.dart';

bool supportedSetting(String k, Object? v) {
  if (supportedDisplaySetting(k, v)) return true;
  if (k == 'themeMode') return ['system', 'dark', 'light'].contains(v);
  if (k == 'languageCode') return ['en', 'zh'].contains(v);
  if (k == 'onboarded') return v is bool;
  if (['review.limit.tasks', 'review.limit.new'].contains(k)) {
    return v is int && v >= 0;
  }
  if (k == 'review.defaults' ||
      k.startsWith('review.templates.') ||
      k.startsWith('review.subject.')) {
    if (v is! String || v.length > 65536) return false;
    try {
      return jsonDecode(v) is Map;
    } catch (_) {
      return false;
    }
  }
  if (k.startsWith('reminder.')) {
    final field = k.substring(9);
    if (['minute', 'from', 'until'].contains(field)) {
      return v is int && v >= 0 && v < 1440;
    }
    return [
          'enabled',
          'due',
          'daily',
          'overdue',
          'archive',
          'focus',
          'task',
          'sound',
          'vibrate',
          'quiet',
        ].contains(field) &&
        v is bool;
  }
  return false;
}

Map<String, dynamic> backupSettings(SharedPreferences p, Set<String>? ids) => {
  for (final k in p.getKeys())
    if (supportedSetting(k, p.get(k)) &&
        (ids == null ||
            !k.startsWith('review.subject.') &&
                !k.startsWith('review.templates.') ||
            ids.contains(k.split('.')[2])))
      k: p.get(k),
};
String backupName() =>
    'Ebbinghaus-${DateTime.now().toUtc().toIso8601String().replaceAll(':', '-')}.zip';
bool _automaticBusy = false;
Future<bool> automaticBackup(
  SharedPreferences prefs,
  Future<Catalog> Function() load,
) async {
  final day = DateTime.now().toIso8601String().split('T').first;
  if (_automaticBusy ||
      prefs.getBool('backup.auto') != true ||
      prefs.getString('backup.last') == day) {
    return false;
  }
  _automaticBusy = true;
  try {
    final catalog = await load();
    final bytes = await BackupService(catalog.store)
        .export(settings: backupSettings(prefs, null));
    if (prefs.getBool('backup.auto') != true) return false;
    if (!await ExchangePlatform.writeAutomatic(backupName(), bytes)) {
      throw StateError('backup destination');
    }
    await prefs.setString('backup.last', day);
    return true;
  } finally {
    _automaticBusy = false;
  }
}

class BackupPage extends ConsumerStatefulWidget {
  const BackupPage({super.key, required this.catalog});
  final Catalog catalog;
  @override
  ConsumerState<BackupPage> createState() => _BackupState();
}

class _BackupState extends ConsumerState<BackupPage> {
  bool all = true, busy = false, settings = false;
  RestoreMode mode = RestoreMode.newVaults;
  String? message;
  AppLocalizations get l => AppLocalizations.of(context)!;
  SharedPreferences get prefs => ref.read(sharedPreferencesProvider);
  BackupService get service => BackupService(widget.catalog.store);
  Future<bool> confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(child: Text(body)),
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
      ) ??
      false;
  Future<void> run(Future<void> Function() work) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      await work();
    } catch (_) {
      if (mounted) message = l.exFailed;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> export() async {
    if (!await confirm(l.exExport, l.exPrivacy) || !mounted) return;
    final ids = all ? null : {widget.catalog.active};
    final bytes = await service.export(
      vaultIds: ids,
      settings: backupSettings(prefs, ids),
    );
    if (await ExchangePlatform.save(backupName(), bytes) && mounted) {
      message = l.exDone;
    }
  }

  Future<void> restore({String? recovery}) async {
    final bytes = recovery != null
        ? await service.readRecoveryPoint(recovery)
        : await (() async {
            final files = await ExchangePlatform.pick();
            if (files.isEmpty) return null;
            if (files.length != 1) throw const FormatException();
            return files.single.bytes;
          })();
    if (bytes == null) return;
    final needsTarget =
        mode == RestoreMode.merge || mode == RestoreMode.overwrite;
    final BackupPreview plan = await service.preview(
      bytes,
      mode: mode,
      targetId: needsTarget ? widget.catalog.active : null,
    );
    if (!mounted) return;
    final target = widget.catalog.choices
        .firstWhere((v) => v.id == widget.catalog.active)
        .name;
    if (!await confirm(
          l.exPreview,
          [
            ...plan.names,
            if (needsTarget) '${l.exCurrent} · $target',
            modes[mode],
            '${l.exCount} ${plan.notes} · ${l.exFiles} ${plan.attachments}',
            '${l.exAdded} ${plan.added} · ${l.exSkipped} ${plan.skipped} · ${l.exConflicts} ${plan.conflicts}',
          ].join('\n'),
        ) ||
        !mounted) {
      return;
    }
    if (mode == RestoreMode.replaceAll &&
        (!await confirm(
              l.exReplaceAsk,
              widget.catalog.choices.map((c) => c.name).join('\n'),
            ) ||
            !mounted)) {
      return;
    }
    final map = await service.restore(
      plan,
      currentSettings: backupSettings(prefs, null),
      confirmReplace: mode == RestoreMode.replaceAll,
    );
    final p = prefs;
    for (final e in plan.settings.entries) {
      var k = e.key;
      final v = e.value;
      if (!supportedSetting(k, v)) continue;
      if (k.startsWith('review.subject.') ||
          k.startsWith('review.templates.')) {
        final parts = k.split('.');
        final id = map[parts[2]];
        if (id == null) continue;
        parts[2] = id;
        k = parts.join('.');
      } else if (!settings) {
        continue;
      }
      final ok = v is String
          ? await p.setString(k, v)
          : v is bool
          ? await p.setBool(k, v)
          : await p.setInt(k, v as int);
      if (!ok) throw StateError('preferences');
    }
    if (mounted) {
      ref.invalidate(catalogProvider);
      ref.invalidate(settingsProvider);
      if (settings) ref.invalidate(displayProvider);
      notifyLibraryChanged(ref);
      Navigator.pop(context);
    }
  }

  Map<RestoreMode, String> get modes => {
    RestoreMode.newVaults: l.exNew,
    RestoreMode.merge: l.exMerge,
    RestoreMode.overwrite: l.exOverwrite,
    RestoreMode.replaceAll: l.exReplace,
  };
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(l.exBackup)),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        InsetGroup(
          padding: const EdgeInsets.all(16),
          spacing: 12,
          children: [
            Text(l.exPrivacy, style: Theme.of(context).textTheme.bodyMedium),
            SwitchListTile.adaptive(
              title: Text(all ? l.exAll : l.exCurrent),
              value: all,
              onChanged: busy ? null : (v) => setState(() => all = v),
            ),
            FilledButton(
              onPressed: busy ? null : () => run(export),
              child: Text(l.exExport),
            ),
          ],
        ),
        const SizedBox(height: 16),
        InsetGroup(
          padding: const EdgeInsets.all(16),
          spacing: 12,
          children: [
            DropdownButtonFormField<RestoreMode>(
              initialValue: mode,
              isExpanded: true,
              decoration: InputDecoration(labelText: l.exMode),
              items: [
                for (final m in modes.entries)
                  DropdownMenuItem(value: m.key, child: Text(m.value)),
              ],
              onChanged: busy ? null : (v) => setState(() => mode = v!),
            ),
            SwitchListTile.adaptive(
              title: Text(l.exApplySettings),
              value: settings,
              onChanged: busy ? null : (v) => setState(() => settings = v),
            ),
            OutlinedButton(
              onPressed: busy ? null : () => run(restore),
              child: Text(l.exRestore),
            ),
            TextButton(
              onPressed: busy
                  ? null
                  : () => run(() async {
                      final points = await service.recoveryPoints();
                      if (!context.mounted) return;
                      if (points.isEmpty) {
                        message = l.exNoPoint;
                        return;
                      }
                      final point = await showDialog<String>(
                        context: context,
                        builder: (ctx) => SimpleDialog(
                          title: Text(l.exPoint),
                          children: [
                            for (final p in points)
                              SimpleDialogOption(
                                onPressed: () => Navigator.pop(ctx, p),
                                child: Text(p),
                              ),
                          ],
                        ),
                      );
                      if (point != null) await restore(recovery: point);
                    }),
              child: Text(l.exPoint),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: SwitchListTile.adaptive(
            title: Text(l.exAuto),
            subtitle: Text(l.exAutoHint),
            value: prefs.getBool('backup.auto') ?? false,
            onChanged: busy
                ? null
                : (v) => run(() async {
                    if (v &&
                        (!await confirm(l.exAuto, l.exPrivacy) ||
                            !await ExchangePlatform.chooseBackupDirectory())) {
                      return;
                    }
                    await prefs.setBool('backup.auto', v);
                    if (v) {
                      await prefs.remove('backup.last');
                      await automaticBackup(prefs, () async => widget.catalog);
                    }
                  }),
          ),
        ),
        if (busy) const LinearProgressIndicator(),
        if (message != null) Text(message!),
      ],
    ),
  );
}
