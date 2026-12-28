import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../settings/settings.dart';

class IntervalTemplates extends ConsumerStatefulWidget {
  const IntervalTemplates({
    super.key,
    required this.vaultId,
    required this.offsets,
    required this.onUse,
  });
  final String vaultId, offsets;
  final ValueChanged<String> onUse;
  @override
  ConsumerState<IntervalTemplates> createState() => _TemplatesState();
}

class _TemplatesState extends ConsumerState<IntervalTemplates> {
  String get keyName => 'review.templates.${widget.vaultId}';
  Map<String, String> get templates => Map<String, String>.from(
    jsonDecode(ref.read(sharedPreferencesProvider).getString(keyName) ?? '{}'),
  );
  Future<void> write(Map<String, String> values) async {
    final ok = await ref
        .read(sharedPreferencesProvider)
        .setString(keyName, jsonEncode(values));
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.saveError)),
      );
    }
    setState(() {});
  }

  Future<void> form({String? old, bool copy = false}) async {
    final l = AppLocalizations.of(context)!;
    var name = old == null
        ? ''
        : copy
        ? '$old (2)'
        : old;
    var periods = old == null ? widget.offsets : templates[old]!;
    String? error;
    final value = await showDialog<(String, String)>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(l.rvTemplates),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: name,
                  decoration: InputDecoration(labelText: l.rvTemplateName),
                  onChanged: (s) => name = s,
                ),
                TextFormField(
                  initialValue: periods,
                  decoration: InputDecoration(
                    labelText: l.rvOffsets,
                    errorText: error,
                  ),
                  onChanged: (s) => periods = s,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l.vaultCancel),
            ),
            FilledButton(
              onPressed: () {
                final n = name.trim(),
                    parts = periods
                        .split(RegExp(r'[,，]'))
                        .map((e) => int.tryParse(e.trim()) ?? 0)
                        .toList();
                if (n.isEmpty ||
                    (templates.containsKey(n) && (n != old || copy))) {
                  update(() => error = l.rvTemplateName);
                  return;
                }
                for (int i = 0; i < parts.length; i++) {
                  if (parts[i] <= (i == 0 ? 0 : parts[i - 1])) {
                    update(() => error = l.rvInvalid);
                    return;
                  }
                }
                Navigator.pop(ctx, (n, parts.join(', ')));
              },
              child: Text(l.vaultConfirm),
            ),
          ],
        ),
      ),
    );
    if (value == null || !mounted) return;
    final next = templates;
    if (!copy && old != null) next.remove(old);
    next[value.$1] = value.$2;
    await write(next);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return ExpansionTile(
      title: Text(l.rvTemplates),
      children: [
        for (final e in templates.entries)
          ListTile(
            title: Text(e.key),
            subtitle: Text(e.value),
            onTap: () => widget.onUse(e.value),
            trailing: PopupMenuButton<String>(
              onSelected: (action) async {
                if (action != 'delete') {
                  await form(old: e.key, copy: action == 'copy');
                  return;
                }
                final yes = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: Text('${l.rvDelete} · ${e.key}'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: Text(l.vaultCancel),
                      ),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text(l.vaultConfirm),
                      ),
                    ],
                  ),
                );
                if (yes == true && mounted) {
                  await write(templates..remove(e.key));
                }
              },
              itemBuilder: (_) => [
                for (final op in {
                  'edit': l.rvRename,
                  'copy': l.rvCopy,
                  'delete': l.rvDelete,
                }.entries)
                  PopupMenuItem(value: op.key, child: Text(op.value)),
              ],
            ),
          ),
        TextButton(onPressed: () => form(), child: Text(l.rvSaveTemplate)),
      ],
    );
  }
}
