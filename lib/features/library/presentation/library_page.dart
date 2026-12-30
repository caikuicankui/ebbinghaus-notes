import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../review/presentation/archive_page.dart';
import '../data/library_store.dart' as db;
import '../library_context.dart';
import 'library_dialogs.dart';
import 'note_detail.dart';
import 'note_page.dart';

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key, required this.store, required this.vaultId});
  final db.LibraryStore store;
  final String vaultId;
  @override
  ConsumerState<LibraryPage> createState() => _LibraryState();
}

class _LibraryState extends ConsumerState<LibraryPage> {
  late final search = TextEditingController()..addListener(searchChanged);
  Timer? searchDelay;
  String appliedQuery = '';
  String? pendingQuery = '';
  bool tabActive = true, refreshOnShow = false;
  bool favorites = false, trash = false, selecting = false, busy = false;
  final selected = <String>{};
  String? folder, tag, subject, difficulty;
  String folderName = '';
  String sort = 'updated';
  late Future<NotePage> data = load(appliedQuery);

  // 选词结束时可能只有组合区变化，文字不变，需监听完整的输入状态。
  void searchChanged() {
    final value = search.value;
    final composing =
        value.isComposingRangeValid && !value.composing.isCollapsed;
    final next = composing ? null : value.text;
    if (next == pendingQuery) return;
    pendingQuery = next;
    searchDelay?.cancel();
    if (!tabActive || next == null || next == appliedQuery) return;
    if (next.isEmpty) {
      refresh();
    } else {
      searchDelay = Timer(const Duration(milliseconds: 160), refresh);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = TickerMode.valuesOf(context).enabled;
    if (tabActive == enabled) return;
    tabActive = enabled;
    if (!tabActive) {
      searchDelay?.cancel();
    } else if (refreshOnShow ||
        (pendingQuery != null && pendingQuery != appliedQuery)) {
      refresh();
    }
  }

  Future<NotePage> load(String query, {NotePage? previous}) {
    final vault = widget.store.vault(widget.vaultId);
    final currentFolder = folder, currentTag = tag, currentSubject = subject;
    final currentDifficulty = difficulty, order = sort;
    final inTrash = trash, starred = favorites;
    return NotePage.load(
      (offset, limit) async => (await vault).notes(
        query: query,
        trash: inTrash,
        favorites: starred,
        folderId: currentFolder,
        tag: currentTag,
        subject: currentSubject,
        difficulty: currentDifficulty,
        sort: order,
        limit: limit,
        offset: offset,
        previewOnly: true,
      ),
      previous: previous,
    );
  }

  void loadMore(NotePage page) {
    if (pendingQuery != appliedQuery || !page.hasMore) return;
    setState(() {
      data = load(appliedQuery, previous: page);
    });
  }

  void refresh() {
    if (!mounted) return;
    searchDelay?.cancel();
    setState(() {
      selected.clear();
      refreshOnShow = false;
      appliedQuery = pendingQuery ?? appliedQuery;
      data = load(appliedQuery);
    });
  }

  @override
  void dispose() {
    searchDelay?.cancel();
    search.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant LibraryPage old) {
    super.didUpdateWidget(old);
    if (widget.vaultId != old.vaultId) {
      folder = null;
      appliedQuery = '';
      search.clear();
      tag = null;
      subject = null;
      difficulty = null;
      selecting = false;
      refresh();
    }
  }

  void toggle(String id) => setState(() {
    if (!selected.remove(id)) selected.add(id);
  });
  Future<void> perform(String action, List<String> ids) async {
    if (busy) return;
    final l = AppLocalizations.of(context)!;
    setState(() => busy = true);
    try {
      final vault = await widget.store.vault(widget.vaultId);
      if (!mounted) return;
      if (action == 'archive') {
        await Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute<void>(builder: (_) => ArchivePage(vault: vault)),
        );
      } else if (action == 'folders') {
        await Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute<void>(builder: (_) => FolderPage(vault: vault)),
        );
        folder = null;
      } else if (action == 'folder' || action == 'move') {
        final folders = await vault.folders();
        if (!mounted) return;
        final result = await chooseFolder(context, folders);
        if (result == null) return;
        final target = result.isEmpty ? null : result;
        if (action == 'folder') {
          folder = target;
          folderName = target == null ? '' : folderPath(folders, target);
        } else {
          for (final id in ids) {
            final n = await vault.note(id);
            if (n != null) await vault.saveNote({...n, 'folderId': target});
          }
        }
      } else {
        if (action == 'trash' || action == 'purge') {
          if (!await askConfirmation(
            context,
            '${l.kbSelected} · ${ids.length}',
            action == 'purge' ? l.kbPermanent : l.kbTrashPrompt,
          )) {
            return;
          }
        }
        for (final id in ids) {
          switch (action) {
            case 'favorite':
              await vault.favorite(id, true);
            case 'unfavorite':
              await vault.favorite(id, false);
            case 'copy':
              await vault.copyNote(id);
            case 'trash':
              await vault.trashNote(id);
            case 'restore':
              await vault.restoreNote(id);
            case 'purge':
              await vault.purgeNote(id);
          }
        }
      }
      if (mounted) {
        selecting = false;
        notifyLibraryChanged(ref);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.kbFailed)));
      }
    } finally {
      if (mounted) {
        busy = false;
        refresh();
      }
    }
  }

  bool get filtered =>
      folder != null || tag != null || subject != null || difficulty != null;

  void clearFilters() {
    appliedQuery = '';
    search.clear();
    folder = tag = subject = difficulty = null;
    favorites = trash = false;
    refresh();
  }

  Future<void> filter(String key) async {
    if (key == 'clear') {
      clearFilters();
      return;
    }
    if (key == 'folder') {
      await perform('folder', []);
      return;
    }
    final l = AppLocalizations.of(context)!;
    final (label, value) = switch (key) {
      'tag' => (l.kbTag, tag),
      'subject' => (l.kbSubject, subject),
      _ => (l.kbDifficulty, difficulty),
    };
    final result = await askValue(context, label, initial: value ?? '');
    if (!mounted || result == null) return;
    final text = result.isEmpty ? null : result;
    switch (key) {
      case 'tag':
        tag = text;
      case 'subject':
        subject = text;
      case 'difficulty':
        difficulty = text;
    }
    refresh();
  }

  void selectMode(bool value) {
    FocusScope.of(context).unfocus();
    setState(() {
      selecting = value;
      selected.clear();
    });
  }

  Widget selectionBar(AppLocalizations l) {
    final actions = trash
        ? {'restore': l.kbRestore, 'purge': l.kbPurge}
        : {
            'favorite': l.kbFav,
            'unfavorite': l.kbUnfavorite,
            'move': l.kbMove,
            'copy': l.kbCopy,
            'trash': l.kbBin,
          };
    return Row(
      children: [
        TextButton(onPressed: () => selectMode(false), child: Text(l.kbCancel)),
        Expanded(
          child: Text(
            '${l.kbSelected} · ${selected.length}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        PopupMenuButton<String>(
          tooltip: l.kbActions,
          icon: const Icon(Icons.more_horiz_rounded),
          enabled: !busy && selected.isNotEmpty,
          onSelected: (v) => perform(v, selected.toList()),
          itemBuilder: (_) => [
            for (final e in actions.entries)
              PopupMenuItem(value: e.key, child: Text(e.value)),
          ],
        ),
      ],
    );
  }

  Widget toolbar(AppLocalizations l) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final border = OutlineInputBorder(
      borderSide: BorderSide.none,
      borderRadius: BorderRadius.circular(14),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: ListenableBuilder(
              listenable: search,
              builder: (_, _) => TextField(
                controller: search,
                textInputAction: TextInputAction.search,
                onSubmitted: (text) {
                  if (text != appliedQuery) refresh();
                },
                decoration: InputDecoration(
                  hintText: l.kbSearch,
                  hintStyle: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  prefixIcon: const Icon(Icons.search_rounded, size: 22),
                  suffixIcon: search.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.cancel_rounded, size: 19),
                          tooltip: MaterialLocalizations.of(context)
                              .deleteButtonTooltip,
                          onPressed: search.clear,
                        ),
                  filled: true,
                  fillColor: colors.surface,
                  enabledBorder: border,
                  focusedBorder: border.copyWith(
                    borderSide: BorderSide(color: colors.primary),
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
          ),
          PopupMenuButton<String>(
            tooltip: l.kbFilters,
            icon: Icon(
              filtered ? Icons.filter_alt_rounded : Icons.tune_rounded,
              color: filtered ? colors.primary : colors.onSurface,
            ),
            onSelected: filter,
            itemBuilder: (_) => [
              for (final e in [
                ('folder', l.kbFolder, folder != null),
                ('tag', l.kbTag, tag != null),
                ('subject', l.kbSubject, subject != null),
                ('difficulty', l.kbDifficulty, difficulty != null),
              ])
                CheckedPopupMenuItem(
                  value: e.$1,
                  checked: e.$3,
                  child: Text(e.$2),
                ),
              const PopupMenuDivider(),
              PopupMenuItem(value: 'clear', child: Text(l.kbClear)),
            ],
          ),
          PopupMenuButton<String>(
            tooltip: '${l.kbSort} · ${l.kbActions}',
            icon: const Icon(Icons.more_horiz_rounded),
            onSelected: (value) {
              if (value == 'select') {
                selectMode(true);
              } else if (value == 'folders') {
                perform('folders', []);
              } else {
                sort = value;
                refresh();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'select', child: Text(l.kbSelect)),
              PopupMenuItem(value: 'folders', child: Text(l.kbManage)),
              const PopupMenuDivider(),
              PopupMenuItem(
                enabled: false,
                height: 32,
                child: Text(l.kbSort, style: theme.textTheme.bodySmall),
              ),
              for (final e in {
                'updated': l.kbRecent,
                'created': l.kbCreated,
                'title': l.kbTitle,
              }.entries)
                CheckedPopupMenuItem(
                  value: e.key,
                  checked: sort == e.key,
                  child: Text(e.value),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget categories(AppLocalizations l) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    Widget tab(String title, bool active, VoidCallback action) {
      return Semantics(
        selected: active,
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: action,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 8),
                  AnimatedDefaultTextStyle(
                    duration: duration,
                    style: theme.textTheme.titleSmall!.copyWith(
                      color: active ? colors.primary : colors.onSurfaceVariant,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    ),
                    child: Text(title),
                  ),
                  const SizedBox(height: 5),
                  AnimatedContainer(
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    width: active ? 20 : 0,
                    height: 3,
                    decoration: BoxDecoration(
                      color: colors.primary,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          tab(l.kbAll, !favorites && !trash, () {
            favorites = trash = false;
            refresh();
          }),
          tab(l.kbFav, favorites, () {
            favorites = !favorites;
            trash = false;
            refresh();
          }),
          tab(l.stArchive, false, () => perform('archive', [])),
          tab(l.kbTrash, trash, () {
            trash = !trash;
            favorites = false;
            refresh();
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(libraryRevisionProvider, (_, _) {
      // 编辑器会连续自动保存，隐藏的知识库只在重新显示时查一次。
      if (tabActive) {
        refresh();
      } else {
        refreshOnShow = true;
      }
    });
    final l = AppLocalizations.of(context)!;
    return Column(
      children: [
        if (selecting)
          selectionBar(l)
        else ...[
          toolbar(l),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: categories(l),
          ),
          if (filtered)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: 8,
                  children: [
                    if (folder != null)
                      InputChip(
                        label: Text(folderName),
                        onDeleted: () {
                          folder = null;
                          refresh();
                        },
                      ),
                    if (tag != null)
                      InputChip(
                        label: Text('#$tag'),
                        onDeleted: () {
                          tag = null;
                          refresh();
                        },
                      ),
                    if (subject != null)
                      InputChip(
                        label: Text('${l.kbSubject} · $subject'),
                        onDeleted: () {
                          subject = null;
                          refresh();
                        },
                      ),
                    if (difficulty != null)
                      InputChip(
                        label: Text('${l.kbDifficulty} · $difficulty'),
                        onDeleted: () {
                          difficulty = null;
                          refresh();
                        },
                      ),
                  ],
                ),
              ),
            ),
        ],
        Expanded(
          child: FutureBuilder<NotePage>(
            key: ValueKey(widget.vaultId),
            future: data,
            builder: (ctx, s) {
              if (s.hasError) {
                return Center(
                  child: TextButton(onPressed: refresh, child: Text(l.retry)),
                );
              }
              if (!s.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final page = s.requireData;
              if (page.rows.isEmpty) {
                final emptyLibrary =
                    !favorites && !trash && appliedQuery.isEmpty && !filtered;
                return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          emptyLibrary
                              ? Icons.auto_stories_outlined
                              : Icons.search_off_rounded,
                          color: Theme.of(context).colorScheme.primary,
                          size: 44,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          emptyLibrary ? l.libraryEmpty : l.kbEmpty,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (!selecting) ...[
                          const SizedBox(height: 12),
                          if (emptyLibrary)
                            FilledButton.tonalIcon(
                              onPressed: () => context.go('/add'),
                              icon: const Icon(Icons.add_rounded),
                              label: Text(l.add),
                            )
                          else
                            TextButton(
                              onPressed: clearFilters,
                              child: Text(l.kbClear),
                            ),
                        ],
                      ],
                    ),
                  ),
                );
              }
              return IgnorePointer(
                ignoring: s.connectionState != ConnectionState.done,
                child: notes(page, l),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget notes(NotePage page, AppLocalizations l) {
    final rows = page.rows;
    final count = rows.length;
    return LayoutBuilder(
      builder: (context, box) {
        final columns =
            box.maxWidth / MediaQuery.textScalerOf(context).scale(14) < 21
            ? 1
            : 2;
        return CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(10, 2, 10, 16),
              sliver: SliverCrossAxisGroup(
                slivers: [
                  for (var col = 0; col < columns; col++)
                    SliverCrossAxisExpanded(
                      flex: 1,
                      sliver: SliverList.builder(
                        itemCount: (count + columns - 1 - col) ~/ columns,
                        itemBuilder: (context, i) =>
                            card(rows[i * columns + col]),
                      ),
                    ),
                ],
              ),
            ),
            if (page.hasMore)
              SliverToBoxAdapter(
                child: TextButton(
                  onPressed: () => loadMore(page),
                  child: Text(l.kbMore),
                ),
              ),
          ],
        );
      },
    );
  }

  Future<void> open(String id) async {
    if (selecting) {
      toggle(id);
      return;
    }
    FocusScope.of(context).unfocus();
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            NoteDetail(store: widget.store, vaultId: widget.vaultId, id: id),
      ),
    );
    // 内容变化由 libraryRevisionProvider 通知；单纯阅读后保留已加载的页。
  }

  static final image = RegExp(r'!\[[^\]]*\]\(attachment:([a-fA-F0-9-]{36})\)');
  Widget card(db.Row n) {
    final id = n['id'] as String;
    final body = (n['excerpt'] ?? n['body']) as String? ?? '';
    final cover = image.firstMatch(body)?.group(1);
    final excerpt = body.replaceAll(image, '').trim();
    final updated = DateTime.tryParse(n['updatedAt'] as String? ?? '')
        ?.toLocal();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final picked = selecting && selected.contains(id);
    final favorite = n['favorite'] == true;
    final l = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        color: picked ? colors.primaryContainer : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: picked
              ? BorderSide(color: colors.primary, width: 1.5)
              : BorderSide.none,
        ),
        child: Semantics(
          selected: selecting ? picked : null,
          button: true,
          child: InkWell(
            onTap: () => open(id),
            onLongPress: () {
              FocusScope.of(context).unfocus();
              selecting = true;
              toggle(id);
            },
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (cover != null)
                  _Cover(
                    key: ValueKey((widget.vaultId, cover)),
                    store: widget.store,
                    vault: widget.vaultId,
                    id: cover,
                  ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              n['title'] as String,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                height: 1.3,
                              ),
                            ),
                          ),
                          if (selecting)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                start: 6,
                              ),
                              child: Icon(
                                picked
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 19,
                                color: picked ? colors.primary : colors.outline,
                              ),
                            ),
                        ],
                      ),
                      if (excerpt.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            excerpt,
                            // 读屏浏览卡片时只读简短摘要，详情仍可读完整正文。
                            semanticsLabel: excerpt.length > 60
                                ? '${excerpt.characters.take(60)}…'
                                : null,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colors.onSurfaceVariant,
                              height: 1.45,
                            ),
                          ),
                        ),
                      if (updated != null || favorite)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Row(
                            children: [
                              if (updated != null)
                                Expanded(
                                  child: Text(
                                    MaterialLocalizations.of(context)
                                        .formatShortDate(updated),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              if (favorite)
                                Icon(
                                  Icons.star_rounded,
                                  size: 17,
                                  color: colors.primary,
                                  semanticLabel: l.kbFav,
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Cover extends StatefulWidget {
  const _Cover({
    super.key,
    required this.store,
    required this.vault,
    required this.id,
  });
  final db.LibraryStore store;
  final String vault, id;
  @override
  State<_Cover> createState() => _CoverState();
}

class _CoverState extends State<_Cover> {
  late final file = widget.store
      .vault(widget.vault)
      .then((v) => v.attachment(widget.id));
  @override
  Widget build(BuildContext context) => FutureBuilder<db.Row?>(
    future: file,
    builder: (context, s) {
      final item = s.data;
      if (item == null || !(item['mime'] as String).startsWith('image/')) {
        return const SizedBox.shrink();
      }
      return Image.file(
        File(item['path'] as String),
        height: 104,
        cacheWidth: 480,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
      );
    },
  );
}
