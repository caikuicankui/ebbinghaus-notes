import '../../design/inset_group.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';

class LockPage extends StatefulWidget {
  const LockPage({super.key});

  @override
  State<LockPage> createState() => _LockPageState();
}

class _LockPageState extends State<LockPage> {
  static const _channel = MethodChannel('ebbinghaus/lock');
  Map<String, bool>? _state;
  bool _busy = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run([String? operation]) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      if (operation != null) await _channel.invokeMethod<bool>(operation);
      final state = await _channel.invokeMapMethod<String, bool>('state');
      if (mounted) setState(() => _state = state);
    } on PlatformException {
      if (mounted) setState(() => _failed = true);
    } on MissingPluginException {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final state = _state;
    return Scaffold(
      appBar: AppBar(title: Text(t.lockTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          InsetGroup(
            dividers: true,
            children: [
              if (_failed)
                ListTile(
                  title: Text(t.lockUnavailable),
                  trailing: TextButton(onPressed: _run, child: Text(t.retry)),
                ),
              if (state == null && !_failed) const LinearProgressIndicator(),
              if (state != null) ...[
                SwitchListTile.adaptive(
                  title: Text(t.lockTitle),
                  subtitle: Text(t.lockDescription),
                  value: state['enabled'] == true,
                  onChanged: _busy
                      ? null
                      : (value) => _run(value ? 'enable' : 'disable'),
                ),
                if (state['enabled'] == true) ...[
                  ListTile(
                    title: Text(t.lockChange),
                    onTap: _busy ? null : () => _run('change'),
                  ),
                  if (state['supported'] == true)
                    SwitchListTile.adaptive(
                      title: Text(t.lockBio),
                      value: state['bio'] == true,
                      onChanged: _busy ? null : (_) => _run('bio'),
                    ),
                ],
              ],
            ],
          ),
        ],
      ),
    );
  }
}
