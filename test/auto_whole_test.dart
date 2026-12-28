import 'dart:io';

import 'package:ebbinghaus_notes/features/library/data/library_impl.dart';
import 'package:ebbinghaus_notes/features/library/data/library_store.dart';
import 'package:ebbinghaus_notes/features/review/data/question_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory root;
  late LibraryStore store;
  late VaultStore vault;
  const day = '2024-02-28';
  final clock = DateTime(2024, 2, 28, 12);
  const settings = {
    'mode': 'custom',
    'offsets': [1, 4, 11, 25, 55],
    'autoWhole': true,
    'longEnabled': false,
  };
  setUp(() async {
    root = await Directory.systemTemp.createTemp('auto-whole-');
    store = await LibraryStore.open(root);
    vault = await store.vault(await store.activeVault());
  });
  tearDown(() async {
    await store.close();
    await root.delete(recursive: true);
  });

  Future<String> create() => vault.schedules.saveNoteAndStart(
    {'title': '常量'},
    settings: settings,
    learningDay: day,
    commandId: 'create',
    at: clock,
  );
  Future<void> write(String id, String body) async {
    await vault.saveNote({...?await vault.note(id), 'body': body});
  }

  test('标题先保存、正文连写及重试只建一轮，阅读卡跟随正文，五次复习后归档', () async {
    final ids = await Future.wait([create(), create()]);
    final id = ids.first;
    expect(ids.last, id);
    expect((await vault.notes()).single['id'], id);
    final schedules = vault.schedules;
    final plan = (await schedules.plans()).single;
    expect(plan['snapshot'], '常量');
    expect((await vault.items(id)).single['stale'], false);
    await write(id, '第一段');
    await write(id, '第一段\n第二段');
    expect(await create(), id);
    final tasks = await schedules.tasks();
    expect(tasks.map((t) => t['due']), [
      '2024-02-29',
      '2024-03-03',
      '2024-03-10',
      '2024-03-24',
      '2024-04-23',
    ]);
    expect(tasks.map((t) => t['snapshot']), everyElement('第一段\n第二段'));
    final session = (await vault.sessions.open([tasks.first['id']]))!;
    expect(session['card']['questions'].single['prompt'], '第一段\n第二段');
    const body = '最终正文 📝';
    await write(id, body);
    final current = (await vault.sessions.load(session['id']))['card'];
    expect(current['questions'].single['prompt'], body);
    expect((await vault.focus.items()).single['snapshot'], body);
    final item = (await vault.items(id)).single;
    expect(item['snapshot'], body);
    expect(item['end'], body.length);
    expect(item['stale'], false);
    await vault.sessions.complete(
      session['id'],
      current['taskId'],
      current['version'],
      at: DateTime(2024, 2, 29, 12),
    );
    for (final task in tasks.skip(1)) {
      final p = (await schedules.plans()).single;
      expect(p['status'], 'active');
      expect(p['snapshot'], body);
      for (var retry = 0; retry < 2; retry++) {
        await schedules.act(
          planId: p['id'],
          action: 'complete',
          commandId: 'complete/${task['id']}',
          expectedVersion: p['version'],
          taskId: task['id'],
          at: DateTime.parse("${task['due']}T12:00:00"),
        );
      }
    }
    expect((await schedules.history(plan['id'])).length, 6);
    expect((await schedules.plans()).single['status'], 'archived');
    await write(id, '归档后修改');
    final archive = (await vault.archive.candidates()).single;
    expect(archive['snapshot'], '归档后修改');
    expect(archive['next'], isNull);
    expect(archive['lastMastered'], '2024-04-23');
    await write(id, ' \n\t');
    expect((await vault.archive.candidates()).single['snapshot'], '常量');
  });

  test('自动整篇与手动切片互不覆盖，备份恢复后仍读取各自内容', () async {
    final id = await create();
    await write(id, '切片与正文');
    final slice = await vault.split(id, 0, 2);
    final manual = await vault.schedules.start(
      noteId: id,
      itemId: slice,
      settings: {'mode': 'fixed'},
      learningDay: day,
      commandId: 'slice',
      at: clock,
    );
    // 正文缩短到恰好等于切片，原快照唯一键不能阻止保存。
    await write(id, '切片');
    expect(await vault.items(id), hasLength(2));
    await write(id, '新内容');
    final service = BackupService(store);
    final clones = await service.restore(
      await service.preview(await service.export()),
    );
    final clone = await store.vault(clones[vault.id]!);
    for (final v in [vault, clone]) {
      final items = await v.items(id);
      final old = items.singleWhere((r) => r['id'] == slice);
      expect(old['snapshot'], '切片');
      expect(old['stale'], true);
      expect(items.singleWhere((r) => r['id'] != slice)['snapshot'], '新内容');
      final plans = await v.schedules.plans();
      expect(plans.singleWhere((p) => p['id'] == manual)['snapshot'], '切片');
      expect(plans.singleWhere((p) => p['id'] != manual)['snapshot'], '新内容');
    }
  });

  test('旧手动整篇保持原快照，自动整篇不替换用户自编阅读题', () async {
    final old = await vault.schedules.saveNoteAndStart(
      {'title': '旧笔记', 'body': '原文'},
      settings: {'mode': 'fixed'},
      learningDay: day,
      commandId: 'manual',
      at: clock,
    );
    await write(old, '重写');
    expect((await vault.items(old)).single['stale'], true);
    expect((await vault.schedules.plans()).single['snapshot'], '原文');
    final id = await create();
    final plan = (await vault.schedules.plans(noteId: id)).single;
    final item = plan['itemId'];
    await vault.questions.save(
      item,
      ReviewQuestion.reading('question', '自编阅读题'),
    );
    await vault.schedules.setPractice(item, 'questions');
    final task = (await vault.schedules.tasks(planId: plan['id'])).first;
    final session = (await vault.sessions.open([task['id']]))!;
    await write(id, '新正文');
    final card = (await vault.sessions.load(session['id']))['card'];
    expect(card['questions'].single['prompt'], '自编阅读题');
  });
}
