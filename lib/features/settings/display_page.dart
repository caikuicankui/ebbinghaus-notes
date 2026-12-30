import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'settings.dart';

enum Accent {
  blue(0xff4285d4, 0xff1464bc, 0xff80baff),
  indigo(0xff6558db, 0xff5345c6, 0xffb4acff),
  teal(0xff168879, 0xff077566, 0xff63ddc4),
  berry(0xffbf4170, 0xffae285a, 0xffff93b8),
  amber(0xffd67818, 0xffa14e00, 0xffffb773);

  const Accent(this.seed, this.light, this.dark);
  final int seed, light, dark;
  Color colorFor(Brightness brightness) =>
      Color(brightness == Brightness.dark ? dark : light);

  String label(AppLocalizations l) => switch (this) {
    blue => l.colorBlue,
    indigo => l.colorIndigo,
    teal => l.colorTeal,
    berry => l.colorBerry,
    amber => l.colorOrange,
  };
}

typedef DisplaySettings = ({Accent accent, int size, bool reduced});

final displayProvider = NotifierProvider<DisplayNotifier, DisplaySettings>(
  DisplayNotifier.new,
);

class DisplayNotifier extends Notifier<DisplaySettings> {
  @override
  DisplaySettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final size = prefs.get('display.size');
    return (
      accent: Accent.values.firstWhere(
        (accent) => accent.name == prefs.get('display.accent'),
        orElse: () => Accent.blue,
      ),
      size: size is int && size >= 0 && size <= 2 ? size : 0,
      reduced: prefs.get('display.reduced') == true,
    );
  }

  Future<void> save({Accent? accent, int? size, bool? reduced}) async {
    final prefs = ref.read(sharedPreferencesProvider);
    final success = await (accent != null
        ? prefs.setString('display.accent', accent.name)
        : size != null
        ? prefs.setInt('display.size', size)
        : prefs.setBool('display.reduced', reduced!));
    if (!success) throw StateError('display');
    if (ref.mounted) ref.invalidateSelf();
  }
}

class DisplayPage extends ConsumerWidget {
  const DisplayPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final display = ref.watch(displayProvider);
    final controller = ref.read(displayProvider.notifier);
    Future<void> update(Future<void> change) async {
      try {
        await change;
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l.saveError)));
        }
      }
    }

    final sizes = [l.typeDefault, l.typeLarger, l.typeLargest];
    return Scaffold(
      appBar: AppBar(title: Text(l.displayOptions)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.accentColor, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final accent in Accent.values)
                        Semantics(
                          selected: accent == display.accent,
                          child: IconButton(
                            tooltip: accent.label(l),
                            onPressed: () =>
                                update(controller.save(accent: accent)),
                            icon: CircleAvatar(
                              key: ValueKey(theme.brightness),
                              radius: 17,
                              backgroundColor: accent.colorFor(
                                theme.brightness,
                              ),
                              child: accent == display.accent
                                  ? Icon(
                                      Icons.check_rounded,
                                      color: theme.colorScheme.onPrimary,
                                      size: 21,
                                    )
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  title: Text(l.textSize, style: theme.textTheme.titleMedium),
                ),
                for (final (i, label) in sizes.indexed)
                  ListTile(
                    title: Text(label),
                    selected: i == display.size,
                    trailing: i == display.size
                        ? const Icon(Icons.check_rounded)
                        : null,
                    onTap: () => update(controller.save(size: i)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: SwitchListTile.adaptive(
              title: Text(l.reduceMotion),
              subtitle: Text(l.motionHint),
              value: display.reduced,
              onChanged: (v) => update(controller.save(reduced: v)),
            ),
          ),
        ],
      ),
    );
  }
}
