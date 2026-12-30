import 'package:ebbinghaus_notes/features/library/data/library_store.dart'
    as db;
import 'package:ebbinghaus_notes/features/library/library_context.dart';
import 'package:ebbinghaus_notes/features/library/presentation/library_page.dart';
import 'package:ebbinghaus_notes/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Library extends Fake implements db.LibraryStore {
  final store = _Vault();

  @override
  Future<db.VaultStore> vault(String id) async => store;
}

class _Vault extends Fake implements db.VaultStore {
  final searches = <(String, bool)>[];
  final pages = <(int, int, bool)>[];
  int extra = 0;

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
  }) async {
    searches.add((query, favorites));
    pages.add((offset, limit, previewOnly));
    return [
      if ('数学常量'.contains(query))
        {'id': 'math', 'title': '数学常量', 'body': '圆周率', 'favorite': true},
      if (!favorites && '音乐词典'.contains(query))
        {'id': 'music', 'title': '音乐词典', 'body': '音程'},
      if (!favorites && query.isEmpty)
        for (var i = 0; i < extra; i++)
          {'id': 'id$i', 'title': '测试笔记 $i', 'excerpt': '摘要 $i'},
    ].skip(offset).take(limit).toList();
  }
}

Future<_Vault> _open(
  WidgetTester tester, {
  ValueNotifier<bool>? visible,
  int extra = 0,
}) async {
  final library = _Library();
  library.store.extra = extra;
  final page = LibraryPage(store: library, vaultId: 'test');
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: visible == null
              ? page
              : ValueListenableBuilder<bool>(
                  valueListenable: visible,
                  builder: (_, enabled, child) =>
                      TickerMode(enabled: enabled, child: child!),
                  child: page,
                ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.text('音乐词典'), findsOneWidget);
  library.store.searches.clear();
  return library.store;
}

void main() {
  final field = find.byType(TextField);
  const pause = Duration(milliseconds: 200);

  testWidgets('加载 101 篇只追加下一页，收藏从第一页开始', (tester) async {
    final vault = await _open(tester, extra: 99);
    final next = find.text('加载更多');
    Future<void> scrollTo(Finder target) => tester.scrollUntilVisible(
      target,
      420,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    for (var i = 0; i < 2; i++) {
      await scrollTo(next);
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pumpAndSettle();
    }
    await scrollTo(find.text('测试笔记 98'));
    expect(find.text('摘要 98'), findsOneWidget);
    expect(next, findsNothing);
    expect(vault.pages, [(0, 51, true), (50, 51, true), (100, 51, true)]);
    await tester.tap(find.text('收藏'));
    await tester.pumpAndSettle();
    expect(vault.pages.last, (0, 51, true));
    expect(find.text('数学常量'), findsOneWidget);
  });

  testWidgets('连续输入保留清空按钮，只搜索最后的词', (tester) async {
    final vault = await _open(tester);
    for (final text in ['数', '数学', '数学常']) {
      await tester.enterText(field, text);
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.byIcon(Icons.cancel_rounded), findsOneWidget);
    expect(vault.searches, isEmpty);
    await tester.pump(pause);
    await tester.pumpAndSettle();
    expect(vault.searches, [('数学常', false)]);
    expect(find.text('数学常量'), findsOneWidget);
    expect(find.text('音乐词典'), findsNothing);
  });

  testWidgets('拼音组合期间不查询，仅结束组合且文字未变时也能搜索', (tester) async {
    final vault = await _open(tester);
    await tester.showKeyboard(field);
    const composing = TextEditingValue(
      text: '音',
      selection: TextSelection.collapsed(offset: 1),
      composing: TextRange(start: 0, end: 1),
    );
    tester.testTextInput.updateEditingValue(composing);
    await tester.pump(pause);
    expect(vault.searches, isEmpty);
    tester.testTextInput.updateEditingValue(
      composing.copyWith(composing: TextRange.empty),
    );
    await tester.pump(pause);
    await tester.pumpAndSettle();
    expect(vault.searches, [('音', false)]);
    expect(find.text('数学常量'), findsNothing);
  });

  testWidgets('提交、清空及切换收藏立即生效并取消旧查询', (tester) async {
    final vault = await _open(tester);
    await tester.enterText(field, '音乐');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(vault.searches, [('音乐', false)]);
    await tester.enterText(field, '音');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.cancel_rounded));
    await tester.pump();
    expect(vault.searches.last, ('', false));
    await tester.enterText(field, '数学');
    await tester.tap(find.text('收藏'));
    await tester.pump();
    expect(vault.searches.last, ('数学', true));
    await tester.pump(pause);
    await tester.pumpAndSettle();
    expect(vault.searches, [('音乐', false), ('', false), ('数学', true)]);
    expect(find.text('数学常量'), findsOneWidget);
  });

  testWidgets('离屏暂缓查询，切回时保留搜索词，销毁后取消计时', (tester) async {
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    final vault = await _open(tester, visible: visible);
    await tester.enterText(field, '音乐');
    visible.value = false;
    await tester.pump();
    await tester.pump(pause);
    expect(vault.searches, isEmpty);
    visible.value = true;
    await tester.pumpAndSettle();
    expect(vault.searches, [('音乐', false)]);
    expect(find.text('数学常量'), findsNothing);
    await tester.enterText(field, '数学');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(pause);
    expect(vault.searches, [('音乐', false)]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('知识库离屏时多次自动保存，返回后按原搜索词刷新一次', (tester) async {
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    final vault = await _open(tester, visible: visible);
    await tester.enterText(field, '数学');
    await tester.pump(pause);
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(field),
      listen: false,
    );
    visible.value = false;
    await tester.pump();
    for (var i = 0; i < 3; i++) {
      container.read(libraryRevisionProvider.notifier).changed();
      await tester.pump(pause);
    }
    expect(vault.searches, [('数学', false)]);
    visible.value = true;
    await tester.pumpAndSettle();
    expect(vault.searches, [('数学', false), ('数学', false)]);
    expect(find.text('音乐词典'), findsNothing);
  });
}
