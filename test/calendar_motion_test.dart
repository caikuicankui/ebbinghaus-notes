import 'package:ebbinghaus_notes/features/library/data/library_store.dart'
    as db;
import 'package:ebbinghaus_notes/features/library/library_context.dart';
import 'package:ebbinghaus_notes/features/review/data/schedule_store.dart';
import 'package:ebbinghaus_notes/features/review/data/session_store.dart';
import 'package:ebbinghaus_notes/features/review/presentation/review_board.dart';
import 'package:ebbinghaus_notes/features/review/presentation/review_calendar.dart';
import 'package:ebbinghaus_notes/features/settings/settings.dart';
import 'package:ebbinghaus_notes/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Library extends Fake implements db.LibraryStore {
  @override
  Future<db.VaultStore> vault(String id) async => _Vault();
}

class _Vault extends Fake implements db.VaultStore {
  @override
  SessionStore get sessions => _Sessions();
  @override
  ScheduleStore get schedules => _Schedules();
}

class _Sessions extends Fake implements SessionStore {
  @override
  Future<bool> hasActive() async => false;
}

class _Schedules extends Fake implements ScheduleStore {
  @override
  Future<List<ScheduleRow>> tasksForDay(
    String day, {
    bool includeSnapshot = true,
  }) async => [
    for (final done in [false, true])
      {
        'id': done ? '2' : '1',
        'title': done ? '已读样例' : '元旦任务',
        'due': '2024-01-01',
        'status': done ? 'completed' : 'pending',
        'planStatus': 'active',
      },
  ];
  @override
  Future<List<ScheduleRow>> plans({
    String? noteId,
    String? itemId,
    bool includeSnapshot = true,
  }) async => [];
  @override
  Future<int> newNotes(String day) async => 0;
}

