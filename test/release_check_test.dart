import 'package:ebbinghaus_notes/features/updates/release_check.dart';
import 'package:ebbinghaus_notes/features/updates/update_page.dart';
import 'package:ebbinghaus_notes/features/settings/settings.dart';
import 'package:ebbinghaus_notes/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _repo = 'caikuicankui/ebbinghaus-notes';
const _local = '0.1.1-test.1';

Map<String, dynamic> _release(String tag, {bool test = true}) => {
  'tag_name': tag,
  'draft': false,
  'prerelease': test,
  'body': '更新说明',
  'assets': <dynamic>[
    for (final name in ['Ebbinghaus-0.1.1-test.1.apk', 'source.zip'])
      {
        'name': name,
        'state': 'uploaded',
        'browser_download_url':
            'https://github.com/$_repo/releases/download/$tag/$name',
      },
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const version = MethodChannel('ebbinghaus/version');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    messenger.setMockMethodCallHandler(version, (_) async => _local);
  });
  tearDown(() {
    latestRelease.value = null;
    messenger.setMockMethodCallHandler(version, null);
  });
  test('正式构建指向本项目，已有预发布标签可以识别', () {
    expect(officialRepository, _repo);
    final release = parseRelease(_repo, _local, _release('v$_local'));
    expect(release.newer, false);
    expect(release.notes, '更新说明');
    expect(
      release.apks.single.pathSegments.last,
      'Ebbinghaus-0.1.1-test.1.apk',
    );
  });
  test('测试版能按数字比较，正式版优先于同版本测试版，构建号不触发升级', () {
    expect(
      parseRelease(_repo, '0.1.1-test.9', _release('v0.1.1-test.10')).newer,
      true,
    );
    expect(
      parseRelease(_repo, _local, _release('v0.1.1', test: false)).newer,
      true,
    );
    expect(
      parseRelease(_repo, '0.1.1+2', _release('v0.1.1+8', test: false)).newer,
      false,
    );
    expect(
      parseRelease(_repo, _local, _release('v0.1.0', test: false)).newer,
      false,
    );
  });
  test('只接收官方仓库同一标签下已上传的 APK，不使用外链或草稿', () {
    final row = _release('v0.1.1', test: false);
    final assets = row['assets'] as List;
    assets.addAll([
      {
        ...assets.first as Map,
        'browser_download_url': 'https://elsewhere.invalid/file.apk',
      },
      {...assets.first as Map, 'name': '../file.apk'},
      {...assets.first as Map, 'state': 'starter'},
    ]);
    expect(parseRelease(_repo, '0.1.0', row).apks, hasLength(1));
    for (final change in [
      {'draft': true},
      {'tag_name': 'v1.0.0/../a'},
      {'tag_name': 'v1.1.1-test.2'},
    ]) {
      expect(
        () => parseRelease(_repo, '0.1.0', {...row, ...change}),
        throwsFormatException,
      );
    }
    expect(
      () => parseRelease('other/ebbinghaus-notes', '0.1.0', row),
      throwsFormatException,
    );
  });
  test('自动检查默认关闭，首次启动不写入检查记录', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await autoCheckUpdates(prefs, DateTime(2026, 12, 28));
    expect(prefs.getKeys(), isEmpty);
  });
  test('列表过滤草稿与错误条目，正式版和预发布版互不误报', () {
    final releases = [
      _release('v0.1.1-test.10'),
      null,
      _release('v0.1.0', test: false),
      {..._release('v1.2.3-test.1'), 'draft': true},
      _release('v0.1.1-test.2'),
      _release('v0.3.1'),
      _release('n/a'),
    ];
    expect(selectRelease(_repo, _local, releases)?.tag, 'v0.1.1-test.10');
    expect(selectRelease(_repo, '0.1.0', releases)?.tag, 'v0.1.0');
    expect(
      selectRelease(_repo, _local, [
        ...releases,
        _release('v0.1.1', test: false),
      ])?.tag,
      'v0.1.1',
    );
    expect(selectRelease(_repo, '0.1.0', [_release('v0.1.1-test.1')]), isNull);
  });
  test('授权后一天只自动检查一次，失败不阻断使用，关闭后不再联网', () async {
    final prefs = await SharedPreferences.getInstance();
    final time = DateTime(2026, 12, 28);
    var calls = 0;
    Future<void> attempt(DateTime t) => autoCheckUpdates(
      prefs,
      t,
      lookup: (repo, installed) async {
        calls++;
        expect(repo, _repo);
        expect(installed, _local);
        throw const FormatException();
      },
    );
    await attempt(time);
    expect(calls, 0);
    await prefs.setBool('updates.automatic', true);
    await Future.wait([attempt(time), attempt(time)]);
    await attempt(time.add(const Duration(hours: 23)));
    expect(calls, 1);
    await attempt(time.add(const Duration(days: 1)));
    expect(calls, 2);
    await prefs.setBool('updates.automatic', false);
    await attempt(time.add(const Duration(days: 2)));
    expect(calls, 2);
  });
  testWidgets('查看版本不访问网络，手动检查展示说明和 APK，离线重试隐藏旧结果', (tester) async {
    final prefs = await SharedPreferences.getInstance();
    var calls = 0;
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
          home: UpdatePage(
            lookup: (repo, installed) async {
              if (calls++ > 0) throw const FormatException();
              return parseRelease(repo, installed, _release('v0.1.1-test.3'));
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(_local), findsOneWidget);
    expect(find.text(_repo), findsOneWidget);
    expect(calls, 0);
    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    expect(find.text('发现新版本'), findsOneWidget);
    expect(find.text('下载官方 APK'), findsOneWidget);
    expect(find.text('更新说明'), findsOneWidget);
    await tester.tap(find.text('检查更新'));
    await tester.pumpAndSettle();
    expect(find.textContaining('版本检查失败'), findsOneWidget);
    expect(find.text('下载官方 APK'), findsNothing);
    expect(calls, 2);
  });
}
