import '../../../design/inset_group.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../library/data/library_store.dart' as db;
import '../../library/library_context.dart';
import '../domain/scheduler.dart';
import 'plan_form.dart';

class ArchivePage extends ConsumerStatefulWidget {
  const ArchivePage({super.key, required this.vault});
  final db.VaultStore vault;
  @override
  ConsumerState<ArchivePage> createState() => _ArchivePageState();
}

class _ArchivePageState extends ConsumerState<ArchivePage> {
  final count = TextEditingController(text: '5');
  final filters = <String, String>{};
  bool oldest = false, busy = false, reveal = false;
  late Future<({List<db.Row> rows, db.Row? session, List<db.Row> folders})>
  data = load();
  AppLocalizations get l => AppLocalizations.of(context)!;
  Future<({List<db.Row> rows, db.Row? session, List<db.Row> folders})>
  load() async => (
    rows: await widget.vault.archive.candidates(),
    session: await widget.vault.archive.current(),
    folders: await widget.vault.folders(),
  );
  @override
  void dispose() {
    count.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() work) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await work();
      if (mounted) notifyLibraryChanged(ref);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l.rbFailed)));
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          reveal = false;
          data = load();
        });
      }
    }
  }

  Future<void> outcome(db.Row session, db.Row row, bool mastered) async {
    PlanOptions? options;
    if (!mastered) {
      final restart = await showDialog<bool>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(l.stReinforce),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l.stStay),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l.rvRestart),
            ),
          ],
        ),
      );
      if (restart == null || !mounted) return;
      if (restart) {
        options = await choosePlan(
          context,
          day: dateOnly(DateTime.now()),
          vaultId: widget.vault.id,
          subject: row['subject'],
          restarting: true,
        );
        if (options == null || !mounted) return;
      }
    }
    await run(
      () => widget.vault.archive.answer(
        session['id'],
        row['id'],
        mastered,
        restart: options,
      ),
    );
  }

  Future<void> period(db.Row r) async {
    int? days = r['period'];
    bool enabled = r['enabled'] == 1;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: Text(l.stPeriod),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                value: enabled,
                title: Text(l.stLongEnabled),
                onChanged: (v) => update(() => enabled = v),
              ),
              TextFormField(
                initialValue: days.toString(),
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l.stDays),
                onChanged: (s) => update(() => days = int.tryParse(s)),
              ),
              if (days != null && days! > 0 && days! <= 36500 && enabled)
                Text(addDays(r['lastCheck'], days!)),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(l.vaultCancel),
            ),
            FilledButton(
              onPressed: days != null && days! > 0 && days! <= 36500
                  ? () => Navigator.pop(ctx, true)
                  : null,
              child: Text(l.vaultConfirm),
            ),
          ],
        ),
      ),
    );
    if (yes == true && mounted) {
      await run(() => widget.vault.archive.setPeriod(r['id'], days!, enabled));
    }
  }

  Iterable<String> values(db.Row row, String key) => key == 'tags'
      ? (row[key] as List).cast<String>()
      : [if ((row[key] ?? '') != '') row[key] as String];
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(l.stArchive)),
    body: FutureBuilder(
      future: data,
      builder: (context, s) {
        if (s.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() => data = load()),
              child: Text(l.retry),
            ),
          );
        }
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        final result = s.requireData,
            rows = result.rows,
            session = result.session;
        if (session != null) {
          final row = rows
              .where((r) => r['id'] == session['planId'])
              .firstOrNull;
          if (row == null) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => data = load()),
                child: Text(l.retry),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('${session['done'] + 1} / ${session['total']}'),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: session['done'] / session['total'],
              ),
              const SizedBox(height: 20),
              InsetGroup(
                padding: const EdgeInsets.all(20),
                spacing: 16,
                children: [
                  Text(
                    row['title'],
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  if (reveal)
                    SelectableText(row['snapshot'])
                  else
                    OutlinedButton(
                      onPressed: () => setState(() => reveal = true),
                      child: Text(l.stReveal),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: busy ? null : () => outcome(session, row, true),
                child: Text(l.rbMastered),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: busy ? null : () => outcome(session, row, false),
                child: Text(l.stReinforce),
              ),
            ],
          );
        }
        final visible = rows
            .where(
              (r) => filters.entries.every(
                (e) => values(r, e.key).contains(e.value),
              ),
            )
            .toList();
        final folderNames = {
          for (final f in result.folders) f['id']: f['name'],
        };
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 64,
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.inventory_2_outlined,
                      size: 44,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      l.stArchiveEmpty,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              )
            else ...[
              InsetGroup(
                padding: const EdgeInsets.all(16),
                spacing: 12,
                children: [
                  ExpansionTile(
                    title: Text(l.rbFilter),
                    children: [
                      for (final entry in {
                        'subject': l.kbSubject,
                        'chapter': l.kbChapter,
                        'folderId': l.kbFolder,
                        'tags': l.kbTag,
                        'difficulty': l.kbDifficulty,
                      }.entries)
                        DropdownButtonFormField<String>(
                          key: ValueKey('${entry.key}/${filters[entry.key]}'),
                          initialValue: filters[entry.key] ?? '',
                          isExpanded: true,
                          decoration: InputDecoration(labelText: entry.value),
                          items: [
                            DropdownMenuItem(value: '', child: Text(l.stAll)),
                            for (final v
                                in (rows
                                    .expand((r) => values(r, entry.key))
                                    .toSet()
                                    .toList()
                                  ..sort()))
                              DropdownMenuItem(
                                value: v,
                                child: Text(
                                  entry.key == 'folderId'
                                      ? folderNames[v] ?? v
                                      : v,
                                ),
                              ),
                          ],
                          onChanged: (v) => setState(() {
                            if (v == '' || v == null) {
                              filters.remove(entry.key);
                            } else {
                              filters[entry.key] = v;
                            }
                          }),
                        ),
                    ],
                  ),
                  TextField(
                    controller: count,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: l.stCount),
                    onChanged: (_) => setState(() {}),
                  ),
                  SwitchListTile(
                    title: Text(l.stOldest),
                    value: oldest,
                    onChanged: (v) => setState(() => oldest = v),
                  ),
                  FilledButton(
                    onPressed:
                        busy ||
                            visible.isEmpty ||
                            (int.tryParse(count.text) ?? 0) < 1
                        ? null
                        : () => run(() async {
                            await widget.vault.archive.begin(
                              visible.map((r) => r['id'] as String).toList(),
                              int.parse(count.text),
                              oldest: oldest,
                            );
                          }),
                    child: Text('${l.stCheck} (${visible.length})'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              for (final r in visible)
                Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    title: Text(r['title']),
                    subtitle: Text(
                      "${r['snapshot']}\n${r['mastered'] == 1 ? l.rbMastered : l.stReinforce} · ${l.stLast} ${r['lastMastered']}\n${l.stNextCheck} · ${r['next'] ?? '—'}",
                    ),
                    trailing: IconButton(
                      tooltip: l.stPeriod,
                      icon: const Icon(Icons.date_range),
                      onPressed: () => period(r),
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    ),
  );
}
