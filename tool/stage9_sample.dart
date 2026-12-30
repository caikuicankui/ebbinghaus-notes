import 'dart:io';

import 'package:drift/drift.dart' show GeneratedDatabase;
import 'package:ebbinghaus_notes/features/library/data/library_store.dart';

// 仅供自动化测试与隔离的 QA9 工程使用。不得向现有知识库中追加测试笔记。
Future<void> createStage9Sample(Directory root) async {
  if (await root.exists() && !await root.list().isEmpty) {
    throw StateError('Expected a fresh test directory');
  }
  final store = await LibraryStore.open(root);
  try {
    final vault = await store.vault(await store.activeVault());
    final db = (vault as dynamic).db as GeneratedDatabase;
    await db.transaction(() async {
      await db.customStatement('''
        WITH RECURSIVE seq(i) AS (
          SELECT 1 UNION ALL SELECT i+1 FROM seq WHERE i<10000
        )
        INSERT INTO notes
        SELECT printf('n%05d',i),printf('QA9 %05d',i),
          '合成正文 ' || printf('%02048d',i) || ' 末尾检索' || printf('%05d',i),
          NULL,'数学','示例','["sample"]','','','2026-10-01',i%10=0,1,
          '2026-10-01T00:00:00Z',strftime('%Y-%m-%dT%H:%M:%SZ','2026-10-01','+'||i||' seconds'),NULL
        FROM seq
      ''');
      await db.customStatement("""
        INSERT INTO items SELECT 'i'||id,id,0,length(body),body
        FROM notes WHERE id<='n01000'
      """);
      await db.customStatement(
        'INSERT INTO whole_items SELECT noteId,id FROM items',
      );
      await db.customStatement('''
        INSERT INTO review_plans(id,itemId,learningDay,mode,settings,status)
        SELECT 'p'||id,id,'2026-10-01','custom',
          '{"offsets":[1,4,11,25,55],"autoWhole":true,"policy":"keep","practice":"reading"}','active'
        FROM items
      ''');
      await db.customStatement('''
        WITH due_dates(node,day) AS (VALUES (0,'2026-10-02'),(1,'2026-10-05'),
          (2,'2026-10-12'),(3,'2026-10-26'),(4,'2026-11-25'))
        INSERT INTO review_tasks
        SELECT 't'||id||node,id,node,0,day,day,'pending',NULL FROM review_plans CROSS JOIN due_dates
      ''');
    });
    if ((await db.customSelect('PRAGMA foreign_key_check').get()).isNotEmpty) {
      throw StateError('Invalid fixture');
    }
  } finally {
    await store.close();
  }
}

// 同一知识库分别走完整查询和界面查询。先预热，交替采样，避免将冷启动归给一方。
Future<Map<String, int>> measureStage9(VaultStore vault) async {
  final times = <String, List<int>>{};
  Future<void> measure(
    String name,
    int expected,
    Future<List<Row>> Function() read,
  ) async {
    final clock = Stopwatch()..start();
    final rows = await read();
    clock.stop();
    if (rows.length != expected) {
      throw StateError('Unexpected row count for $name');
    }
    times.putIfAbsent(name, () => []).add(clock.elapsedMicroseconds);
  }

  for (var i = 0; i < 6; i++) {
    for (final lean in [i.isEven, i.isOdd]) {
      final mode = lean ? 'preview' : 'full';
      await measure(
        'page1_$mode',
        51,
        () => vault.notes(limit: 51, previewOnly: lean),
      );
      await measure(
        'page20_$mode',
        lean ? 51 : 1001,
        () => vault.notes(
          offset: lean ? 950 : 0,
          limit: lean ? 51 : 1001,
          previewOnly: lean,
        ),
      );
      await measure(
        'tasks_$mode',
        5000,
        () => vault.schedules.tasksForDay('2026-12-01', includeSnapshot: !lean),
      );
      await measure(
        'plans_$mode',
        1000,
        () => vault.schedules.plans(includeSnapshot: !lean),
      );
    }
    await measure(
      'search',
      1,
      () => vault.notes(query: '末尾检索00001', previewOnly: true, limit: 51),
    );
  }
  return times.map(
    (name, values) => MapEntry(name, (values.sublist(1)..sort())[2]),
  );
}
