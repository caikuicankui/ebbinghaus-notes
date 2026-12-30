import 'dart:ui' as ui;

import 'package:ebbinghaus_notes/features/review/data/schedule_store.dart';
import 'package:ebbinghaus_notes/features/review/data/session_store.dart';
import 'package:ebbinghaus_notes/features/library/data/library_store.dart'
    as db;
import 'package:ebbinghaus_notes/features/library/library_context.dart';
import 'package:ebbinghaus_notes/features/navigation/notes_shell.dart';
import 'package:ebbinghaus_notes/features/review/presentation/review_board.dart';
import 'package:ebbinghaus_notes/features/review/presentation/review_calendar.dart';
import 'package:ebbinghaus_notes/app.dart';
import 'package:ebbinghaus_notes/features/settings/settings.dart';
import 'package:ebbinghaus_notes/l10n/app_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _EmptyLibrary extends Fake implements db.LibraryStore {
  _EmptyLibrary([this.fixture]);
  final _EmptyVault? fixture;
  @override
  Future<db.VaultStore> vault(String id) async => fixture ?? _EmptyVault();
}

class _EmptySchedules extends Fake implements ScheduleStore {
  _EmptySchedules(this.vault);
  final _EmptyVault vault;
  final created = <ScheduleRow>[];
  @override
  Future<String> saveNoteAndStart(
    ScheduleRow fields, {
    String? draftKey,
    required ScheduleRow settings,
    required String learningDay,
    required String commandId,
    DateTime? at,
  }) async {
    created.add(settings);
    return vault.saveNote(fields, draftKey: draftKey);
  }

  @override
  Future<List<ScheduleRow>> widgetCounts() async => [];
  @override
  Future<List<ScheduleRow>> tasks({
    String? planId,
    bool includeSnapshot = true,
  }) async => [];
  @override
  Future<List<ScheduleRow>> plans({
    String? noteId,
    String? itemId,
    bool includeSnapshot = true,
  }) async => [];
  @override
  Future<List<ScheduleRow>> tasksForDay(
    String day, {
    bool includeSnapshot = true,
  }) => tasks();
  @override
  Future<int> newNotes(String day) async => 0;
}

class _EmptyVault extends Fake implements db.VaultStore {
  _EmptyVault({this.record, this.autosaved});
  db.Row? record;
  final db.Row? autosaved;
  @override
  Future<String> saveNote(db.Row fields, {String? draftKey}) async {
    record = {
      ...fields,
      'id': 'n',
      'version': (record?['version'] as int? ?? 0) + 1,
    };
    return 'n';
  }

  @override
  SessionStore get sessions => _NoSession();
  @override
  late final _EmptySchedules schedules = _EmptySchedules(this);
  @override
  Future<db.Row?> note(String id) async => record;
  @override
  Future<List<db.Row>> links(String id) async => [];
  @override
  Future<List<db.Row>> backlinks(String id) async => [];
  @override
  Future<List<db.Row>> items(String id) async => [];
  @override
  Future<List<db.Row>> folders() async => [];
  @override
  Future<db.Row?> draft(String key) async =>
      key == record?['id'] ? autosaved : null;
  @override
  Future<List<db.Row>> notes({
    String query = '',
    bool trash = false,
    bool favorites = false,
    String? folderId,
    String? tag,
    String? subject,
    String? difficulty,
    String sort = 'updated',
    int limit = 100,
    int offset = 0,
    bool previewOnly = false,
  }) async => [?record];
}

