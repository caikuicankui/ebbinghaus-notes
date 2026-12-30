import 'package:ebbinghaus_notes/features/editor/note_editor.dart';
import 'package:ebbinghaus_notes/features/library/data/library_store.dart'
    as db;
import 'package:ebbinghaus_notes/l10n/app_localizations.dart';
import 'package:ebbinghaus_notes/features/review/data/schedule_store.dart';
import 'package:ebbinghaus_notes/features/settings/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Store extends Fake implements db.LibraryStore {
  final notes = _Vault();
  @override
  Future<db.VaultStore> vault(String id) async => notes;
}

class _Vault extends Fake implements db.VaultStore {
  @override
  late final _Schedules schedules = _Schedules(this);
  db.Row? saved, fallback;
  bool offline = false;
  @override
  Future<List<db.Row>> folders() async => [];
  @override
  Future<db.Row?> draft(String key) async => null;
  @override
  Future<String> saveNote(db.Row fields, {String? draftKey}) async {
    if (offline) throw StateError('write failed');
    saved = fields;
    return '1';
  }

  @override
  Future<void> saveDraft(String key, db.Row fields) async {
    fallback = fields;
  }
}

class _Schedules extends Fake implements ScheduleStore {
  _Schedules(this.vault);
  final _Vault vault;
  final commands = <String>[];
  final plansCreated = <db.Row>[];
  @override
  Future<String> saveNoteAndStart(
    db.Row fields, {
    String? draftKey,
    required db.Row settings,
    required String learningDay,
    required String commandId,
    DateTime? at,
  }) async {
    commands.add(commandId);
    final id = await vault.saveNote(fields, draftKey: draftKey);
    expect(learningDay, fields['learningDate']);
    plansCreated.add(settings);
    return id;
  }
}

Future<_Vault> _open(
  WidgetTester tester, {
  Map<String, Object> values = const {},
}) async {
  final store = _Store();
  SharedPreferences.setMockInitialValues(values);
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: NoteEditor(store: store, vaultId: 'test'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return store.notes;
}

void main() {
  testWidgets('读屏可以区分有内容的标题和正文，并识别编辑器操作', (tester) async {
    await _open(tester);
    final fields = find.byType(TextField);
    await tester.enterText(fields.first, '常量');
    await tester.enterText(fields.last, '不会改变的值');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(fields.first).label, '标题');
    expect(tester.getSemantics(fields.last).label, '正文');
    expect(tester.getSemantics(fields.first).value, '常量');
    expect(tester.getSemantics(fields.last).value, '不会改变的值');
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });

  testWidgets('先写标题再写正文只自动排一次，新建另一篇获得独立计划', (tester) async {
    final vault = await _open(tester);
    final plans = vault.schedules.plansCreated;
    await tester.enterText(find.byType(TextField).first, '  ');
    await tester.pump(const Duration(milliseconds: 350));
    expect(plans, isEmpty);
    await tester.enterText(find.byType(TextField).first, '常量');
    await tester.pump(const Duration(milliseconds: 350));
    expect(plans.single['offsets'], [1, 4, 11, 25, 55]);
    expect(plans.single['mode'], 'custom');
    expect(plans.single['autoWhole'], true);
    expect(plans.single['longEnabled'], false);
    await tester.enterText(find.byType(TextField).last, '不会改变的值');
    await tester.pump(const Duration(milliseconds: 350));
    expect(plans, hasLength(1));
    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建另一篇笔记'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '变量');
    await tester.pump(const Duration(milliseconds: 350));
    expect(plans, hasLength(2));
    expect(vault.schedules.commands.toSet(), hasLength(2));
  });

  testWidgets('保留用户的默认计划', (tester) async {
    final vault = await _open(
      tester,
      values: {'review.defaults': '{"mode":"fixed","longEnabled":true}'},
    );
    await tester.enterText(find.byType(TextField).last, '正文');
    await tester.pump(const Duration(milliseconds: 350));
    expect(vault.schedules.plansCreated.single['mode'], 'fixed');
    expect(vault.schedules.plansCreated.single['longEnabled'], true);
  });

  testWidgets('写之前可以选择仅保存', (tester) async {
    final vault = await _open(tester);
    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('自动安排复习'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '仅保存');
    await tester.pump(const Duration(milliseconds: 350));
    expect(vault.saved?['body'], '仅保存');
    expect(vault.schedules.plansCreated, isEmpty);
  });

  testWidgets('长文输入、编辑标题及自动保存时不重建另一个输入框', (tester) async {
    final vault = await _open(tester);
    final title = find.byType(TextField).first;
    final body = find.byType(TextField).last;
    final originalTitle = tester.widget<TextField>(title);
    final text = '甲乙' * 2000;
    await tester.enterText(body, text);
    await tester.pump();
    expect(find.text('4000 字'), findsOneWidget);
    expect(identical(tester.widget<TextField>(title), originalTitle), isTrue);
    final originalBody = tester.widget<TextField>(body);
    await tester.enterText(title, '笔记');
    await tester.pump();
    expect(identical(tester.widget<TextField>(body), originalBody), isTrue);
    await tester.pump(const Duration(milliseconds: 350));
    expect(vault.saved?['body'], text);
    expect(vault.saved?['title'], '笔记');
    expect(identical(tester.widget<TextField>(body), originalBody), isTrue);
    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建另一篇笔记'));
    await tester.pumpAndSettle();
    expect(find.text('新建另一篇笔记'), findsNothing);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.text('0 字'), findsOneWidget);
    expect(tester.widget<TextField>(body).controller!.text, isEmpty);
  });

  testWidgets('正文按字素计数，选区、插入格式、撤销与重做同步', (tester) async {
    final vault = await _open(tester);
    final body = find.byType(TextField).last;
    final field = tester.widget<TextField>(body);
    for (final (text, count) in [
      ('甲👩', 2),
      ('甲👩‍💻', 2),
      ('甲👩‍💻e', 3),
      ('甲👩‍💻e\u0301', 3),
      ('甲👩‍💻', 2),
      ('甲乙', 2),
    ]) {
      await tester.enterText(body, text);
      await tester.pump();
      expect(find.text('$count 字'), findsOneWidget);
    }
    await tester.pump(const Duration(milliseconds: 600));
    field.controller!.selection = const TextSelection(
      baseOffset: 0,
      extentOffset: 1,
    );
    await tester.pump();
    expect(find.text('2 字'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.text_format));
    await tester.pumpAndSettle();
    await tester.tap(find.text('B'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('6 字'), findsOneWidget);
    expect(vault.saved?['body'], '**甲**乙');
    field.undoController!.undo();
    await tester.pump();
    expect(find.text('2 字'), findsOneWidget);
    field.undoController!.redo();
    await tester.pump();
    expect(find.text('6 字'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
  });

  testWidgets('保存失败保留输入和重试，重试后正确更新侧栏', (tester) async {
    final vault = await _open(tester);
    vault.offline = true;
    await tester.enterText(find.byType(TextField).last, '正文');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(vault.fallback?['body'], '正文');
    final retry = find.text('草稿保存失败，点此重试');
    expect(retry, findsOneWidget);
    vault.offline = false;
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(retry, findsNothing);
    expect(vault.saved?['body'], '正文');
    expect(vault.schedules.commands, hasLength(2));
    expect(vault.schedules.commands.toSet(), hasLength(1));
    await tester.tap(find.byIcon(Icons.more_horiz_rounded));
    await tester.pumpAndSettle();
    expect(find.text('新建另一篇笔记'), findsOneWidget);
  });
}
