import '../../design/inset_group.dart';

import 'package:material_ui/material_ui.dart';

import 'ai_provider.dart';
import 'ai_strings.dart';

class AiSettingsPage extends StatefulWidget {
  const AiSettingsPage({super.key});
  @override
  State<AiSettingsPage> createState() => _AiSettingsPageState();
}

class _AiSettingsPageState extends State<AiSettingsPage> {
  final endpoint = TextEditingController();
  final model = TextEditingController();
  final token = TextEditingController();
  bool enabled = false;
  late final config = AiConfig.read().then((v) {
    if (!mounted) return;
    endpoint.text = v.endpoint;
    model.text = v.model;
    enabled = v.enabled;
  });

  @override
  void dispose() {
    endpoint.dispose();
    model.dispose();
    token.dispose();
    super.dispose();
  }

  Future<void> save() async {
    try {
      final value = AiConfig(enabled, endpoint.text.trim(), model.text.trim());
      if (enabled) value.uri;
      await aiChannel.invokeMethod<void>('save', {
        'enabled': enabled,
        'endpoint': value.endpoint,
        'model': value.model,
        'token': token.text,
      });
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(context.aiError)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.ai('AI 辅助', 'AI assistant'))),
    body: FutureBuilder<void>(
      future: config,
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Text(context.aiError));
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: SwitchListTile.adaptive(
                title: Text(context.ai('启用 AI', 'Enable AI')),
                value: enabled,
                onChanged: (v) => setState(() => enabled = v),
              ),
            ),
            const SizedBox(height: 16),
            InsetGroup(
              spacing: 12,
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: endpoint,
                  decoration: InputDecoration(
                    labelText: context.ai('HTTPS 服务地址', 'HTTPS endpoint'),
                  ),
                ),
                TextField(
                  controller: model,
                  decoration: InputDecoration(
                    labelText: context.ai('模型', 'Model'),
                  ),
                ),
                TextField(
                  controller: token,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: const InputDecoration(labelText: 'API Key'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: save,
              child: Text(context.ai('保存', 'Save')),
            ),
          ],
        );
      },
    ),
  );
}
