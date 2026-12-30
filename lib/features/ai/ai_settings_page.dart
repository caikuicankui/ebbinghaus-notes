import 'package:material_ui/material_ui.dart';

import '../../design/inset_group.dart';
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
  bool enabled = false, busy = false;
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
    if (busy) return;
    setState(() => busy = true);
    try {
      final value = AiConfig(enabled, endpoint.text.trim(), model.text.trim());
      if (enabled) value.uri;
      await aiChannel.invokeMethod<void>('save', {
        'enabled': enabled,
        'endpoint': value.endpoint,
        'model': value.model,
        'token': token.text.trim(),
      });
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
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
                onChanged: busy ? null : (v) => setState(() => enabled = v),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              context.ai(
                '启用并保存后，在笔记详情点星光图标选择文字。每次发送前都会请你确认内容和服务商，第三方可能收费。',
                'Once enabled, tap the sparkle icon on a note to select text. Confirm the content and provider before each request. Charges may apply.',
              ),
            ),
            const SizedBox(height: 16),
            InsetGroup(
              spacing: 12,
              padding: const EdgeInsets.all(16),
              children: [
                TextField(
                  controller: endpoint,
                  readOnly: busy,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: context.ai('HTTPS 服务地址', 'HTTPS endpoint'),
                    helperText: context.ai(
                      '填写完整的聊天补全接口地址',
                      'Enter the full chat completions URL',
                    ),
                  ),
                ),
                TextField(
                  controller: model,
                  readOnly: busy,
                  decoration: InputDecoration(
                    labelText: context.ai('模型', 'Model'),
                  ),
                ),
                TextField(
                  controller: token,
                  readOnly: busy,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: 'API Key',
                    helperText: context.ai(
                      '地址不变时，留空可沿用已存密钥',
                      'Leave blank to reuse the saved key for this URL',
                    ),
                    helperMaxLines: 3,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: busy ? null : save,
              child: Text(context.ai('保存', 'Save')),
            ),
          ],
        );
      },
    ),
  );
}
