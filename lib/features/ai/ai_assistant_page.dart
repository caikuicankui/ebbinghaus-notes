import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../library/data/library_store.dart' as db;
import '../library/library_context.dart';
import '../review/domain/scheduler.dart';
import 'ai_provider.dart';
import 'ai_strings.dart';

class AiAssistantButton extends StatefulWidget {
  const AiAssistantButton({
    super.key,
    required this.vault,
    required this.title,
    required this.body,
    this.provider = const CompatibleAi(),
  });
  final db.VaultStore vault;
  final String title, body;
  final AiProvider provider;

  @override
  State<AiAssistantButton> createState() => _AiButtonState();
}

class _AiButtonState extends State<AiAssistantButton> {
  late final config = AiConfig.read();

  @override
  Widget build(BuildContext context) => FutureBuilder<AiConfig>(
    future: config,
    builder: (context, snapshot) {
      final current = snapshot.data;
      if (current == null || !current.enabled) return const SizedBox.shrink();
      return IconButton(
        tooltip: AppLocalizations.of(context)!.stageAi,
        icon: const Icon(Icons.auto_awesome_outlined),
        onPressed: () async {
          final saved = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (_) => _Assistant(
                vault: widget.vault,
                title: widget.title,
                body: widget.body,
                provider: widget.provider,
                config: current,
              ),
            ),
          );
          if (saved == true && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(AppLocalizations.of(context)!.editorSaved),
              ),
            );
          }
        },
      );
    },
  );
}

class _Assistant extends ConsumerStatefulWidget {
  const _Assistant({
    required this.vault,
    required this.body,
    required this.title,
    required this.provider,
    required this.config,
  });
  final db.VaultStore vault;
  final String title, body;
  final AiProvider provider;
  final AiConfig config;
  @override
  ConsumerState<_Assistant> createState() => _AssistantState();
}

class _AssistantState extends ConsumerState<_Assistant> {
  late final source = TextEditingController(text: widget.body);
  final draft = TextEditingController();
  final title = TextEditingController();
  int task = 0;
  bool busy = false, editing = false;
  String? error;

  @override
  void dispose() {
    source.dispose();
    draft.dispose();
    title.dispose();
    super.dispose();
  }

  Future<bool> confirm(String heading, Widget content, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(heading),
          content: SingleChildScrollView(child: content),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(AppLocalizations.of(ctx)!.vaultCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> generate(String selection) async {
    if (busy) return;
    final config = widget.config;
    final instruction = context.aiTasks[task];
    try {
      // 快照既是确认框中的内容也是实际请求，不能在授权后再取当前选区。
      final endpoint = config.uri;
      final yes = await confirm(
        context.ai('确认发送给 AI', 'Review before sending'),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Text(
              '${context.ai("服务商", "Provider")} · ${endpoint.authority}\n$endpoint\n${context.ai("模型", "Model")} · ${config.model}',
            ),
            Text(
              context.ai(
                '下方的指令和选区将发送给第三方，可能产生费用。',
                'The provider will receive this instruction and selection. Charges may apply.',
              ),
            ),
            Text(instruction, style: Theme.of(context).textTheme.titleMedium),
            Text(selection),
          ],
        ),
        context.ai('确认发送', 'Send'),
      );
      if (!yes || !mounted) return;
      setState(() {
        busy = true;
        error = null;
      });
      final latest = await AiConfig.read();
      if (!mounted) return;
      if (!latest.enabled ||
          latest.endpoint != config.endpoint ||
          latest.model != config.model) {
        throw const FormatException();
      }
      final response = await widget.provider.generate(
        config,
        instruction,
        selection,
      );
      if (!mounted) return;
      draft.text = response;
      title.text = '${widget.title} · $instruction';
      editing = true;
    } catch (_) {
      if (mounted) error = context.aiError;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    if (busy) return;
    if (title.text.trim().isEmpty || draft.text.trim().isEmpty) {
      setState(
        () => error = context.ai('请填写标题和正文。', 'Enter the title and body.'),
      );
      return;
    }
    setState(() => busy = true);
    try {
      // 只写入新笔记，不传原文 ID 或原笔记的草稿键。
      await widget.vault.saveNote({
        'title': title.text.trim(),
        'body': draft.text,
        'learningDate': dateOnly(DateTime.now()),
      });
      if (!mounted) return;
      notifyLibraryChanged(ref);
      Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = AppLocalizations.of(context)!.editorFailure;
        });
      }
    }
  }

  Future<void> leave() async {
    if (!editing || busy) return;
    final discard = await confirm(
      context.ai('放弃草稿？', 'Discard draft?'),
      Text(
        context.ai(
          '尚未保存的 AI 草稿将丢失，原笔记不变。',
          'The unsaved draft will be lost. Your original note will stay intact.',
        ),
      ),
      context.ai('放弃草稿', 'Discard draft'),
    );
    if (discard && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final tasks = context.aiTasks;
    return PopScope<bool>(
      canPop: !editing,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(editing ? context.ai('AI 草稿', 'AI draft') : l.stageAi),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (!editing) ...[
                DropdownButtonFormField<int>(
                  initialValue: task,
                  isExpanded: true,
                  items: [
                    for (final entry in tasks.indexed)
                      DropdownMenuItem(value: entry.$1, child: Text(entry.$2)),
                  ],
                  onChanged: busy ? null : (v) => setState(() => task = v!),
                ),
                const SizedBox(height: 16),
                Text(
                  context.ai(
                    '长按选择需要处理的文字。只会发送你确认的内容。',
                    'Long-press to select text. Only the content you confirm will be sent.',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: source,
                  readOnly: true,
                  minLines: 4,
                  maxLines: 9,
                  decoration: InputDecoration(
                    labelText: context.ai('原文', 'Source text'),
                  ),
                ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: busy
                        ? null
                        : () => source.selection = TextSelection(
                            baseOffset: 0,
                            extentOffset: source.text.length,
                          ),
                    child: Text(context.ai('选中全文', 'Select all')),
                  ),
                ),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: source,
                  builder: (context, value, _) {
                    final selection = value.selection;
                    final text = selection.isValid
                        ? selection.textInside(value.text)
                        : '';
                    if (text.length > aiMaxChars) {
                      return Text(
                        context.ai(
                          '选区过长，请缩短后重试。',
                          'Please select a shorter passage.',
                        ),
                      );
                    }
                    return FilledButton(
                      onPressed: busy || text.trim().isEmpty
                          ? null
                          : () => generate(text),
                      child: Text(context.ai('预览发送内容', 'Review selection')),
                    );
                  },
                ),
              ] else ...[
                Text(
                  context.ai(
                    '请核对并编辑结果。保存时将另建一篇笔记，原文保持不变。',
                    'Review and edit the draft. Saving creates a new note and leaves the original intact.',
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: title,
                  readOnly: busy,
                  decoration: InputDecoration(labelText: l.editorTitle),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: draft,
                  readOnly: busy,
                  minLines: 6,
                  maxLines: null,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: busy ? null : save,
                  child: Text(context.ai('保存为新笔记', 'Save as new note')),
                ),
              ],
              if (busy) const LinearProgressIndicator(),
              if (error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
