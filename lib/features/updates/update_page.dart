import '../../design/inset_group.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../settings/settings.dart';
import 'release_check.dart';

const _autoKey = 'updates.automatic';
const _lastKey = 'updates.lastAttempt';
final latestRelease = ValueNotifier<PublishedRelease?>(null);
Future<String> installedVersion() async =>
    (await const MethodChannel('ebbinghaus/version')
        .invokeMethod<String>('installed'))!;

Future<void> autoCheckUpdates(SharedPreferences prefs, DateTime now) async {
  if (!validRepository(officialRepository) || prefs.getBool(_autoKey) != true) {
    return;
  }
  final last = prefs.getInt(_lastKey);
  if (last != null &&
      now.millisecondsSinceEpoch >= last &&
      now.millisecondsSinceEpoch - last <
          const Duration(days: 1).inMilliseconds) {
    return;
  }
  try {
    await prefs.setInt(_lastKey, now.millisecondsSinceEpoch);
    latestRelease.value = await fetchRelease(
      officialRepository,
      await installedVersion(),
    );
  } catch (_) {
    // 后台检查失败不打断离线学习，用户可随时手动重试。
  }
}

class UpdatePage extends ConsumerStatefulWidget {
  const UpdatePage({super.key});
  @override
  ConsumerState<UpdatePage> createState() => _UpdatePageState();
}

class _UpdatePageState extends ConsumerState<UpdatePage> {
  String? installed;
  bool busy = false, failed = false, empty = false;
  @override
  void initState() {
    super.initState();
    installedVersion()
        .then((value) {
          if (mounted) setState(() => installed = value);
        })
        .catchError((Object _) {
          if (mounted) setState(() => failed = true);
        });
  }

  Future<void> check() async {
    setState(() {
      busy = true;
      failed = false;
      empty = false;
    });
    try {
      final version = await installedVersion();
      final release = await fetchRelease(officialRepository, version);
      latestRelease.value = release;
      if (mounted) {
        setState(() {
          installed = version;
          empty = release == null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> open(Uri url) async {
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.upOpenFailed)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final prefs = ref.read(sharedPreferencesProvider);
    final configured = validRepository(officialRepository);
    return Scaffold(
      appBar: AppBar(title: Text(l.upTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InsetGroup(
            dividers: true,
            children: [
              if (installed != null)
                ListTile(
                  title: Text(l.upInstalled),
                  subtitle: Text(installed!),
                ),
              if (!configured)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(l.upUnconfigured),
                ),
              if (configured)
                ListTile(
                  title: const Text('GitHub'),
                  subtitle: Text(officialRepository),
                  onTap: () =>
                      open(Uri.https('github.com', '/$officialRepository')),
                ),
              SwitchListTile.adaptive(
                title: Text(l.upAuto),
                subtitle: Text(l.upAutoHint),
                value: prefs.getBool(_autoKey) == true && configured,
                onChanged: !configured
                    ? null
                    : (value) async {
                        await prefs.setBool(_autoKey, value);
                        if (mounted) setState(() {});
                        if (value) {
                          await autoCheckUpdates(prefs, DateTime.now());
                        }
                      },
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: configured && !busy ? check : null,
            child: Text(busy ? l.upWorking : l.upCheck),
          ),
          if (failed || empty) Text(failed ? l.upError : l.upEmpty),
          ValueListenableBuilder<PublishedRelease?>(
            valueListenable: latestRelease,
            builder: (context, release, _) {
              if (release == null) return const SizedBox.shrink();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    title: Text(release.newer ? l.upNew : l.upCurrent),
                    subtitle: Text(release.tag),
                  ),
                  SelectableText(release.notes),
                  if (release.newer && release.apks.isEmpty)
                    Text(l.upMissingApk),
                  if (release.newer)
                    for (final apk in release.apks)
                      ListTile(
                        title: Text(l.upDownload),
                        subtitle: Text(apk.pathSegments.last),
                        onTap: () => open(apk),
                      ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
