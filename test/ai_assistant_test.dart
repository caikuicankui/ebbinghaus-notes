import 'package:ebbinghaus_notes/features/ai/ai_assistant_page.dart';
import 'package:ebbinghaus_notes/features/ai/ai_provider.dart';
import 'package:ebbinghaus_notes/features/ai/ai_settings_page.dart';
import 'package:ebbinghaus_notes/features/library/data/library_store.dart'
    as db;
import 'package:ebbinghaus_notes/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Service implements AiProvider {
  final requests = <(String, String)>[];
  bool fail = false;

  @override
  Future<String> generate(
    AiConfig config,
    String instruction,
    String selection,
  ) async {
    requests.add((instruction, selection));
    if (fail) throw StateError('private error');
    return '可编辑结果';
  }
}

class _Vault extends Fake implements db.VaultStore {
  final saved = <db.Row>[];
  bool fail = false;
  @override
  Future<String> saveNote(db.Row fields, {String? draftKey}) async {
    if (fail) throw StateError('storage');
    saved.add(fields);
    return 'new';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const url = 'https://example.invalid/v1/chat/completions';
  const body = '仅此发送\n保留本地';
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late _Service service;
  late _Vault vault;
  late Map<String, Object> settings;
  late List<String> calls;
  setUp(() {
    service = _Service();
    vault = _Vault();
    settings = {'enabled': true, 'model': 'demo', 'endpoint': url};
    calls = [];
    messenger.setMockMethodCallHandler(aiChannel, (call) async {
      calls.add(call.method);
      if (call.method == 'read') return settings;
      if (call.method == 'save') {
        settings['enabled'] = call.arguments['enabled'];
      }
      return null;
    });
  });
  tearDown(() => messenger.setMockMethodCallHandler(aiChannel, null));

  Future<void> open(WidgetTester tester, {bool configure = false}) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: configure
              ? const AiSettingsPage()
              : Scaffold(
                  appBar: AppBar(
                    actions: [
                      AiAssistantButton(
                        vault: vault,
                        title: '标题不发送',
                        body: body,
                        provider: service,
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String label) async {
    final button = find.text(label).last;
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  Future<void> assistant(WidgetTester tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('AI 辅助'));
    await tester.pumpAndSettle();
  }

  testWidgets('未配置或关闭时隐藏入口，禁用后不读取密钥', (tester) async {
    settings.clear();
    await open(tester);
    expect(find.byTooltip('AI 辅助'), findsNothing);
    expect(calls, ['read']);
    await expectLater(
      const CompatibleAi().generate(
        const AiConfig(false, url, 'demo'),
        '摘要',
        body,
      ),
      throwsFormatException,
    );
    expect(calls, ['read']);
  });
  testWidgets('未发送内容前可关闭 AI', (tester) async {
    await open(tester, configure: true);
    await press(tester, '启用 AI');
    await press(tester, '保存');
    expect(settings['enabled'], false);
    expect(calls, ['read', 'save']);
  });
  test('无效地址、空白或超长选区在取密钥前拒绝', () async {
    for (final (endpoint, selection) in [
      ('http://example.invalid', body),
      ('https://user@example.invalid', body),
      ('https://example.invalid?key=abc', body),
      ('https://example.invalid#abc', body),
      (url, ' '),
      (url, '字' * 64001),
    ]) {
      await expectLater(
        const CompatibleAi().generate(
          AiConfig(true, endpoint, 'demo'),
          '摘要',
          selection,
        ),
        throwsFormatException,
      );
    }
    expect(calls, isEmpty);
  });
  testWidgets('只发送已核对的选区，取消、重试、保存失败与另存均保留原笔记', (tester) async {
    await assistant(tester);
    final source = tester.widget<TextField>(find.byType(TextField)).controller!;
    source.selection = const TextSelection(baseOffset: 4, extentOffset: 0);
    await tester.pump();
    await press(tester, '预览发送内容');
    expect(find.text('仅此发送'), findsOneWidget);
    expect(find.textContaining(url), findsOneWidget);
    expect(find.textContaining('demo'), findsOneWidget);
    expect(find.textContaining('费用'), findsOneWidget);
    expect(service.requests, isEmpty);
    await press(tester, '取消');
    expect(service.requests, isEmpty);
    service.fail = true;
    await press(tester, '预览发送内容');
    await press(tester, '确认发送');
    expect(service.requests, [('总结知识', '仅此发送')]);
    expect(find.textContaining('private error'), findsNothing);
    service.fail = false;
    await press(tester, '预览发送内容');
    expect(service.requests, hasLength(1));
    await press(tester, '确认发送');
    expect(service.requests, hasLength(2));
    expect(vault.saved, isEmpty);
    expect(find.text('可编辑结果'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '修订后的内容');
    await tester.pumpAndSettle();
    vault.fail = true;
    await press(tester, '保存为新笔记');
    expect(vault.saved, isEmpty);
    expect(find.text('修订后的内容'), findsOneWidget);
    vault.fail = false;
    await press(tester, '保存为新笔记');
    expect(vault.saved.single['body'], '修订后的内容');
    expect(vault.saved.single.containsKey('id'), isFalse);
  });

  testWidgets('核对期间配置改变时中止，禁止发送到未经确认的服务', (tester) async {
    await assistant(tester);
    await press(tester, '选中全文');
    await press(tester, '预览发送内容');
    settings['endpoint'] = 'https://other.invalid';
    await press(tester, '确认发送');
    expect(service.requests, isEmpty);
    expect(vault.saved, isEmpty);
  });

  testWidgets('七种任务逐一确认后按原文发送，放弃草稿均不写入', (tester) async {
    await open(tester);
    for (final task in [
      '总结知识',
      '提取知识点',
      '生成正反面记忆卡片',
      '生成选择题、选项与答案',
      '生成填空题与答案',
      '解释所选知识',
      '整理为 Markdown 笔记',
    ]) {
      final sent = service.requests.length;
      await tester.tap(find.byTooltip('AI 辅助'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await press(tester, task);
      await press(tester, '选中全文');
      await press(tester, '预览发送内容');
      final preview = find.byType(AlertDialog);
      expect(
        find.descendant(of: preview, matching: find.text(task)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: preview, matching: find.text(body)),
        findsOneWidget,
      );
      expect(service.requests, hasLength(sent));
      await press(tester, '确认发送');
      expect(service.requests.last, (task, body));
      expect(service.requests, hasLength(sent + 1));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await press(tester, '取消');
      expect(find.text('可编辑结果'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await press(tester, '放弃草稿');
      expect(vault.saved, isEmpty);
    }
  });
}
