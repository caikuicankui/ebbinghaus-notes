import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'features/settings/settings.dart';
import 'l10n/app_localizations.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Ebbinghaus Notes (MIT)',
    ], await rootBundle.loadString('LICENSE'));
    yield LicenseEntryWithLineBreaks([
      'Third-party notices',
    ], await rootBundle.loadString('docs/licenses/SUPPLEMENT.txt'));
  });
  runApp(const _Startup());
}

class _Startup extends StatefulWidget {
  const _Startup();

  @override
  State<_Startup> createState() => _StartupState();
}

class _StartupState extends State<_Startup> {
  late Future<SharedPreferences> _loading = SharedPreferences.getInstance();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<SharedPreferences>(
      future: _loading,
      builder: (context, snapshot) {
        final prefs = snapshot.data;
        if (prefs != null) {
          return ProviderScope(
            overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
            child: const NotesApp(),
          );
        }
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: const [Locale('zh'), Locale('en')],
          home: Scaffold(
            body: Center(
              child: snapshot.hasError
                  ? Builder(
                      builder: (context) {
                        final text = AppLocalizations.of(context)!;
                        return Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(text.startupFailed),
                            TextButton(
                              onPressed: () => setState(() {
                                _loading = SharedPreferences.getInstance();
                              }),
                              child: Text(text.retry),
                            ),
                          ],
                        );
                      },
                    )
                  : const CircularProgressIndicator(),
            ),
          ),
        );
      },
    );
  }
}
