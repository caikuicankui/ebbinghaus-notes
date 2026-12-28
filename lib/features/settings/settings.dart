import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw StateError('SharedPreferences must be initialized at startup'),
);

typedef AppSettings = ({
  ThemeMode themeMode,
  String? languageCode,
  bool onboarded,
});

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

class SettingsNotifier extends Notifier<AppSettings> {
  static const _theme = 'themeMode';
  static const _language = 'languageCode';
  static const _onboarded = 'onboarded';
  static const _supportedLanguages = {'zh', 'en'};

  Future<void> _pending = Future.value();

  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final theme = prefs.get(_theme);
    final language = prefs.get(_language);
    return (
      themeMode: ThemeMode.values.firstWhere(
        (mode) => mode.name == theme,
        orElse: () => ThemeMode.system,
      ),
      languageCode: language is String && _supportedLanguages.contains(language)
          ? language
          : null,
      onboarded: prefs.get(_onboarded) == true,
    );
  }

  Future<void> setTheme(ThemeMode mode) => _save(
    (prefs) => prefs.setString(_theme, mode.name),
    () => (
      themeMode: mode,
      languageCode: state.languageCode,
      onboarded: state.onboarded,
    ),
  );

  Future<void> setLanguage(String? language) async {
    if (language != null && !_supportedLanguages.contains(language)) {
      throw ArgumentError.value(language, 'language');
    }
    await _save(
      (prefs) => language == null
          ? prefs.remove(_language)
          : prefs.setString(_language, language),
      () => (
        themeMode: state.themeMode,
        languageCode: language,
        onboarded: state.onboarded,
      ),
    );
  }

  Future<void> finishOnboarding() => _save(
    (prefs) => prefs.setBool(_onboarded, true),
    () => (
      themeMode: state.themeMode,
      languageCode: state.languageCode,
      onboarded: true,
    ),
  );

  Future<void> _save(
    Future<bool> Function(SharedPreferences) persist,
    AppSettings Function() updated,
  ) {
    final result = _pending.then((_) async {
      if (!await persist(ref.read(sharedPreferencesProvider))) {
        throw StateError('Could not save settings');
      }
      if (ref.mounted) state = updated();
    });
    // 单次失败只回报给该次调用者，后续操作仍按提交顺序执行。
    _pending = result.catchError((Object _) {});
    return result;
  }
}
