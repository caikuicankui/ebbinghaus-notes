import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../ai/ai_assistant_page.dart';
import '../../editor/note_editor.dart';
import '../../editor/note_preview.dart';
import '../data/library_store.dart' as db;
import 'library_dialogs.dart';
import 'note_page.dart';
import '../../review/presentation/plan_page.dart';

typedef _Details = ({
  db.VaultStore vault,
  db.Row note,
  String body,
  bool fromDraft,
  List<db.Row> items,
  List<db.Row> links,
  List<db.Row> back,
  List<db.Row> folders,
});

class NoteDetail extends StatefulWidget {
  const NoteDetail({
    super.key,
    required this.store,
    required this.vaultId,
    required this.id,
  });
  final db.LibraryStore store;
  final String vaultId, id;
  @override
  State<NoteDetail> createState() => _NoteDetailState();
}

class _NoteDetailState extends State<NoteDetail> {
  late Future<_Details> data = load();
  bool showSource = false;
  Future<_Details> load() async {
    final v = await widget.store.vault(widget.vaultId);
    final n = await v.note(widget.id);
    if (n == null) throw StateError('Missing note');
    final saved = n['body'] as String? ?? '';
    final draft = await v.draft(widget.id);
    final draftBody = draft?['body'];
    final fromDraft =
        draftBody is String &&
        draftBody.trim().isNotEmpty &&
        draftBody != saved &&
        (saved.trim().isEmpty || draft?['version'] == n['version']);
    return (
      body: fromDraft ? draftBody : saved,
      fromDraft: fromDraft,
      vault: v,
      note: n,
      items: await v.items(widget.id),
      links: await v.links(widget.id),
      back: await v.backlinks(widget.id),
      folders: await v.folders(),
    );
  }