Future<void> _open(
  WidgetTester tester, {
  bool reduced = false,
  bool calendar = true,
  String today = '2023-12-31',
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        boardClockProvider.overrideWithValue(() => DateTime.parse(today)),
        sharedPreferencesProvider.overrideWithValue(prefs),
        catalogProvider.overrideWith(
          (ref) async => (
            store: _Library(),
            choices: [(id: 'test', name: '测试')],
            active: 'test',
          ),
        ),
      ],
      child: MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations:
                reduced || MediaQuery.disableAnimationsOf(context),
          ),
          child: child!,
        ),
        home: Scaffold(body: ReviewBoard(calendar: calendar)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

final _calendar = find.byType(ReviewCalendar);
String _selected(WidgetTester tester) =>
    tester.widget<ReviewCalendar>(_calendar).selected;

Future<void> _swipe(WidgetTester tester, double dx) async {
  await tester.drag(_calendar, Offset(dx, 0));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('松手后及时同步新月份与当天任务', (tester) async {
    await _open(tester);
    await tester.drag(_calendar, const Offset(-240, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('2024年1月'), findsOneWidget);
    expect(find.text('元旦任务'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('单行周历下缘的留白也能起手拖动', (tester) async {
    await _open(tester);
    await tester.tap(find.text('周'));
    await tester.pumpAndSettle();
    final row = tester.getRect(find.byType(PageView));
    final date = tester.getRect(find.text('28'));
    await tester.dragFrom(
      Offset(row.center.dx, date.center.dy + 40),
      const Offset(-250, 0),
    );
    await tester.pumpAndSettle();
    expect(_selected(tester), '2024-01-07');
  });

  testWidgets('月历随手指移动，拖回不翻月，跨年后同步日期、筛选和任务', (tester) async {
    await _open(tester);
    await tester.tap(find.text('全部状态'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('待复习'));
    await tester.pumpAndSettle();
    final cell = find.text('16');
    final start = tester.getCenter(cell).dx;
    final drag = await tester.startGesture(tester.getCenter(_calendar));
    await drag.moveBy(const Offset(-32, 0));
    await tester.pump();
    await drag.moveBy(const Offset(-70, 0));
    await tester.pump();
    final moved = tester.getCenter(cell.first).dx;
    expect(moved, lessThan(start - 50));
    expect(_selected(tester), '2023-12-31');
    await drag.moveBy(const Offset(52, 0));
    await tester.pump();
    expect(tester.getCenter(cell.first).dx, greaterThan(moved + 40));
    await drag.up();
    await tester.pumpAndSettle();
    expect(_selected(tester), '2023-12-31');
    expect(tester.getCenter(cell).dx, closeTo(start, .01));
    await _swipe(tester, -260);
    expect(_selected(tester), '2024-01-01');
    expect(find.text('2024年1月'), findsOneWidget);
    expect(find.text('元旦任务'), findsOneWidget);
    expect(find.text('已读样例'), findsNothing);
    await _swipe(tester, 260);
    expect(_selected(tester), '2023-12-01');
    await tester.tap(find.text('今天'));
    await tester.pumpAndSettle();
    expect(_selected(tester), '2023-12-31');
  });

  testWidgets('周视图按七天翻动，返回月视图可点闰日和跳回今天', (tester) async {
    await _open(tester, today: '2024-01-31');
    await tester.tap(find.text('周'));
    await tester.pumpAndSettle();
    await _swipe(tester, -260);
    expect(_selected(tester), '2024-02-07');
    await tester.tap(find.text('月'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('29').last);
    await tester.pumpAndSettle();
    expect(_selected(tester), '2024-02-29');
    await _swipe(tester, -260);
    expect(_selected(tester), '2024-03-01');
    await tester.tap(find.text('今天'));
    await tester.pumpAndSettle();
    expect(find.text('2024年1月'), findsOneWidget);
    await _swipe(tester, -260);
    expect(_selected(tester), '2024-02-01');
    expect(tester.takeException(), isNull);
  });

  testWidgets('翻月箭头也显示移动过程，连点可以接着翻页', (tester) async {
    await _open(tester, today: '2023-09-30');
    final start = tester.getCenter(find.text('16')).dx;
    final next = find.byTooltip('下一周期');
    await tester.tap(next);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('16'), findsNWidgets(2));
    expect(tester.getCenter(find.text('16').first).dx, lessThan(start));
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(_selected(tester), '2023-11-01');
    await tester.tap(find.byTooltip('上一周期'));
    await tester.pumpAndSettle();
    expect(_selected(tester), '2023-10-01');
    await tester.tap(find.text('31'));
    await tester.pumpAndSettle();
    expect(_selected(tester), '2023-10-31');
  });

  testWidgets('减少动效时仍可左右切换，箭头直接定位', (tester) async {
    await _open(tester, reduced: true);
    await _swipe(tester, -260);
    expect(_selected(tester), '2024-01-01');
    await tester.tap(find.byTooltip('上一周期'));
    await tester.pump();
    expect(_selected(tester), '2023-12-01');
    await tester.pumpAndSettle();
  });

  testWidgets('切换系统减弱动画时保留翻页位置，箭头滑动中可立即回到今天', (tester) async {
    await _open(tester);
    await _swipe(tester, -260);
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
    dispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
      disableAnimations: true,
    );
    await tester.pumpAndSettle();
    dispatcher.clearAccessibilityFeaturesTestValue();
    await tester.pumpAndSettle();
    await tester.tap(find.text('16'));
    await tester.pumpAndSettle();
    expect(_selected(tester), '2024-01-16');
    await tester.tap(find.byTooltip('下一周期'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 48));
    await tester.tap(find.text('今天'));
    await tester.pumpAndSettle();
    expect(_selected(tester), '2023-12-31');
    await tester.tap(find.text('16'));
    await tester.pumpAndSettle();
    expect(_selected(tester), '2023-12-16');
  });

  testWidgets('首页周概览不拦截横向手势', (tester) async {
    await _open(tester, calendar: false);
    await _swipe(tester, -260);
    expect(_selected(tester), '2023-12-31');
    expect(find.text('31'), findsOneWidget);
  });
}
