import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../editor/note_editor.dart';
import 'library_context.dart';
import 'presentation/library_page.dart';

class VaultHost extends ConsumerWidget {
  const VaultHost({super.key, required this.editing});
  final bool editing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = AppLocalizations.of(context)!;
    return ref
        .watch(catalogProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => Center(
            child: TextButton(
              onPressed: () {
                ref.invalidate(libraryStoreProvider);
                ref.invalidate(catalogProvider);
              },
              child: Text('${s.vaultLoadError} · ${s.retry}'),
            ),
          ),
          data: (catalog) {
            final current = catalog.choices.firstWhere(
              (v) => v.id == catalog.active,
            );
            if (editing) {
              return NoteEditor(
                key: ValueKey(current.id),
                store: catalog.store,
                vaultId: current.id,
                vaultMenu: ListTile(
                  leading: const Icon(Icons.folder_open_rounded),
                  title: Text(current.name),
                  trailing: const Icon(Icons.unfold_more_rounded),
                  onTap: () => _showVaults(context, catalog),
                ),
              );
            }
            return LibraryPage(
              key: ValueKey(current.id),
              store: catalog.store,
              vaultId: current.id,
            );
          },
        );
  }
}

Future<void> _showVaults(BuildContext context, Catalog catalog) =>
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _VaultManager(catalog: catalog),
    );

class VaultSwitcher extends ConsumerWidget {
  const VaultSwitcher({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider).asData?.value;
    if (catalog == null) return const SizedBox.shrink();
    final current = catalog.choices.firstWhere((v) => v.id == catalog.active);
    return Tooltip(
      message: AppLocalizations.of(context)!.vaultMenu,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: (MediaQuery.sizeOf(context).width * .4).clamp(80.0, 136.0),
        ),
        child: TextButton(
          onPressed: () => _showVaults(context, catalog),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  current.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.expand_circle_down_outlined, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _VaultManager extends ConsumerStatefulWidget {
  const _VaultManager({required this.catalog});
  final Catalog catalog;
  @override
  ConsumerState<_VaultManager> createState() => _VaultManagerState();
}

class _VaultManagerState extends ConsumerState<_VaultManager> {
  bool busy = false;
  String? error;
  Future<void> run(Future<void> Function() operation) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await operation();
      if (mounted) {
        ref.invalidate(catalogProvider);
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = AppLocalizations.of(context)!.vaultOperationError;
        });
      }
    }
  }

  Future<String?> nameDialog(String title, String initial) {
    final s = AppLocalizations.of(context)!;
    var name = initial;
    return showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: initial,
          autofocus: true,
          onChanged: (v) => name = v,
          decoration: InputDecoration(labelText: s.vaultName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: Text(s.vaultCancel),
          ),
          TextButton(
            onPressed: () {
              if (name.trim().isNotEmpty) Navigator.pop(dialog, name.trim());
            },
            child: Text(s.vaultConfirm),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.catalog;
    final s = AppLocalizations.of(context)!;
    final current = c.choices.firstWhere((v) => v.id == c.active);
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 12),
            child: Text(
              s.vaultMenu,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          for (final v in c.choices)
            ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: Text(v.name),
              selected: v.id == c.active,
              trailing: v.id == c.active
                  ? const Icon(Icons.check_rounded)
                  : null,
              onTap: busy ? null : () => run(() => c.store.selectVault(v.id)),
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.add_circle_outline_rounded),
            title: Text(s.newVault),
            onTap: busy
                ? null
                : () async {
                    final name = await nameDialog(s.newVault, '');
                    if (name != null && mounted) {
                      await run(() async {
                        final id = await c.store.createVault(name);
                        await c.store.selectVault(id);
                      });
                    }
                  },
          ),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: Text(s.renameVault),
            onTap: busy
                ? null
                : () async {
                    final name = await nameDialog(s.renameVault, current.name);
                    if (name != null && mounted) {
                      await run(() => c.store.renameVault(current.id, name));
                    }
                  },
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline_rounded),
            iconColor: colors.error,
            textColor: colors.error,
            title: Text(s.deleteVault),
            onTap: busy
                ? null
                : () async {
                    final yes = await showDialog<bool>(
                      context: context,
                      builder: (dialog) => AlertDialog(
                        title: Text('${s.deleteVault} · ${current.name}'),
                        content: Text(s.vaultDeleteWarning),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialog, false),
                            child: Text(s.vaultCancel),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(dialog, true),
                            child: Text(s.vaultConfirm),
                          ),
                        ],
                      ),
                    );
                    if (yes == true && mounted) {
                      await run(() => c.store.deleteVault(current.id));
                    }
                  },
          ),
          if (error != null)
            Padding(padding: const EdgeInsets.all(16), child: Text(error!)),
        ],
      ),
    );
  }
}