  Future<void> plan(_Details d, [String? item]) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => PlanPage(vault: d.vault, note: d.note, itemId: item),
      ),
    );
    refresh();
  }

  void refresh() {
    if (mounted) {
      setState(() {
        data = load();
      });
    }
  }

  String? localTime(String? value) {
    if (value == null) return null;
    final date = DateTime.tryParse(value)?.toLocal();
    if (date == null) return value;
    final locale = MaterialLocalizations.of(context);
    final time = locale.formatTimeOfDay(
      TimeOfDay.fromDateTime(date),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return '${locale.formatShortDate(date)}  $time';
  }

  Future<void> openNote(String id) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            NoteDetail(store: widget.store, vaultId: widget.vaultId, id: id),
      ),
    );
    refresh();
  }

  Future<void> edit() async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => NoteEditor(
          store: widget.store,
          vaultId: widget.vaultId,
          noteId: widget.id,
        ),
      ),
    );
    refresh();
  }

  Future<void> rebind(_Details d, db.Row item) async {
    final l = AppLocalizations.of(context)!;
    TextSelection? range;
    final result = await showDialog<TextSelection>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, change) => AlertDialog(
          title: Text(l.kbRebind),
          content: SingleChildScrollView(
            child: SelectableText(
              d.note['body'],
              onSelectionChanged: (s, _) => change(() => range = s),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l.kbCancel),
            ),
            FilledButton(
              onPressed: range != null && !range!.isCollapsed
                  ? () => Navigator.pop(ctx, range)
                  : null,
              child: Text(l.kbConfirm),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;
    try {
      await d.vault.rebind(item['id'], result.start, result.end);
      refresh();
    } catch (_) {
      fail();
    }
  }

  void fail() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.kbFailed)),
      );
    }
  }

  Future<void> bind(_Details d, db.Row link) async {
    final l = AppLocalizations.of(context)!;
    final options = List<String>.from(link['candidates'] as List);
    String? target;
    try {
      if (options.isNotEmpty) {
        final notes = await Future.wait(options.map(d.vault.note));
        if (!mounted) return;
        target = await showDialog<String>(
          context: context,
          builder: (ctx) => SimpleDialog(
            title: Text(l.kbTarget),
            children: [
              for (final n in notes.nonNulls)
                ListTile(
                  title: Text(n['title']),
                  subtitle: Text(
                    [
                      if (n['folderId'] != null)
                        folderPath(d.folders, n['folderId']),
                      n['id'],
                    ].join(' · '),
                  ),
                  onTap: () => Navigator.pop(ctx, n['id']),
                ),
            ],
          ),
        );
      } else {
        target = await Navigator.push<String>(
          context,
          MaterialPageRoute(builder: (_) => _TargetPicker(vault: d.vault)),
        );
      }
      if (target != null) {
        await d.vault.bindLink(widget.id, link['raw'], target);
        refresh();
      }
    } catch (_) {
      fail();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return FutureBuilder<_Details>(
      future: data,
      builder: (ctx, s) {
        final d = s.data;
        final modified = localTime(d?.note['updatedAt']);
        return Scaffold(
          backgroundColor: colors.surface,
          appBar: AppBar(
            backgroundColor: colors.surface,
            actions: [
              if (d != null &&
                  d.note['trashedAt'] == null &&
                  d.body.trim().isNotEmpty)
                AiAssistantButton(
                  vault: d.vault,
                  title: d.note['title'],
                  body: d.body,
                ),
              if (d != null && d.body.trim().isNotEmpty)
                IconButton(
                  tooltip: showSource ? l.editorPreview : l.readOriginal,
                  onPressed: () => setState(() => showSource = !showSource),
                  icon: Icon(
                    showSource ? Icons.visibility_outlined : Icons.code_rounded,
                  ),
                ),
              if (d != null && d.note['trashedAt'] == null)
                IconButton(
                  tooltip: l.kbEdit,
                  onPressed: edit,
                  color: colors.primary,
                  icon: const Icon(Icons.edit_note_rounded, size: 28),
                ),
              const SizedBox(width: 8),
            ],
          ),
          body: s.hasError
              ? Center(
                  child: TextButton(onPressed: refresh, child: Text(l.retry)),
                )
              : d == null
              ? const Center(child: CircularProgressIndicator())
              : SafeArea(
                  top: false,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          d.note['title'],
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                          ),
                        ),
                      ),
                      if (modified != null || d.fromDraft)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 4,
                            children: [
                              if (modified != null)
                                Text(
                                  modified,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              if (d.fromDraft)
                                Text(
                                  l.readingDraft,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.primary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 24),
                      if (d.body.trim().isEmpty)
                        Text(
                          l.emptyBody,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        )
                      else if (showSource)
                        SelectableText(
                          d.body,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            height: 1.6,
                            fontFamily: 'monospace',
                          ),
                        )
                      else
                        Theme(
                          data: theme.copyWith(
                            textTheme: theme.textTheme.copyWith(
                              bodyMedium: theme.textTheme.bodyLarge?.copyWith(
                                height: 1.65,
                              ),
                            ),
                          ),
                          child: NotePreview(vault: d.vault, body: d.body),
                        ),
                      const SizedBox(height: 32),
                      if (d.note['trashedAt'] == null)
                        FilledButton.tonalIcon(
                          onPressed: () => plan(d),
                          icon: const Icon(Icons.event_repeat_rounded),
                          label: Text(l.rvPlan),
                        ),
                      const SizedBox(height: 16),
                      Material(
                        color: colors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(16),
                        clipBehavior: Clip.antiAlias,
                        child: ExpansionTileTheme(
                          data: const ExpansionTileThemeData(
                            shape: Border(),
                            collapsedShape: Border(),
                          ),
                          child: Column(
                            children: [
                              ExpansionTile(
                                leading: const Icon(Icons.info_outline_rounded),
                                title: Text(l.kbAttributes),
                                children: [
                                  for (final e in {
                                    l.kbSubject: d.note['subject'],
                                    l.kbChapter: d.note['chapter'],
                                    l.kbFolder: d.note['folderId'] == null
                                        ? null
                                        : folderPath(
                                            d.folders,
                                            d.note['folderId'],
                                          ),
                                    l.kbDifficulty: d.note['difficulty'],
                                    l.kbImportance: d.note['importance'],
                                    l.kbTag: (d.note['tags'] as List).join(
                                      ', ',
                                    ),
                                    l.kbStudy: d.note['learningDate'],
                                    l.kbCreated: localTime(d.note['createdAt']),
                                    l.kbModified: modified,
                                    l.kbId: d.note['id'],
                                  }.entries)
                                    if (e.value != null &&
                                        e.value.toString().isNotEmpty)
                                      ListTile(
                                        title: Text(e.key),
                                        subtitle: SelectableText(
                                          e.value.toString(),
                                        ),
                                      ),
                                ],
                              ),
                              ExpansionTile(
                                leading: const Icon(Icons.layers_outlined),
                                enabled: d.items.isNotEmpty,
                                title: Text('${l.kbItems} · ${d.items.length}'),
                                children: [
                                  for (final i in d.items)
                                    ListTile(
                                      title: Text(
                                        i['snapshot'],
                                        maxLines: 6,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      onTap: d.note['trashedAt'] == null
                                          ? () => plan(d, i['id'])
                                          : null,
                                      subtitle: i['stale'] == true
                                          ? Text(l.kbMissing)
                                          : null,
                                      trailing:
                                          i['stale'] == true &&
                                              d.note['trashedAt'] == null
                                          ? IconButton(
                                              tooltip: l.kbRebind,
                                              icon: const Icon(Icons.link),
                                              onPressed: () => rebind(d, i),
                                            )
                                          : null,
                                    ),
                                ],
                              ),
                              ExpansionTile(
                                leading: const Icon(Icons.link_rounded),
                                enabled: d.links.isNotEmpty,
                                title: Text('${l.kbLinks} · ${d.links.length}'),
                                children: [
                                  for (final link in d.links)
                                    ListTile(
                                      title: Text(link['raw']),
                                      subtitle: link['targetId'] == null
                                          ? Text(
                                              (link['candidates'] as List)
                                                      .isEmpty
                                                  ? l.kbMissing
                                                  : l.kbAmbiguous,
                                            )
                                          : null,
                                      onTap: link['targetId'] != null
                                          ? () => openNote(link['targetId'])
                                          : d.note['trashedAt'] == null
                                          ? () => bind(d, link)
                                          : null,
                                    ),
                                ],
                              ),
                              ExpansionTile(
                                leading: const Icon(
                                  Icons.subdirectory_arrow_left_rounded,
                                ),
                                enabled: d.back.isNotEmpty,
                                title: Text('${l.kbBack} · ${d.back.length}'),
                                children: [
                                  for (final n in d.back)
                                    ListTile(
                                      title: Text(n['title']),
                                      onTap: () => openNote(n['id']),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}

class _TargetPicker extends StatefulWidget {
  const _TargetPicker({required this.vault});
  final db.VaultStore vault;
  @override
  State<_TargetPicker> createState() => _TargetState();
}

class _TargetState extends State<_TargetPicker> {
  String query = '';
  late Future<NotePage> data = load();
  Future<NotePage> load({NotePage? previous}) => NotePage.load(
    (offset, limit) => widget.vault.notes(
      query: query,
      limit: limit,
      offset: offset,
      previewOnly: true,
    ),
    previous: previous,
  );
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l.kbTarget)),
      body: Column(
        children: [
          TextField(
            decoration: InputDecoration(labelText: l.kbSearch),
            onChanged: (s) => setState(() {
              query = s;
              data = load();
            }),
          ),
          Expanded(
            child: FutureBuilder(
              future: data,
              builder: (ctx, s) {
                if (s.hasError) {
                  return Center(
                    child: TextButton(
                      onPressed: () => setState(() {
                        data = load();
                      }),
                      child: Text(l.retry),
                    ),
                  );
                }
                if (!s.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final page = s.requireData;
                final rows = page.rows;
                return IgnorePointer(
                  ignoring: s.connectionState != ConnectionState.done,
                  child: ListView.builder(
                    itemCount: rows.length + (page.hasMore ? 1 : 0),
                    itemBuilder: (ctx, i) => i == rows.length
                        ? TextButton(
                            onPressed: () => setState(() {
                              data = load(previous: page);
                            }),
                            child: Text(l.kbMore),
                          )
                        : ListTile(
                            title: Text(rows[i]['title']),
                            subtitle: Text(rows[i]['id']),
                            onTap: () => Navigator.pop(ctx, rows[i]['id']),
                          ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
