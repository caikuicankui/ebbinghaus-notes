import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:go_router/go_router.dart';

import 'package:uuid/uuid.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../review/application/plan_defaults.dart';
import '../review/presentation/plan_page.dart';
import '../reminders/reminder_sync.dart';
import '../settings/settings.dart';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../library/data/library_store.dart' as data;
import '../library/library_context.dart';
import 'note_preview.dart';

class NoteEditor extends ConsumerStatefulWidget {
  const NoteEditor({
    super.key,
    required this.store,
    required this.vaultId,
    this.noteId,
    this.vaultMenu,
  });
  final data.LibraryStore store;
  final String vaultId;
  final String? noteId;
  final Widget? vaultMenu;

  @override
  ConsumerState<NoteEditor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<NoteEditor>
    with WidgetsBindingObserver {
  final fields = {
    for (final k in [
      'title',
      'body',
      'subject',
      'chapter',
      'tags',
      'importance',
      'difficulty',
    ])
      k: TextEditingController(),
  };
  final undo = UndoHistoryController();
  final characterCount = ValueNotifier(0);
  String countedText = '';
  final canStartAnother = ValueNotifier(false);
  late data.VaultStore vault;
  List<data.Row> folders = [];
  late Future<void> ready;
  late String draftKey = widget.noteId ?? 'new';
  String? id, folder, date;
  int? version;
  bool preview = false,
      favorite = false,
      busy = false,
      _changed = false,
      draftError = false,
      loaded = false;
  bool get changed => _changed;
  set changed(bool value) {
    _changed = value;
    if (mounted) canStartAnother.value = id != null && !value;
  }

  final scaffold = GlobalKey<ScaffoldState>();
  DateTime opened = DateTime.now();
  int revision = 0;
  bool leaving = false;
  bool autoPlan = true;
  bool explicitDate = false;
  String commandId = const Uuid().v4();
  late final SharedPreferences prefs;
  late String fallback;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    fallback = t.editorUntitled;
  }

  Timer? timer;
  Future<void> pending = Future.value();
  AppLocalizations get t => AppLocalizations.of(context)!;
  TextEditingController get body => fields['body']!;
  @override
  void initState() {
    super.initState();
    prefs = ref.read(sharedPreferencesProvider);
    WidgetsBinding.instance.addObserver(this);
    body.addListener(updateCount);
    ready = load();
  }

  void updateCount() {
    final text = body.text;
    final previous = countedText;
    if (previous == text) return;
    countedText = text;
    // 在文末续写时，组合符或表情可能与最后一个字素合并。
    // 只重算这段尾部，替换选区等其他编辑则按完整正文校准。
    if (previous.isNotEmpty && text.startsWith(previous)) {
      final start = previous.length - previous.characters.last.length;
      characterCount.value += text.substring(start).characters.length - 1;
    } else if (text.length < previous.length &&
        previous.startsWith(text) &&
        previous.length - text.length == previous.characters.last.length) {
      characterCount.value--;
    } else {
      characterCount.value = text.characters.length;
    }
  }

  Future<void> load() async {
    vault = await widget.store.vault(widget.vaultId);
    folders = await vault.folders();
    final note = widget.noteId == null
        ? null
        : await vault.note(widget.noteId!);
    if (widget.noteId != null && (note == null || note['trashedAt'] != null)) {
      throw StateError('Unavailable note');
    }
    final draft = await vault.draft(draftKey);
    if (!mounted) return;
    final row = draft ?? note ?? {};
    opened =
        DateTime.tryParse(note?['updatedAt'] as String? ?? '')?.toLocal() ??
        DateTime.now();
    id = widget.noteId;
    version = row['version'] ?? note?['version'];
    for (final e in fields.entries) {
      e.value.text = e.key == 'tags'
          ? (row['tags'] as List? ?? []).join(', ')
          : row[e.key]?.toString() ?? '';
    }
    folder = row['folderId'];
    favorite = row['favorite'] == true;
    date =
        row['learningDate'] ??
        DateTime.now().toIso8601String().split('T').first;
    explicitDate = row['learningDate'] != null;
    changed = draft != null;
    loaded = true;
  }

