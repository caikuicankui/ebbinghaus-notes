import 'dart:io';

import 'package:ebbinghaus_notes/features/library/data/library_store.dart';
import 'package:ebbinghaus_notes/features/library/library_context.dart';
import 'package:ebbinghaus_notes/features/reminders/reminder_settings.dart';
import 'package:ebbinghaus_notes/features/reminders/reminder_sync.dart';
import 'package:ebbinghaus_notes/features/settings/settings.dart';
import 'package:ebbinghaus_notes/l10n/app_localizations.dart';
import 'package:ebbinghaus_notes/l10n/app_localizations_zh.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ebbinghaus/reminders');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final l = AppLocalizationsZh();
  late SharedPreferences prefs;
  late int requests;
  late Map arguments;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    requests = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'requestPermission') {
        requests++;
        return false;
      }
      if (call.method == 'replace') arguments = call.arguments as Map;
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('首篇计划并发重试只申请一次，拒绝后不反复弹窗，保留用户选择', () async {
    await prefs.setInt('reminder.minute', 600);
    await prefs.setBool('reminder.vibrate', false);
    final results = await Future.wait([
      enablePlanRemindersOnce(prefs),
      enablePlanRemindersOnce(prefs),
    ]);
    expect(results.where((v) => v), hasLength(1));
    expect(await enablePlanRemindersOnce(prefs), isFalse);
    expect(requests, 1);
    expect(prefs.getBool('reminder.enabled'), isTrue);
    expect(prefs.getBool('reminder.due'), isTrue);
    expect(prefs.getInt('reminder.minute'), 600);
    expect(prefs.getBool('reminder.vibrate'), isFalse);
  });

  test('既有总开关状态和旧版提醒设置保持不变', () async {
    for (final enabled in [false, true]) {
      await prefs.setBool('reminder.enabled', enabled);
      await prefs.setBool('reminder.task', true);
      expect(await enablePlanRemindersOnce(prefs), isFalse);
      expect(prefs.getBool('reminder.enabled'), enabled);
      expect(prefs.getBool('reminder.task'), isTrue);
      expect(prefs.containsKey('reminder.daily'), isFalse);
      expect(prefs.containsKey('reminder.due'), isFalse);
    }
    expect(requests, 0);
  });

  testWidgets('从设置首次开启也只在复习日提醒，关闭后新增计划不会自动重开', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const MaterialApp(
          locale: Locale('zh'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: ReminderSettings(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(l.sixDue), findsOneWidget);
    expect(requests, 0);
    await tester.tap(find.text(l.sixEnable));
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(prefs.getBool('reminder.due'), isTrue);
    for (final key in ['daily', 'overdue', 'archive']) {
      expect(prefs.getBool('reminder.$key'), isFalse);
    }
    await tester.tap(find.text(l.sixEnable));
    await tester.pumpAndSettle();
    expect(await enablePlanRemindersOnce(prefs), isFalse);
    expect(requests, 1);
    expect(prefs.getBool('reminder.enabled'), isFalse);
  });

  group('本地排程', () {
    late Directory root;
    late LibraryStore store;
    late VaultStore vault;
    final now = DateTime(2028, 2, 28, 22);
    Future<Catalog> catalog() async => (
      store: store,
      active: vault.id,
      choices: [
        for (final v in await store.vaults())
          (id: v['id'] as String, name: v['name'] as String),
      ],
    );
    Future<List<Map>> sync([DateTime? clock]) async {
      await syncReminders(prefs, catalog, l, clock: clock ?? now);
      return (arguments['alarms'] as List).cast<Map>();
    }

    Future<String> create(VaultStore v, String id) =>
        v.schedules.saveNoteAndStart(
          {'title': 'Synthetic title', 'body': 'Synthetic content'},
          settings: {
            'mode': 'custom',
            'offsets': [1, 4, 11, 25, 55],
          },
          learningDay: '2028-02-28',
          commandId: id,
          at: now,
        );
    setUp(() async {
      root = await Directory.systemTemp.createTemp('auto-reminders-');
      store = await LibraryStore.open(root);
      vault = await store.vault(await store.activeVault());
    });
    tearDown(() async {
      await store.close();
      await root.delete(recursive: true);
    });

    test('无任务不打扰，同库同日合并，跨库隔离，不含笔记内容，移至回收站后取消', () async {
      await enablePlanRemindersOnce(prefs);
      expect(await sync(), isEmpty);
      final first = await create(vault, 'first');
      final second = await create(vault, 'second');
      final alarms = await sync();
      expect(alarms.map((a) => a['wall']), [
        [2028, 2, 29, 9, 0, 0],
        [2028, 3, 3, 9, 0, 0],
        [2028, 3, 10, 9, 0, 0],
        [2028, 3, 24, 9, 0, 0],
        [2028, 4, 23, 9, 0, 0],
      ]);
      for (final alarm in alarms) {
        expect(alarm['kind'], 'due');
        expect(alarm['vaultId'], vault.id);
        expect(alarm['daily'], isFalse);
        expect(alarm['taskId'], isNull);
        expect(alarm.toString(), isNot(contains('Synthetic')));
      }
      expect(await sync(), alarms);
      final other = await store.vault(await store.createVault('Other'));
      await create(other, 'other');
      expect((await sync()).map((a) => a['id']).toSet(), hasLength(10));
      await vault.trashNote(first);
      await vault.trashNote(second);
      expect((await sync()).map((a) => a['vaultId']), everyElement(other.id));
      expect(await sync(DateTime(2028, 3, 3, 12)), hasLength(3));
    });

    test('暂停清除排程，恢复后按新日期提醒，完成所有节点自动归档后没有提醒', () async {
      await enablePlanRemindersOnce(prefs);
      await create(vault, 'first');
      final s = vault.schedules;
      final plan = (await s.plans()).single['id'] as String;
      var version = 1;
      Future<void> act(String action, String date, [String? task]) => s.act(
        planId: plan,
        taskId: task,
        action: action,
        commandId: '$action/$date',
        expectedVersion: version++,
        localDay: date,
        at: DateTime.parse('${date}T08:00:00'),
      );
      await act('pause', '2028-02-28');
      expect(await sync(), isEmpty);
      await act('resume', '2028-02-29');
      expect((await sync()).first['wall'], [2028, 3, 1, 9, 0, 0]);
      final tasks = await s.tasks();
      var remaining = tasks.length;
      for (final task in tasks) {
        await act('complete', task['due'], task['id']);
        expect(await sync(), hasLength(--remaining));
      }
      expect((await s.plans()).single['status'], 'archived');
    });

    test('逐项与每日提醒不重复叠加汇总，关闭后清除已有系统排程', () async {
      await enablePlanRemindersOnce(prefs);
      await create(vault, 'first');
      await prefs.setInt('reminder.minute', 615);
      await prefs.setBool('reminder.quiet', true);
      await prefs.setBool('reminder.sound', false);
      expect((await sync()).first['wall'], [2028, 2, 29, 10, 15, 0]);
      expect(arguments['quietStart'], 1320);
      expect(arguments['quietEnd'], 420);
      expect(arguments['sound'], isFalse);
      await prefs.setBool('reminder.task', true);
      expect((await sync()).map((a) => a['kind']), List.filled(5, 'task'));
      await prefs.setBool('reminder.task', false);
      await prefs.setBool('reminder.daily', true);
      expect((await sync()).single['kind'], 'daily');
      await prefs.setBool('reminder.daily', false);
      await prefs.setBool('reminder.due', false);
      expect(await sync(), isEmpty);
      await prefs.setBool('reminder.due', true);
      await prefs.setBool('reminder.enabled', false);
      expect(await sync(), isEmpty);
    });
  });
}
