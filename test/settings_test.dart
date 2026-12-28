import 'dart:async';

import 'package:ebbinghaus_notes/features/settings/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

ProviderContainer settingsContainer(SharedPreferences prefs) {
  final container = ProviderContainer(
    overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
  );
  addTearDown(container.dispose);
  return container;
}

Future<SharedPreferences> loadPrefs([Map<String, Object> values = const {}]) {
  SharedPreferences.setMockInitialValues(values);
  return SharedPreferences.getInstance();
}

class DelayedPreferences extends Fake implements SharedPreferences {
  final firstWrite = Completer<bool>();
  final writes = <String>[];

  @override
  Object? get(String key) => null;

  @override
  Future<bool> setString(String key, String value) {
    writes.add(value);
    return writes.length == 1 ? firstWrite.future : Future.value(true);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('首次启动与无效偏好回落到系统设置和首次引导', () async {
    for (final values in <Map<String, Object>>[
      {},
      {'themeMode': 'unexpected', 'languageCode': 'de', 'onboarded': 'yes'},
      {'themeMode': 1, 'languageCode': true, 'onboarded': 1},
    ]) {
      final container = settingsContainer(await loadPrefs(values));
      final settings = container.read(settingsProvider);
      expect(settings.themeMode, ThemeMode.system);
      expect(settings.languageCode, isNull);
      expect(settings.onboarded, isFalse);
    }
  });

  test('所有主题和语言均能从持久层恢复', () async {
    final prefs = await loadPrefs();
    final container = settingsContainer(prefs);
    final notifier = container.read(settingsProvider.notifier);
    await notifier.finishOnboarding();
    for (final mode in ThemeMode.values) {
      await notifier.setTheme(mode);
      for (final language in ['zh', 'en', null]) {
        await notifier.setLanguage(language);
        await prefs.reload();
        final restored = settingsContainer(prefs).read(settingsProvider);
        expect(restored.themeMode, mode);
        expect(restored.languageCode, language);
        expect(restored.onboarded, isTrue);
      }
    }
  });

  test('拒绝无效语言并保留已有语言', () async {
    final container = settingsContainer(
      await loadPrefs({'languageCode': 'en'}),
    );
    final notifier = container.read(settingsProvider.notifier);
    await expectLater(notifier.setLanguage('de'), throwsArgumentError);
    expect(container.read(settingsProvider).languageCode, 'en');
  });

  test('并发保存保持提交顺序，失败后仍执行下一笔', () async {
    final prefs = DelayedPreferences();
    final container = settingsContainer(prefs);
    final notifier = container.read(settingsProvider.notifier);
    final first = notifier.setTheme(ThemeMode.light);
    final second = notifier.setTheme(ThemeMode.dark);
    await Future<void>.delayed(Duration.zero);
    expect(prefs.writes, ['light']);
    expect(container.read(settingsProvider).themeMode, ThemeMode.system);
    final failure = expectLater(first, throwsStateError);
    prefs.firstWrite.complete(false);
    await failure;
    await second;
    expect(prefs.writes, ['light', 'dark']);
    expect(container.read(settingsProvider).themeMode, ThemeMode.dark);
  });
}