  data.Row snapshot() => {
    if (id != null) 'id': id,
    if (version != null) 'version': version,
    for (final e in fields.entries)
      e.key: e.key == 'tags'
          ? e.value.text
                .split(RegExp('[,，]'))
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toSet()
                .toList()
          : e.value.text,
    'folderId': folder,
    'learningDate': date,
    'favorite': favorite,
  };
  void edit() {
    // 编辑器跨天保留时，按首次输入当天排程。手动日期和恢复的草稿优先。
    if (id == null &&
        !explicitDate &&
        (fields['title']!.text.trim().isNotEmpty ||
            body.text.trim().isNotEmpty)) {
      date = DateTime.now().toIso8601String().split('T').first;
      explicitDate = true;
    }
    revision++;
    changed = true;
    if (draftError) setState(() => draftError = false);
    timer?.cancel();
    timer = Timer(const Duration(milliseconds: 300), flush);
  }

  void flush() {
    timer?.cancel();
    if (!loaded || !changed || busy) return;
    final row = snapshot();
    final generation = revision;
    final source = vault;
    final vaultId = widget.vaultId;
    if ((row['title'] as String).trim().isEmpty) {
      if (id == null && (row['body'] as String).trim().isEmpty) return;
      row['title'] = fallback;
    }
    pending = pending
        .then((_) async {
          if (generation != revision || !changed) return;
          if (id != null) {
            row['id'] = id;
            row['version'] = version;
          }
          // 在写入队列内判断首次保存，连续输入与重试都只建立一个计划。
          final createPlan = id == null && autoPlan;
          final saved = createPlan
              ? await source.schedules.saveNoteAndStart(
                  row,
                  draftKey: draftKey,
                  settings: {
                    ...planDefaults(
                      prefs.getString,
                      vaultId: vaultId,
                      subject: row['subject'],
                    ),
                    'autoWhole': true,
                  },
                  learningDay: row['learningDate'],
                  commandId: commandId,
                )
              : await source.saveNote(row, draftKey: draftKey);
          id = draftKey = saved;
          version = (row['version'] as int? ?? 0) + 1;
          changed = generation != revision;
          if (mounted) {
            notifyLibraryChanged(ref);
            if (createPlan &&
                !kIsWeb &&
                defaultTargetPlatform == TargetPlatform.android) {
              unawaited(enableReminders());
            }
            if (draftError) setState(() => draftError = false);
          }
        })
        .catchError((Object _) async {
          try {
            await source.saveDraft(draftKey, row);
          } catch (_) {}
          if (mounted) setState(() => draftError = true);
        });
  }

