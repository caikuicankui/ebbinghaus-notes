import 'dart:io';

import 'package:drift/drift.dart'
    show CouldNotRollBackException, GeneratedDatabase;
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:ebbinghaus_notes/features/library/data/library_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' show SqlError, SqliteException;

// 后台连接会包装原始异常。SQLite 若已自行回滚，Drift 再回滚还会多包一层。
bool _isFull(Object error) => switch (error) {
  CouldNotRollBackException() => _isFull(error.cause),
  DriftRemoteException() => _isFull(error.remoteCause),
  SqliteException() => error.resultCode == SqlError.SQLITE_FULL,
  _ => false,
};

void main() {
  late Directory root;
  late LibraryStore store;
  late VaultStore vault;
  late GeneratedDatabase db;
  late int originalCap;
  const draftKey = 'pressure-draft';
  const draft = {'title': '新笔记', 'body': '待保存的合成正文'};

  Future<int> pragma(String sql) async =>
      (await db.customSelect('PRAGMA $sql').getSingle()).data.values.single
          as int;

  Future<void> open() async {
    store = await LibraryStore.open(root);
    vault = await store.vault(await store.activeVault());
    // 页数限制只作用于当前 SQLite 连接，避免在应用接口中暴露原始数据库。
    db = (vault as dynamic).db as GeneratedDatabase;
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('storage-pressure-');
    await open();
    await vault.saveDraft(draftKey, draft);
    originalCap = await pragma('max_page_count');
  });

  tearDown(() async {
    await store.close();
    await root.delete(recursive: true);
  });

  Future<void> limitStorage({String? afterInsert}) async {
    if (afterInsert != null) {
      // 让最后一步需要新页，确定错误发生在事务已有写入之后。仅在临时库使用。
      await db.customStatement('''
        CREATE TEMP TRIGGER simulate_pressure AFTER INSERT ON $afterInsert
        BEGIN
          INSERT INTO drafts VALUES ('pressure-probe', zeroblob(262144));
        END
      ''');
    }
    final used = await pragma('page_count');
    expect(await pragma('max_page_count=$used'), used);
  }

  Future<void> freeStorage({bool triggered = false}) async {
    expect(await pragma('max_page_count=$originalCap'), originalCap);
    if (triggered) await db.customStatement('DROP TRIGGER simulate_pressure');
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);
    final result = await db.customSelect('PRAGMA integrity_check').getSingle();
    expect(result.data.values.single, 'ok');
  }

  Future<String> create(String command, Row fields, {String? key}) =>
      vault.schedules.saveNoteAndStart(
        fields,
        draftKey: key,
        settings: const {
          'mode': 'custom',
          'offsets': [1, 4, 11, 25, 55],
          'autoWhole': true,
        },
        learningDay: '2024-02-28',
        commandId: command,
        at: DateTime(2024, 2, 28, 12),
      );

  final full = throwsA(predicate<Object>(_isFull, 'SQLITE_FULL'));

  test('空间不足时保留原稿、笔记及复习任务，释放空间后可以正常编辑', () async {
    final id = await create('initial', {'title': '原笔记', 'body': '原文'});
    final original = (await vault.note(id))!;
    final tasks = await vault.schedules.tasks();
    final edit = {...original, 'body': 'A' * 262144};
    await limitStorage();
    await expectLater(vault.saveDraft(draftKey, edit), full);
    await expectLater(vault.saveNote(edit, draftKey: draftKey), full);
    expect(await vault.draft(draftKey), draft);
    expect(await vault.note(id), original);
    expect(await vault.schedules.tasks(), tasks);
    await freeStorage();
    await vault.saveNote(edit, draftKey: draftKey);
    expect((await vault.note(id))!['body'], edit['body']);
    expect(await vault.draft(draftKey), isNull);
  });

  test('写入建计划日志时空间不足，笔记和任务一并回滚，重试不重复', () async {
    Future<String> save() => create('retry', draft, key: draftKey);
    await limitStorage(afterInsert: 'review_events');
    await expectLater(save(), full);
    expect(await vault.notes(), isEmpty);
    expect(await vault.schedules.plans(), isEmpty);
    expect(await vault.schedules.tasks(), isEmpty);
    expect(await vault.draft(draftKey), draft);
    await freeStorage(triggered: true);
    final id = await save();
    expect(await save(), id);
    await store.close();
    await open();
    expect((await vault.notes()).single['id'], id);
    expect(await vault.draft(draftKey), isNull);
    final plan = (await vault.schedules.plans()).single;
    expect(await vault.schedules.history(plan['id']), hasLength(1));
    expect(await vault.schedules.tasks(), hasLength(5));
  });

  test('登记附件引用时空间不足，立即清理文件，保留旧附件并可重试', () async {
    final bytes = 'RIFF0000WAVEfmt '.codeUnits;
    Future<Row> attach() =>
        vault.importAttachment(draftKey, 'sample.wav', Stream.value(bytes));
    final old = await attach();
    final file = File(old['path']);
    await limitStorage(afterInsert: 'draft_refs');
    await expectLater(attach(), full);
    expect(await file.readAsBytes(), bytes);
    expect(await file.parent.list().map((e) => e.path).toList(), [file.path]);
    expect(
      (await db.customSelect('SELECT id FROM attachments').getSingle())
          .read<String>('id'),
      old['id'],
    );
    expect(
      (await db.customSelect('SELECT * FROM draft_refs').getSingle()).data,
      {'key': draftKey, 'attachmentId': old['id']},
    );
    expect(
      await root
          .list(recursive: true)
          .where((e) => e.path.endsWith('.part'))
          .isEmpty,
      isTrue,
    );
    expect(await vault.draft(draftKey), draft);
    await freeStorage(triggered: true);
    final next = await attach();
    expect(next['id'], isNot(old['id']));
    expect(await File(next['path']).readAsBytes(), bytes);
  });
}
