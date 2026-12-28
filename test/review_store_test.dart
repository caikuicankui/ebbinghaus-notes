import 'dart:io';

import 'package:ebbinghaus_notes/features/library/data/library_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory root;
  late LibraryStore store;
  late VaultStore vault;
  setUp(() async {
    root = await Directory.systemTemp.createTemp('schedule-test-');
    store = await LibraryStore.open(root);
    vault = await store.vault(await store.activeVault());
  });
  tearDown(() async {
    await store.close();
    await root.delete(recursive: true);
  });

  test('旧库升级保留原文件、正文和草稿，重启后保留计划', () async {
    final id = vault.id;
    final note = await vault.saveNote({
      'title': 'sample',
      'body': 'example body',
    });
    await vault.saveDraft('new', {'title': 'draft'});
    await store.close();
    final file = File(p.join(root.path, id, 'vault-v4.sqlite'));
    final legacy = await file.rename(p.join(root.path, id, 'vault.sqlite'));
    final old = sqlite3.open(legacy.path);
    old.execute("DROP TRIGGER IF EXISTS note_local_day");
    final legacyTables = {
      'vault',
      'folders',
      'notes',
      'drafts',
      'items',
      'links',
      'attachments',
      'refs',
      'draft_refs',
    };
    for (final row in old.select(
      "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'",
    )) {
      final name = row['name'] as String;
      if (!legacyTables.contains(name)) {
        old.execute('DROP TABLE "$name"');
      }
    }

    old.execute('PRAGMA user_version=1');
    old.close();
    final original = await legacy.readAsBytes();
    store = await LibraryStore.open(root);
    vault = await store.vault(id);
    expect((await vault.note(note))!['body'], 'example body');
    expect((await vault.draft('new'))!['title'], 'draft');
    await vault.schedules.start(
      noteId: note,
      settings: {'mode': 'fixed'},
      learningDay: '2024-02-28',
      commandId: 'start',
    );
    await store.close();
    store = await LibraryStore.open(root);
    vault = await store.vault(id);
    expect((await vault.schedules.tasks()).length, 6);
    expect(await legacy.readAsBytes(), original);
  });

  test('重复跳过只生成一个补做，迟到重排、暂停和恢复保持原日期', () async {
    final s = vault.schedules;
    await s.saveNoteAndStart(
      {'title': 'example', 'body': 'abc'},
      settings: {
        'mode': 'custom',
        'offsets': [4, 7],
        'policy': 'recalculate',
      },
      learningDay: '2024-03-01',
      commandId: 'new',
    );
    final tasks = await s.tasks();
    final plan = tasks.first['planId'] as String;
    for (var i = 0; i < 2; i++) {
      await s.act(
        planId: plan,
        action: 'skip',
        commandId: 'skip',
        expectedVersion: 1,
        taskId: tasks.first['id'],
        localDay: '2024-03-05',
      );
    }
    final makeup = (await s.tasks()).singleWhere((t) => t['attempt'] == 1);
    expect(makeup['due'], '2024-03-06');
    for (var i = 0; i < 2; i++) {
      await s.act(
        planId: plan,
        action: 'complete',
        commandId: 'done',
        expectedVersion: 2,
        taskId: makeup['id'],
        localDay: '2024-03-07',
      );
    }
    await s.act(
      planId: plan,
      action: 'pause',
      commandId: 'pause',
      expectedVersion: 3,
      localDay: '2024-03-08',
    );
    await s.act(
      planId: plan,
      action: 'resume',
      commandId: 'resume',
      expectedVersion: 4,
      localDay: '2024-03-11',
    );
    final last = (await s.tasks()).singleWhere((t) => t['status'] == 'pending');
    expect(last['due'], '2024-03-13');
    expect(last['originalDue'], '2024-03-08');
    await s.act(
      planId: plan,
      action: 'complete',
      commandId: 'finish',
      expectedVersion: 5,
      taskId: last['id'],
      localDay: '2024-03-13',
    );
    expect((await s.plans()).single['status'], 'archived');
    expect((await s.history(plan)).length, 6);
  });
  test('智能缺评分整笔回滚，并发重试只计一次', () async {
    final s = vault.schedules;
    await s.saveNoteAndStart(
      {'title': 'smart', 'body': 'sample'},
      settings: {'mode': 'smart'},
      learningDay: '2024-03-01',
      commandId: 'start',
    );
    final task = (await s.tasks()).single;
    Future<void> rate(String? rating) => s.act(
      planId: task['planId'],
      action: 'complete',
      commandId: 'score',
      expectedVersion: 1,
      taskId: task['id'],
      rating: rating,
      at: DateTime.utc(2024, 3, 1, 4),
      localDay: '2024-03-01',
    );
    await expectLater(rate(null), throwsArgumentError);
    expect((await s.tasks()).single['status'], 'pending');
    await Future.wait([rate('good'), rate('good')]);
    expect(
      (await s.tasks()).singleWhere((t) => t['status'] == 'pending')['due'],
      '2024-03-04',
    );
    expect((await s.history(task['planId'])).length, 2);
  });
  test('顺延保留原定日，批量重启遇版本冲突整批回滚', () async {
    final s = vault.schedules;
    for (final key in ['a', 'b']) {
      await s.saveNoteAndStart(
        {'title': key, 'body': 'example'},
        settings: {
          'mode': 'custom',
          'offsets': [1],
          'policy': 'defer',
        },
        learningDay: '2024-02-28',
        commandId: key,
      );
    }
    final old = await s.plans();
    for (var i = 0; i < 2; i++) {
      final tasks = await s.tasksForDay('2024-03-05');
      expect(tasks.map((t) => t['due']), everyElement('2024-03-06'));
      expect(tasks.map((t) => t['originalDue']), everyElement('2024-02-29'));
    }
    final fresh = await s.plans();
    const settings = {'mode': 'fixed'};
    await expectLater(
      s.restartSelected(
        [fresh.first, old.last],
        settings,
        '2024-03-05',
        'bulk',
      ),
      throwsStateError,
    );
    expect((await s.plans()).length, 2);
    for (var i = 0; i < 2; i++) {
      await s.restartSelected(fresh, settings, '2024-03-05', 'bulk');
    }
    expect((await s.plans()).where((p) => p['status'] == 'active').length, 2);
    expect((await s.tasks()).where((t) => t['status'] == 'pending').length, 12);
    expect((await s.history(fresh.first['id'])).map((e) => e['action']), [
      'start',
      'defer',
      'close',
    ]);
  });
}
