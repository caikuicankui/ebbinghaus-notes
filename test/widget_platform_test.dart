import 'dart:async';
import 'dart:io';

import 'package:ebbinghaus_notes/features/library/data/library_store.dart';
import 'package:ebbinghaus_notes/features/library/library_context.dart';
import 'package:ebbinghaus_notes/features/widgets/widget_page.dart';
import 'package:ebbinghaus_notes/features/widgets/widget_platform.dart';
import 'package:ebbinghaus_notes/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Row;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ebbinghaus/widgets');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];
  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'pin' => true,
        'listen' => 'review',
        _ => null,
      };
    });
  });
  tearDown(() {
    WidgetPlatform.detach();
    messenger.setMockMethodCallHandler(channel, null);
  });

  testWidgets('小组件页分别请求复习和进度入口，不支持固定时仍提供手动说明', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('zh'),
        localizationsDelegates: [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: WidgetPage(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('待复习数量'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('今日进度'));
    await tester.pumpAndSettle();
    expect(calls.map((c) => c.method), ['pin', 'pin']);
    expect(calls.map((c) => c.arguments), ['review', 'home']);
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'unsupported');
    });
    await tester.tap(find.text('今日进度'));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsOneWidget);
  });

  test('冷启动和运行中仅分发受支持的入口', () async {
    final opened = <String>[];
    await WidgetPlatform.listen((target) async => opened.add(target));
    for (final target in ['home', 'unknown', 'review']) {
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall('tap', target)),
        (_) {},
      );
    }
    expect(opened, ['review', 'home', 'review']);
    expect(await WidgetPlatform.pin('unknown'), false);
    expect(calls.map((call) => call.method), ['listen']);
  });

  test('最新知识库读取失败时清除旧计数，避免展示上一库的进度', () async {
    await expectLater(
      syncWidgets(() async => throw StateError('unavailable')),
      throwsStateError,
    );
    expect(calls.single.method, 'sync');
    expect(calls.single.arguments, isNull);
  });

  test('跨闰日任务、补做、暂停、归档、回收站和切库只同步当前库的日期计数', () async {
    final dir = await Directory.systemTemp.createTemp('widget-test-');
    final store = await LibraryStore.open(dir);
    addTearDown(() async {
      await store.close();
      await dir.delete(recursive: true);
    });
    final a = await store.activeVault();
    final b = await store.createVault('第二个知识库');
    final vault = await store.vault(a);
    final schedules = vault.schedules;
    final clock = DateTime(2024, 2, 29, 11);
    Catalog catalog(String active) => (
      store: store,
      active: active,
      choices: [(id: a, name: '甲'), (id: b, name: '乙')],
    );
    Future<String> note(String key, List<int> offsets) =>
        schedules.saveNoteAndStart(
          {'title': key, 'body': '不应进入桌面缓存'},
          settings: {'mode': 'custom', 'offsets': offsets},
          learningDay: '2024-02-27',
          commandId: key,
          at: clock,
        );
    Future<void> act(String key, String action) async {
      final t = (await schedules.tasks()).singleWhere((t) => t['title'] == key);
      await schedules.act(
        planId: t['planId'],
        taskId: t['id'],
        expectedVersion: t['version'],
        action: action,
        commandId: '$key/$action',
        at: clock,
      );
    }

    await note('跨日', [1, 2, 3]);
    await note('已完成', [2]);
    await act('已完成', 'complete');
    await note('跳过', [2]);
    await act('跳过', 'skip');
    await note('暂停', [2]);
    await act('暂停', 'pause');
    await vault.trashNote(await note('回收', [2]));
    await syncWidgets(() async => catalog(a));
    expect(calls.single.arguments, [
      {'day': '2024-02-28', 'pending': 1, 'done': 0},
      {'day': '2024-02-29', 'pending': 1, 'done': 1},
      {'day': '2024-03-01', 'pending': 2, 'done': 0},
    ]);
    final delayed = Completer<Catalog>();
    final old = syncWidgets(() => delayed.future);
    await syncWidgets(() async => catalog(b));
    delayed.complete(catalog(a));
    await old;
    expect(calls, hasLength(2));
    expect(calls.last.arguments, isEmpty);
  });
}