Future<void> _launch(
  WidgetTester tester, [
  _EmptyVault? fixture,
  DateTime? now,
]) async {
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        if (now != null) boardClockProvider.overrideWithValue(() => now),
        catalogProvider.overrideWith(
          (ref) async => (
            store: _EmptyLibrary(fixture),
            choices: [(id: 'test', name: 'Test')],
            active: 'test',
          ),
        ),
      ],
      child: const RepaintBoundary(key: Key('screen'), child: NotesApp()),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> launchEmptyNotes(WidgetTester tester) =>
    _launch(tester, null, DateTime(2026, 12, 29, 9));

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final language in ['zh', 'en']) {
    testWidgets('个人中心移除应用锁并保留数据管理与隐私说明 ($language)', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(420, 1320);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'onboarded': true,
        'languageCode': language,
      });
      final strings = lookupAppLocalizations(Locale(language));
      final retiredLabel = language == 'zh' ? '应用锁' : 'App lock';
      await _launch(tester);
      await tapText(tester, strings.navMe);
      for (final label in [
        strings.exExchange,
        strings.exBackup,
        strings.stageAi,
        strings.upTitle,
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text(retiredLabel), findsNothing);
      await tapText(tester, strings.privacyTitle);
      expect(find.textContaining(retiredLabel), findsNothing);
      expect(find.text(strings.privacySharing), findsOneWidget);
    });
  }

  testWidgets('点击桌面组件能从二级设置页回到首页，空队列也能返回', (tester) async {
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'languageCode': 'zh',
    });
    await _launch(tester);
    for (final target in ['home', 'review']) {
      await tapText(tester, '我的');
      await tester.ensureVisible(find.text('桌面小组件'));
      await tester.pumpAndSettle();
      await tapText(tester, '桌面小组件');
      expect(find.textContaining('长按桌面'), findsOneWidget);
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'ebbinghaus/widgets',
        const StandardMethodCodec().encodeMethodCall(MethodCall('tap', target)),
        null,
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('长按桌面'), findsNothing);
      expect(find.text('桌面小组件'), findsNothing);
      expect(find.text('首页'), findsWidgets);
    }
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('切换知识库后主动刷新桌面组件，重复读取同一库不会重新同步', (tester) async {
    const widgets = MethodChannel('ebbinghaus/widgets');
    const reminders = MethodChannel('ebbinghaus/reminders');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(reminders, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(reminders, null));
    var updates = 0;
    messenger.setMockMethodCallHandler(widgets, (call) async {
      if (call.method == 'sync') updates++;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(widgets, null));
    SharedPreferences.setMockInitialValues({'onboarded': true});
    final prefs = await SharedPreferences.getInstance();
    final store = _EmptyLibrary();
    var active = 'a';
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          catalogProvider.overrideWith(
            (_) async => (
              store: store,
              choices: [(id: 'a', name: 'A'), (id: 'b', name: 'B')],
              active: active,
            ),
          ),
        ],
        child: const NotesApp(),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(NotesApp)),
      listen: false,
    );
    final initial = updates;
    expect(container.read(catalogProvider).requireValue.active, 'a');
    active = 'b';
    container.invalidate(catalogProvider);
    await tester.pump();
    expect(container.read(catalogProvider).requireValue.active, 'b');
    await tester.pumpAndSettle();
    expect(updates, initial + 1);
    container.invalidate(catalogProvider);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(updates, initial + 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('切换主题不会重新调度提醒，改语言仍刷新提醒', (tester) async {
    const channel = MethodChannel('ebbinghaus/reminders');
    final messenger = tester.binding.defaultBinaryMessenger;
    const widgets = MethodChannel('ebbinghaus/widgets');
    messenger.setMockMethodCallHandler(widgets, (_) async => null);
    addTearDown(() => messenger.setMockMethodCallHandler(widgets, null));
    var updates = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'replace') updates++;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    SharedPreferences.setMockInitialValues({'onboarded': true});
    await _launch(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(NotesApp)),
      listen: false,
    );
    final settings = container.read(settingsProvider.notifier);
    container.read(libraryRevisionProvider.notifier).changed();
    await tester.pumpAndSettle();
    final initial = updates;
    expect(initial, greaterThan(0));
    await settings.setTheme(ThemeMode.dark);
    await tester.pumpAndSettle();
    expect(updates, initial);
    await settings.setLanguage('zh');
    await tester.pumpAndSettle();
    expect(updates, initial + 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('明暗切换有中间色，隐藏的月历不随每帧重建', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'languageCode': 'zh',
    });
    await _launch(tester);
    await tapText(tester, '日历');
    await tapText(tester, '我的');
    Future<int> background() async {
      final screen = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const Key('screen')),
      );
      final color = await tester.runAsync(() async {
        final image = await screen.toImage(pixelRatio: 0.25);
        try {
          final bytes = await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          );
          return bytes!.getUint8(0);
        } finally {
          image.dispose();
        }
      });
      return color!;
    }

    final light = await background();
    final settings = ProviderScope.containerOf(
      tester.element(find.byType(NotesApp)),
      listen: false,
    ).read(settingsProvider.notifier);
    final calendar = find.byWidgetPredicate(
      (w) => w is ReviewCalendar && w.monthly,
      skipOffstage: false,
    );
    final before = tester.widget<ReviewCalendar>(calendar);
    await settings.setTheme(ThemeMode.dark);
    final grids = <ReviewCalendar>{before};
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      grids.add(tester.widget<ReviewCalendar>(calendar));
    }
    final middle = await background();
    await tester.pumpAndSettle();
    final dark = await background();
    expect(middle, inExclusiveRange(dark, light));
    expect(grids, hasLength(1));
    expect(find.text('个人中心'), findsOneWidget);
    await tapText(tester, '日历');
    expect(Theme.of(tester.element(calendar)).brightness, Brightness.dark);
  });

  testWidgets('选主题时先收起弹层，再淡出旧页面，避免残留菜单', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'languageCode': 'zh',
    });
    await _launch(tester);
    await tapText(tester, '我的');
    await tapText(tester, '主题');
    await tester.tap(find.text('深色'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    // 选择器还在向下收起，此时不应把它一起带到新主题。
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(
      Theme.of(tester.element(find.text('个人中心'))).brightness,
      Brightness.light,
    );
    final fading = find.byWidgetPredicate(
      (w) => w is RawImage && w.opacity != null,
    );
    for (var i = 0; i < 16 && fading.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(fading, findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    expect(
      Theme.of(tester.element(find.text('个人中心'))).brightness,
      Brightness.dark,
    );
  });

  testWidgets('跟随系统连续切换时以最新配色为准，切后台或减少动效时不保留旧画面', (tester) async {
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearPlatformBrightnessTestValue);
    addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    SharedPreferences.setMockInitialValues({
      'onboarded': true,
      'languageCode': 'zh',
    });
    await _launch(tester);
    final layer = find.byWidgetPredicate(
      (w) => w is RawImage && w.opacity != null,
    );
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));
    expect(layer, findsOneWidget);
    dispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(layer, findsNothing);
    expect(
      Theme.of(tester.element(find.text('首页').first)).brightness,
      Brightness.light,
    );
    dispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();
    expect(layer, findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(layer, findsNothing);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    dispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    dispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pump();
    expect(layer, findsNothing);
    expect(
      Theme.of(tester.element(find.text('首页').first)).brightness,
      Brightness.light,
    );
  });

  testWidgets('编辑器退出的第一帧就显示知识库，转场结束后位置归零', (tester) async {
    const library = Key('library');
    Future<void> show(NotesSection section) => tester.pumpWidget(
      MaterialApp(
        home: SectionStack(
          index: section.index,
          children: [
            for (final tab in NotesSection.values)
              ColoredBox(
                key: tab == NotesSection.library ? library : ValueKey(tab),
                color: Colors.white,
              ),
          ],
        ),
      ),
    );
    await show(NotesSection.add);
    await tester.pumpAndSettle();
    await show(NotesSection.library);
    final page = find.byKey(library);
    final layers = find.ancestor(of: page, matching: find.byType(Opacity));
    expect(
      tester.widgetList<Opacity>(layers).every((layer) => layer.opacity == 1),
      isTrue,
    );
    final start = tester.getTopLeft(page).dy.abs();
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.getTopLeft(page).dy.abs(), inExclusiveRange(0, start));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(page).dy, 0);
  });

  testWidgets('设置强调色、字号和减少动效后，返回及切换时保留搜索内容', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('zh')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await _launch(tester);
    await tapText(tester, '跳过引导');
    await tapText(tester, '知识库');
    await tester.enterText(find.byType(TextField), '代数');
    await tapText(tester, '我的');
    await tapText(tester, '显示与动效');
    await tester.tap(find.byTooltip('青绿'));
    await tester.pumpAndSettle();
    await tapText(tester, '更大');
    await tapText(tester, '减少动态效果');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('display.accent'), 'teal');
    expect(prefs.getInt('display.size'), 2);
    expect(prefs.getBool('display.reduced'), isTrue);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tapText(tester, '知识库');
    final field = find.byType(TextField);
    expect(tester.widget<TextField>(field).controller!.text, '代数');
    final context = tester.element(field);
    expect(MediaQuery.disableAnimationsOf(context), isTrue);
    expect(MediaQuery.textScalerOf(context).scale(10), 12);
    expect(Theme.of(context).colorScheme.primary, const Color(0xff077566));
  });

  testWidgets('连续切换页面后保留日历视图，窄屏下键盘可弹出', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = const [Locale('zh')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await _launch(tester);
    await tapText(tester, '跳过引导');
    await tapText(tester, '日历');
    await tapText(tester, '周');
    for (final label in ['我的', '知识库', '日历']) {
      await tester.tap(find.text(label).last);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(
      tester.widget<ReviewCalendar>(find.byType(ReviewCalendar)).monthly,
      isFalse,
    );
    await tapText(tester, '添加');
    tester.view.viewInsets = const FakeViewPadding(bottom: 340);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(TextField).last).height, greaterThan(48));
    expect(tester.takeException(), isNull);
  });

  testWidgets('双输入区右滑设置，立即返回后列表可读最新正文', (tester) async {
    final vault = _EmptyVault();
    tester.platformDispatcher.localesTestValue = const [Locale('zh')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await _launch(tester, vault);
    await tapText(tester, '跳过引导');
    await tapText(tester, '添加');
    expect(find.byType(TextField), findsNWidgets(2));
    final writingArea = tester.getRect(find.byType(TextField).last);
    final drag = await tester.startGesture(writingArea.center);
    await drag.moveBy(const Offset(30, 0));
    await tester.pump();
    await drag.moveBy(const Offset(90, 0));
    await tester.pump();
    final panel = find.byType(Drawer);
    final partial = tester.getRect(panel);
    expect(partial.right, greaterThan(0));
    expect(partial.left, lessThan(0));
    await drag.moveBy(const Offset(-45, 0));
    await tester.pump();
    expect(tester.getRect(panel).right, lessThan(partial.right));
    await drag.moveBy(const Offset(220, 0));
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsOneWidget);
    await tester.drag(find.byType(Drawer), const Offset(-400, 0));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '常量');
    await tester.enterText(find.byType(TextField).last, '第一段');
    await tester.pump(const Duration(milliseconds: 400));
    expect(vault.record?['body'], '第一段');
    await tester.enterText(find.byType(TextField).last, '第一段\n第二段');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(vault.schedules.created.single['offsets'], [1, 4, 11, 25, 55]);
    await tapText(tester, '常量');
    expect(find.textContaining('第二段', findRichText: true), findsWidgets);
  });

  for (final draft in [false, true]) {
    testWidgets('从知识库点开常量直接显示正文 draft=$draft', (tester) async {
      tester.platformDispatcher.localesTestValue = const [Locale('zh')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      const body = '圆周率是一个数学常量。';
      await _launch(
        tester,
        _EmptyVault(
          record: {
            'title': '常量',
            'body': draft ? '' : body,
            'id': 'n',
            'version': 1,
            'tags': <String>[],
          },
          autosaved: draft ? {'body': body, 'version': 1} : null,
        ),
      );
      await tapText(tester, '跳过引导');
      await tapText(tester, '知识库');
      final card = find.ancestor(
        of: find.text('常量'),
        matching: find.byType(Card),
      );
      expect(card, findsOneWidget);
      if (!draft) {
        expect(
          find.descendant(of: card, matching: find.text(body)),
          findsOneWidget,
        );
      }
      await tapText(tester, '常量');
      expect(find.text(body, findRichText: true), findsOneWidget);
      expect(find.text('正在显示自动保存的草稿'), draft ? findsOneWidget : findsNothing);
    });
  }

  testWidgets('未知系统语言回落中文，引导可跳过且五个入口可达', (tester) async {
    tester.platformDispatcher.localesTestValue = const [Locale('fr')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await _launch(tester);
    await tapText(tester, '跳过引导');
    expect(find.text('今天没有安排复习'), findsOneWidget);
    await tapText(tester, '日历');
    await tapText(tester, '月');
    expect(find.text('周'), findsOneWidget);
    await tapText(tester, '添加');
    expect(find.byType(TextField), findsNWidgets(2));
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('知识库中还没有笔记'), findsOneWidget);
    await tapText(tester, '我的');
    expect(find.text('语言'), findsOneWidget);
    await tapText(tester, '首页');
    expect(find.text('今天没有安排复习'), findsOneWidget);
  });

  testWidgets('窄屏切换主题和语言，重建后保留选择和引导完成状态', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.localesTestValue = const [Locale('en', 'GB')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await _launch(tester);
    await tapText(tester, 'Go to Home');
    await tapText(tester, 'Profile');
    final app = find.byType(MaterialApp);
    expect(tester.widget<MaterialApp>(app).themeMode, ThemeMode.system);
    for (final entry in {
      'Light': ThemeMode.light,
      'System default': ThemeMode.system,
      'Dark': ThemeMode.dark,
    }.entries) {
      await tapText(tester, 'Theme');
      await tapText(tester, entry.key);
      expect(tester.widget<MaterialApp>(app).themeMode, entry.value);
    }
    await tapText(tester, 'Language');
    await tapText(tester, '简体中文');
    expect(find.text('个人中心'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await _launch(tester);
    expect(find.text('今天没有安排复习'), findsOneWidget);
    expect(tester.widget<MaterialApp>(app).themeMode, ThemeMode.dark);
    await tapText(tester, '我的');
    await tapText(tester, '语言');
    await tapText(tester, '跟随系统');
    expect(find.text('Language'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _NoSession extends Fake implements SessionStore {
  @override
  Future<bool> hasActive() async => false;
}
