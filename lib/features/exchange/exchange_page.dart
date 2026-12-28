import '../../design/inset_group.dart';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../library/data/library_store.dart' show VaultStore;
import '../library/library_context.dart';
import '../review/presentation/plan_form.dart';
import 'exchange_file.dart';
import 'exchange_formats.dart';
import 'exchange_library.dart';
import 'exchange_platform.dart';

class ExchangePage extends ConsumerStatefulWidget {
  const ExchangePage({
    super.key,
    required this.vault,
    this.vaultName,
    this.incoming = const [],
  });
  final VaultStore vault;
  final String? vaultName;
  final List<ExchangeFile> incoming;
  @override
  ConsumerState<ExchangePage> createState() => _ExchangeState();
}

class _ExchangeState extends ConsumerState<ExchangePage> {
  ImportPreview? preview;
  ExchangeLibrary? library;
  bool busy = false;
  String policy = 'skip', message = '';
  List<String> report = [];
  Map<String, dynamic>? plan;
  AppLocalizations get t => AppLocalizations.of(context)!;
  @override
  void initState() {
    super.initState();
    if (widget.incoming.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) choose(widget.incoming);
      });
    }
  }

  Future<void> run(Future<void> Function() action) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      await action();
    } catch (_) {
      if (mounted) message = t.exFailed;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> choose([List<ExchangeFile>? given]) => run(() async {
    final files = given ?? await ExchangePlatform.pick();
    if (files.isEmpty) return;
    final data = await compute(parseExchange, files);
    final lib = ExchangeLibrary(widget.vault);
    await lib.load();
    if (!mounted) return;
    library = lib;
    preview = data;
    report = [];
    plan = null;
    policy = 'skip';
  });
  Future<void> apply() async {
    if (policy == 'update') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(t.fmtUpdateAsk),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(t.kbCancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(t.kbConfirm),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    await run(() async {
      final data = preview!, lib = library!, strings = t;
      final results = [for (final e in data.errors) '${strings.exFailed} · $e'];
      for (final n in data.all) {
        try {
          final saved = await lib.write(n, policy, plan);
          results.add(
            '${saved ? strings.exDone : strings.exSkipped} · ${n.source}${n.warnings.isEmpty ? '' : ' · ${strings.fmtUnresolved}: ${n.warnings.join(', ')}'}',
          );
        } catch (_) {
          results.add('${strings.exFailed} · ${n.source}');
        }
      }
      if (!mounted) return;
      notifyLibraryChanged(ref);
      report = results;
      preview = null;
    });
  }

  Future<void> export(String kind) => run(() async {
    final lib = ExchangeLibrary(widget.vault);
    await lib.load();
    final ok = await ExchangePlatform.save(
      'notes.$kind',
      await lib.export(kind),
    );
    if (ok && mounted) message = t.exDone;
  });
  Widget mapping(
    ExchangeTable tab,
    int current,
    String label,
    ValueChanged<int> change,
  ) => DropdownButtonFormField<int>(
    key: ValueKey((tab, label)),
    initialValue: current,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (var i = 0; i < tab.rows.first.length; i++)
        DropdownMenuItem(
          value: i,
          child: Text(
            '${i + 1} · ${tab.rows.first[i]}',
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ],
    onChanged: (v) {
      if (v != null) setState(() => change(v));
    },
  );
  @override
  Widget build(BuildContext context) {
    final data = preview;
    final entries = data?.all.toList() ?? [];
    final seen = <String>{};
    final conflicts = [for (final n in entries) conflict(n, seen)];
    return Scaffold(
      appBar: AppBar(title: Text(t.exExchange)),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: busy,
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList.list(
                  children: [
                    if (busy) const LinearProgressIndicator(),
                    InsetGroup(
                      padding: const EdgeInsets.all(16),
                      spacing: 12,
                      children: [
                        Text(
                          '${t.exCurrent} · ${widget.vaultName ?? widget.vault.id}',
                        ),
                        FilledButton.icon(
                          onPressed: choose,
                          icon: const Icon(Icons.file_open),
                          label: Text(t.fmtChoose),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    InsetGroup(
                      padding: const EdgeInsets.all(16),
                      spacing: 12,
                      children: [
                        Text(
                          t.fmtExport,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final k in ['md', 'csv', 'zip'])
                              OutlinedButton(
                                onPressed: () => export(k),
                                child: Text(k.toUpperCase()),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (message.isNotEmpty) Text(message),
                    if (data != null) ...[
                      Text(
                        '${t.fmtPreview} · ${entries.length}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      for (final tab in data.tables) ...[
                        Text(tab.source),
                        mapping(
                          tab,
                          tab.title,
                          t.kbTitle,
                          (v) => tab.title = v,
                        ),
                        mapping(
                          tab,
                          tab.body,
                          t.noteBodyHeading,
                          (v) => tab.body = v,
                        ),
                      ],
                      DropdownButton<String>(
                        value: policy,
                        items: [
                          for (final v in {
                            'skip': t.fmtSkip,
                            'copy': t.fmtCopy,
                            'update': t.fmtUpdate,
                          }.entries)
                            DropdownMenuItem(
                              value: v.key,
                              child: Text(v.value),
                            ),
                        ],
                        onChanged: (v) => setState(() => policy = v!),
                      ),
                      ListTile(
                        title: Text(
                          plan == null
                              ? t.fmtOnly
                              : '${t.fmtPlan} · ${plan!['day']}',
                        ),
                        trailing: plan == null
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.close),
                                tooltip: t.fmtOnly,
                                onPressed: () => setState(() => plan = null),
                              ),
                        onTap: () async {
                          final day = DateTime.now()
                              .toIso8601String()
                              .substring(0, 10);
                          final value = await choosePlan(
                            context,
                            day: plan?['day'] ?? day,
                            vaultId: widget.vault.id,
                          );
                          if (mounted && value != null) {
                            setState(() => plan = value);
                          }
                        },
                      ),
                      FilledButton(
                        onPressed: entries.isEmpty ? null : apply,
                        child: Text(t.fmtImport),
                      ),
                      for (final err in data.errors)
                        Text('${t.exFailed} · $err'),
                    ],
                    if (report.isNotEmpty)
                      Text(
                        t.fmtStatus,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                  ],
                ),
              ),
              SliverList.builder(
                itemCount: entries.length,
                itemBuilder: (_, i) {
                  final n = entries[i];
                  return ExpansionTile(
                    title: Text(n.title),
                    subtitle: Text(
                      [
                        n.source,
                        if (conflicts[i]) t.fmtConflict,
                        '${t.exFiles} · ${n.assets.length}',
                      ].join(' · '),
                    ),
                    children: [
                      ListTile(
                        title: SelectableText(n.body),
                        subtitle: Text(
                          [
                            ...n.assets.keys,
                            if (n.warnings.isNotEmpty)
                              '${t.fmtUnresolved} · ${n.warnings.join(', ')}',
                          ].join('\n'),
                        ),
                      ),
                    ],
                  );
                },
              ),
              SliverList.builder(
                itemCount: report.length,
                itemBuilder: (_, i) => ListTile(title: Text(report[i])),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool conflict(ExchangeNote note, Set<String> seen) {
    final k = library!.key(note.folder, note.title);
    final repeated = !seen.add(k);
    return repeated || library!.known.containsKey(k);
  }
}