  Future<void> enableReminders() async {
    try {
      final enabled = await enablePlanRemindersOnce(prefs);
      if (enabled && mounted) notifyLibraryChanged(ref);
    } catch (_) {
      // 通知服务异常不影响已提交的笔记与计划，可在提醒设置里重试。
      if (mounted) message(t.rbFailed);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) flush();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    flush();
    timer?.cancel();
    body.removeListener(updateCount);
    characterCount.dispose();
    canStartAnother.dispose();
    undo.dispose();
    for (final field in fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  void message(String value) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(value)));
    }
  }

  Future<void> managePlan() async {
    if (busy) return;
    flush();
    setState(() => busy = true);
    try {
      await pending;
      if (!mounted || draftError || id == null) return;
      final note = await vault.note(id!);
      if (!mounted) return;
      if (note == null) throw StateError('Unavailable note');
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => PlanPage(vault: vault, note: note),
        ),
      );
    } catch (_) {
      if (mounted) message(t.rbFailed);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void resetEditor() {
    id = null;
    version = null;
    opened = DateTime.now();
    commandId = const Uuid().v4();
    autoPlan = true;
    explicitDate = false;
    draftKey = 'new';
    folder = null;
    changed = favorite = preview = leaving = false;
    date = opened.toIso8601String().split('T').first;
    for (final controller in fields.values) {
      controller.clear();
    }
  }

  void insert(String prefix, [String suffix = '']) {
    final sel = body.selection;
    final a = sel.isValid ? sel.start : body.text.length,
        b = sel.isValid ? sel.end : a;
    body.value = TextEditingValue(
      text: body.text.replaceRange(
        a,
        b,
        '$prefix${body.text.substring(a, b)}$suffix',
      ),
      selection: TextSelection(
        baseOffset: a + prefix.length,
        extentOffset: b + prefix.length,
      ),
    );
    edit();
  }

  Future<void> attach() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: [
          'png',
          'jpg',
          'jpeg',
          'gif',
          'webp',
          'mp3',
          'wav',
          'ogg',
          'm4a',
          'aac',
        ],
      );
      if (files.isEmpty || !mounted) return;
      final file = files.single;
      final attachment = await vault.importAttachment(
        draftKey,
        file.name,
        file.xFile.openRead(),
      );
      if (mounted) {
        insert(
          '![${file.name.replaceAll(RegExp(r'[\[\]\r\n]'), '')}](attachment:${attachment['id']})',
        );
      }
    } catch (_) {
      if (mounted) message(t.editorFailure);
    }
  }

  Future<void> split(String mode) async {
    if (id == null || changed) {
      message(t.editorSavedFirst);
      return;
    }
    final ranges = <TextRange>[];
    if (mode == 'whole' && body.text.isNotEmpty) {
      ranges.add(TextRange(start: 0, end: body.text.length));
    }
    if (mode == 'select' &&
        body.selection.isValid &&
        !body.selection.isCollapsed) {
      ranges.add(body.selection);
    }
    if (mode == 'headings') {
      final starts = <int>[];
      String? fence;
      for (final line in RegExp(
        r'^.*$',
        multiLine: true,
      ).allMatches(body.text)) {
        final text = line.group(0)!.trimLeft();
        final marker = RegExp(r'^(\x60{3,}|~{3,})').firstMatch(text)?.group(1);
        if (marker != null) {
          if (fence == null) {
            fence = marker;
          } else if (marker.startsWith(fence)) {
            fence = null;
          }
          continue;
        }
        if (fence == null && RegExp(r'^#{1,6}\s+').hasMatch(text)) {
          starts.add(line.start);
        }
      }
      for (var i = 0; i < starts.length; i++) {
        ranges.add(
          TextRange(
            start: starts[i],
            end: i + 1 < starts.length ? starts[i + 1] : body.text.length,
          ),
        );
      }
    }
    if (ranges.isEmpty) {
      message(mode == 'headings' ? t.editorNoHeading : t.editorNoSelection);
      return;
    }
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.editorSplit),
        content: SingleChildScrollView(
          child: Text(
            ranges
                .map((r) => r.textInside(body.text).trim().split('\n').first)
                .join('\n'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t.editorCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t.editorConfirm),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    try {
      for (final r in ranges) {
        await vault.split(id!, r.start, r.end);
      }
      if (mounted) {
        notifyLibraryChanged(ref);
        message(t.editorSavedItems);
      }
    } catch (_) {
      if (mounted) message(t.editorFailure);
    }
  }

  Widget field(String name, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextField(
      controller: fields[name],
      onChanged: (_) => edit(),
      decoration: InputDecoration(labelText: label),
    ),
  );
  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: ready,
    builder: (context, s) {
      if (s.hasError) {
        return Center(
          child: TextButton(
            onPressed: () => setState(() {
              ready = load();
            }),
            child: Text('${t.editorMissing} · ${t.retry}'),
          ),
        );
      }
      if (!loaded) return const Center(child: CircularProgressIndicator());
      final locale = MaterialLocalizations.of(context);
      final theme = Theme.of(context);
      final colors = theme.colorScheme;
      final titleStyle = theme.textTheme.headlineMedium;
      final bodyStyle = theme.textTheme.bodyLarge?.copyWith(
        fontSize: 17,
        height: 1.65,
      );
      final meta = theme.textTheme.bodySmall;
      Future<void> leave() async {
        if (busy || leaving) return;
        FocusManager.instance.primaryFocus?.unfocus();
        flush();
        await pending;
        if (!context.mounted || draftError) return;
        setState(() => leaving = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          if (widget.noteId != null) {
            Navigator.pop(context);
          } else {
            context.go('/library');
            setState(resetEditor);
          }
        });
      }

      return PopScope(
        canPop: leaving || scaffold.currentState?.isDrawerOpen == true,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) leave();
        },
        child: Scaffold(
          key: scaffold,
          backgroundColor: colors.surface,
          onDrawerChanged: (_) => setState(() {}),
          appBar: AppBar(
            backgroundColor: colors.surface,
            leading: BackButton(onPressed: leave),
            actions: [
              IconButton(
                onPressed: () => scaffold.currentState?.openDrawer(),
                tooltip: t.editorProperties,
                icon: const Icon(Icons.more_horiz_rounded, size: 28),
              ),
            ],
          ),
          drawerEdgeDragWidth: MediaQuery.sizeOf(context).width,
          body: SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                // 外层 Scaffold 可能已经扣除了键盘高度，按实际剩余空间布局。
                final compact =
                    constraints.maxHeight <
                    120 + 10 * MediaQuery.textScalerOf(context).scale(14);
                return Padding(
                  padding: EdgeInsets.fromLTRB(20, compact ? 0 : 8, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        label: t.editorTitle,
                        child: TextField(
                          controller: fields['title'],
                          onChanged: (_) => edit(),
                          style: compact
                              ? theme.textTheme.titleLarge
                              : titleStyle,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration.collapsed(
                            hintText: null,
                            hint: ExcludeSemantics(child: Text(t.editorTitle)),
                            hintStyle:
                                (compact
                                        ? theme.textTheme.titleLarge
                                        : titleStyle)
                                    ?.copyWith(color: colors.onSurfaceVariant),
                          ),
                        ),
                      ),
                      if (!compact) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          children: [
                            Text(
                              '${locale.formatShortDate(opened)}  ${locale.formatTimeOfDay(TimeOfDay.fromDateTime(opened))}',
                              style: meta,
                            ),
                            Container(
                              width: 1,
                              height: 12,
                              color: colors.outlineVariant,
                            ),
                            ValueListenableBuilder<int>(
                              valueListenable: characterCount,
                              builder: (_, count, _) =>
                                  Text(t.editorCount(count), style: meta),
                            ),
                          ],
                        ),
                      ],
                      SizedBox(height: compact ? 6 : 24),
                      Expanded(
                        child: preview
                            ? SingleChildScrollView(
                                child: NotePreview(
                                  vault: vault,
                                  body: body.text,
                                ),
                              )
                            : Semantics(
                                label: t.noteBodyHeading,
                                child: TextField(
                                  controller: body,
                                  undoController: undo,
                                  expands: true,
                                  maxLines: null,
                                  textAlignVertical: TextAlignVertical.top,
                                  onChanged: (_) => edit(),
                                  style: bodyStyle,
                                  decoration: InputDecoration.collapsed(
                                    hintText: t.editorHint,
                                    hintStyle: bodyStyle?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                      ),
                      if (draftError)
                        TextButton(
                          onPressed: flush,
                          child: Text(t.editorWriteError),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          drawer: Drawer(
            child: SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.editorTools,
                          style: theme.textTheme.titleLarge,
                        ),
                      ),
                      IconButton(
                        onPressed: () => scaffold.currentState?.closeDrawer(),
                        tooltip: locale.closeButtonTooltip,
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (widget.vaultMenu != null) ...[
                    Card(child: widget.vaultMenu),
                    const SizedBox(height: 16),
                  ],
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextButton.icon(
                            onPressed: () {
                              scaffold.currentState?.closeDrawer();
                              setState(() => preview = !preview);
                            },
                            icon: Icon(preview ? Icons.edit : Icons.visibility),
                            label: Text(
                              preview ? t.editorSource : t.editorPreview,
                            ),
                          ),
                          if (!preview) ...[
                            const Divider(),
                            Wrap(
                              alignment: WrapAlignment.spaceEvenly,
                              children: [
                                PopupMenuButton<(String, String)>(
                                  tooltip: t.editorFormat,
                                  icon: const Icon(Icons.text_format),
                                  onSelected: (v) {
                                    scaffold.currentState?.closeDrawer();
                                    insert(v.$1, v.$2);
                                  },
                                  itemBuilder: (_) => [
                                    for (final v in [
                                      ('H1', '# ', ''),
                                      ('B', '**', '**'),
                                      ('I', '*', '*'),
                                      ('S', '~~', '~~'),
                                      ('1.', '1. ', ''),
                                      ('•', '- ', ''),
                                      ('❝', '> ', ''),
                                      ('☑', '- [ ] ', ''),
                                      ('―', '\n---\n', ''),
                                      (
                                        '⌗',
                                        '\n| A | B |\n|---|---|\n| | |\n',
                                        '',
                                      ),
                                      ('Code', '\x60', '\x60'),
                                      (
                                        '{ }',
                                        '\x60\x60\x60dart\n',
                                        '\n\x60\x60\x60',
                                      ),
                                      ('Σ', r'$', r'$'),
                                      ('∑', r'$$', r'$$'),
                                      ('URL', '[', '](https://)'),
                                      ('[[ ]]', '[[', ']]'),
                                    ])
                                      PopupMenuItem(
                                        value: (v.$2, v.$3),
                                        child: Text(v.$1),
                                      ),
                                  ],
                                ),
                                IconButton(
                                  tooltip: t.editorUndo,
                                  onPressed: undo.undo,
                                  icon: const Icon(Icons.undo),
                                ),
                                IconButton(
                                  tooltip: t.editorRedo,
                                  onPressed: undo.redo,
                                  icon: const Icon(Icons.redo),
                                ),
                                IconButton(
                                  tooltip: t.editorFile,
                                  onPressed: attach,
                                  icon: const Icon(Icons.attach_file),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: ExpansionTile(
                      shape: const Border(),
                      leading: Icon(Icons.tune_rounded, color: colors.primary),
                      childrenPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      title: Text(t.editorProperties),
                      children: [
                        field('subject', t.editorSubject),
                        field('chapter', t.editorChapter),
                        field('tags', t.editorTags),
                        field('importance', t.editorImportance),
                        field('difficulty', t.editorDifficulty),
                        DropdownButtonFormField<String>(
                          initialValue: folders.any((f) => f['id'] == folder)
                              ? folder
                              : null,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: t.editorFolder,
                          ),
                          items: [
                            DropdownMenuItem(
                              value: null,
                              child: Text(t.editorRoot),
                            ),
                            for (final f in folders)
                              DropdownMenuItem(
                                value: f['id'] as String,
                                child: Text(f['name']),
                              ),
                          ],
                          onChanged: (v) {
                            setState(() => folder = v);
                            edit();
                          },
                        ),
                        ListTile(
                          title: Text(t.editorDate),
                          subtitle: Text(date ?? ''),
                          onTap: () async {
                            final d = await showDatePicker(
                              context: context,
                              initialDate:
                                  DateTime.tryParse(date ?? '') ??
                                  DateTime.now(),
                              firstDate: DateTime(1),
                              lastDate: DateTime(9999),
                            );
                            if (d != null && mounted) {
                              explicitDate = true;
                              setState(
                                () =>
                                    date = d.toIso8601String().split('T').first,
                              );
                              edit();
                            }
                          },
                        ),
                        SwitchListTile(
                          title: Text(t.editorFavorite),
                          value: favorite,
                          onChanged: (v) {
                            setState(() => favorite = v);
                            edit();
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (widget.noteId == null)
                    ValueListenableBuilder<bool>(
                      valueListenable: canStartAnother,
                      builder: (_, enabled, button) => id == null
                          ? SwitchListTile.adaptive(
                              title: Text(t.rvAutoPlan),
                              value: autoPlan,
                              onChanged:
                                  fields['title']!.text.trim().isNotEmpty ||
                                      body.text.trim().isNotEmpty
                                  ? null
                                  : (v) => setState(() => autoPlan = v),
                            )
                          : Column(
                              children: [
                                ListTile(
                                  leading: const Icon(
                                    Icons.event_repeat_rounded,
                                  ),
                                  title: Text(t.rvPlan),
                                  onTap: busy ? null : managePlan,
                                ),
                                if (enabled) button!,
                              ],
                            ),
                      child: TextButton(
                        onPressed: busy ? null : () => setState(resetEditor),
                        child: Text(t.editorAnother),
                      ),
                    ),
                  const SizedBox(height: 16),
                  Card(
                    child: ExpansionTile(
                      title: Text(t.editorSplit),
                      leading: Icon(
                        Icons.call_split_rounded,
                        color: colors.primary,
                      ),
                      shape: const Border(),
                      children: [
                        for (final e in [
                          ('whole', t.editorWhole),
                          ('select', t.editorSelect),
                          ('headings', t.editorHeadings),
                        ])
                          ListTile(onTap: () => split(e.$1), title: Text(e.$2)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
