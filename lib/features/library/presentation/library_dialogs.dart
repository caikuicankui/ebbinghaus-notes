import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../data/library_store.dart' as db;

Future<String?> askValue(
  BuildContext context,
  String label, {
  String initial = '',
}) async {
  var value = initial;
  final l = AppLocalizations.of(context)!;
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(label),
      content: TextFormField(
        initialValue: initial,
        autofocus: true,
        onChanged: (s) => value = s,
        onFieldSubmitted: (s) => Navigator.pop(ctx, s.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(l.kbCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, value.trim()),
          child: Text(l.kbConfirm),
        ),
      ],
    ),
  );
}

Future<bool> askConfirmation(
  BuildContext context,
  String title,
  String message,
) async {
  final l = AppLocalizations.of(context)!;
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.kbCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.kbConfirm),
            ),
          ],
        ),
      ) ??
      false;
}

String folderPath(List<db.Row> folders, String id) {
  final byId = {for (final folder in folders) folder['id']: folder};
  final seen = <String>{};
  final parts = <String>[];
  String? current = id;
  while (current != null && seen.add(current)) {
    final folder = byId[current];
    if (folder == null) break;
    parts.add(folder['name'] as String);
    current = folder['parentId'] as String?;
  }
  return parts.reversed.join(' / ');
}

Future<String?> chooseFolder(
  BuildContext context,
  List<db.Row> folders, {
  Set<String> except = const {},
}) {
  final l = AppLocalizations.of(context)!;
  final options = [
    for (final f in folders)
      if (!except.contains(f['id']))
        MapEntry(f['id'] as String, folderPath(folders, f['id'] as String)),
  ]..sort((a, b) => a.value.compareTo(b.value));
  return showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(l.kbPickFolder),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, ''),
          child: Text(l.kbRoot),
        ),
        for (final f in options)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, f.key),
            child: Text(f.value),
          ),
      ],
    ),
  );
}

class FolderPage extends StatefulWidget {
  const FolderPage({super.key, required this.vault});
  final db.VaultStore vault;
  @override
  State<FolderPage> createState() => _FolderState();
}

class _FolderState extends State<FolderPage> {
  late Future<List<db.Row>> data = widget.vault.folders();
  bool busy = false;
  Future<void> act(String cmd, List<db.Row> folders, [db.Row? folder]) async {
    if (busy) return;
    final l = AppLocalizations.of(context)!;
    final id = folder?['id'] as String?;
    setState(() => busy = true);
    try {
      if (cmd == 'create') {
        final parent = await chooseFolder(context, folders);
        if (parent == null || !mounted) return;
        final name = await askValue(context, l.kbFolderName);
        if (name != null && name.isNotEmpty) {
          await widget.vault.createFolder(
            name,
            parentId: parent.isEmpty ? null : parent,
          );
        }
      } else if (cmd == 'rename') {
        final name = await askValue(
          context,
          l.kbRename,
          initial: folder!['name'] as String,
        );
        if (name != null && name.isNotEmpty) {
          await widget.vault.updateFolder(
            id!,
            name,
            parentId: folder['parentId'],
          );
        }
      } else if (cmd == 'move') {
        final blocked = {id!};
        while (true) {
          final old = blocked.length;
          for (final f in folders) {
            if (blocked.contains(f['parentId'])) blocked.add(f['id'] as String);
          }
          if (old == blocked.length) break;
        }
        final parent = await chooseFolder(context, folders, except: blocked);
        if (parent != null) {
          await widget.vault.updateFolder(
            id,
            folder!['name'],
            parentId: parent.isEmpty ? null : parent,
          );
        }
      } else if (await askConfirmation(
        context,
        l.kbRemoveFolder,
        l.kbEmptyFolder,
      )) {
        await widget.vault.deleteFolder(id!);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.kbFailed)));
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          data = widget.vault.folders();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.kbManage)),
      body: FutureBuilder(
        future: data,
        builder: (ctx, s) {
          if (s.hasError) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() {
                  data = widget.vault.folders();
                }),
                child: Text(l.retry),
              ),
            );
          }
          if (!s.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final folders = s.requireData;
          return ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.create_new_folder_outlined),
                title: Text(l.kbNewFolder),
                onTap: busy ? null : () => act('create', folders),
              ),
              for (final f in folders)
                ListTile(
                  title: Text(folderPath(folders, f['id'])),
                  trailing: PopupMenuButton<String>(
                    enabled: !busy,
                    onSelected: (v) => act(v, folders, f),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'rename', child: Text(l.kbRename)),
                      PopupMenuItem(value: 'move', child: Text(l.kbMove)),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(l.kbRemoveFolder),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
