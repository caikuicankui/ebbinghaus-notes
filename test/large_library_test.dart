import 'dart:io';

import 'package:ebbinghaus_notes/features/library/data/library_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../tool/stage9_sample.dart';

void main() {
  test('一万篇笔记与五千个复习节点：分页、尾部搜索及完整正文一致', () async {
    final root = await Directory.systemTemp.createTemp('notes-stage9-');
    addTearDown(() => root.delete(recursive: true));
    await createStage9Sample(root);
    await expectLater(createStage9Sample(root), throwsStateError);
    final store = await LibraryStore.open(root);
    addTearDown(store.close);
    final vault = await store.vault(await store.activeVault());
    final seen = <String>{};
    for (var offset = 0; offset < 10000; offset += 50) {
      final page = await vault.notes(
        previewOnly: true,
        limit: 51,
        offset: offset,
      );
      expect(page, hasLength(offset == 9950 ? 50 : 51));
      for (final row in page.take(50)) {
        expect(seen.add(row['id']), isTrue);
        expect(row.containsKey('body'), isFalse);
        expect((row['excerpt'] as String).length, 512);
      }
    }
    expect(seen, hasLength(10000));
    expect(seen.first, 'n10000');
    expect(seen.last, 'n00001');
    final found = (await vault.notes(
      query: '末尾检索00001',
      previewOnly: true,
    )).single;
    expect(found['id'], 'n00001');
    expect((await vault.note(found['id']))!['body'], endsWith('末尾检索00001'));
    expect(
      (await vault.notes(query: '末尾检索00001')).single['body'],
      endsWith('末尾检索00001'),
    );
    final s = vault.schedules;
    final full = (await s.tasks(planId: 'pin00001')).first;
    final lean = (await s.tasksForDay(
      '2026-12-01',
      includeSnapshot: false,
    )).firstWhere((r) => r['id'] == full['id']);
    expect(full.remove('snapshot'), endsWith('末尾检索00001'));
    expect(lean, full);
    final plan = (await s.plans(noteId: 'n00001')).single;
    expect(plan.remove('snapshot'), endsWith('末尾检索00001'));
    expect(
      (await s.plans(noteId: 'n00001', includeSnapshot: false)).single,
      plan,
    );
    expect(
      (await s.widgetCounts()).map((r) => r['pending']),
      everyElement(1000),
    );
    expect(
      (await s.tasks(planId: 'pin00001', includeSnapshot: false)).first,
      lean,
    );
    final result = await measureStage9(vault);
    final session = (await vault.sessions.open([
      'tpin009990',
      'tpin000010',
      'tpin009990',
      'missing',
    ]))!;
    expect(session['total'], 2);
    expect(session['card']['taskId'], 'tpin009990');
    expect(
      session['card']['questions'].single['prompt'],
      endsWith('末尾检索00999'),
    );
    final resumed = (await vault.sessions.open([]))!;
    expect(resumed['id'], session['id']);
    expect(resumed['card']['taskId'], 'tpin009990');
    // ignore: avoid_print
    print('QA9 median microseconds: $result');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
