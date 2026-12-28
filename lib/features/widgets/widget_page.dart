import '../../design/inset_group.dart';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'widget_platform.dart';

class WidgetPage extends StatelessWidget {
  const WidgetPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    Future<void> add(String kind) async {
      final requested = await WidgetPlatform.pin(kind);
      if (context.mounted && !requested) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.widgetHelp)));
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(l.widgetSettings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InsetGroup(
            dividers: true,
            children: [
              ListTile(
                leading: const Icon(Icons.replay),
                title: Text(l.widgetReview),
                trailing: const Icon(Icons.add),
                onTap: () => add('review'),
              ),
              ListTile(
                leading: const Icon(Icons.today),
                title: Text(l.rbProgress),
                trailing: const Icon(Icons.add),
                onTap: () => add('home'),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              l.widgetHelp,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
