import 'package:ebbinghaus_notes/features/library/data/library_store.dart'
    as db;
import 'package:ebbinghaus_notes/features/library/library_context.dart';
import 'package:ebbinghaus_notes/features/review/data/schedule_store.dart';
import 'package:ebbinghaus_notes/features/review/data/session_store.dart';
import 'package:ebbinghaus_notes/features/review/presentation/review_board.dart';
import 'package:ebbinghaus_notes/features/settings/settings.dart';
import 'package:ebbinghaus_notes/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Store extends Fake implements db.LibraryStore {
  @override
  Future<db.VaultStore> vault(String id) async => _Vault(id);
}

class _Vault extends Fake implements db.VaultStore {
  _Vault(this.key);
  final String key;
  @override
  SessionStore get sessions => _NoSession();
  @override
  ScheduleStore get schedules => _Schedules(key);
}

class _Schedules extends Fake implements ScheduleStore {
  _Schedules(this.key);
  final String key;
  @override
  Future<List<ScheduleRow>> tasksForDay(
    String day, {
    bool includeSnapshot = true,
  }) => tasks();
  @override
  Future<int> newNotes(String day) async => 0;
  @override
  Future<List<ScheduleRow>> plans({
    String? noteId,
    String? itemId,
    bool includeSnapshot = true,
  }) async => [];
  @override
  Future<List<ScheduleRow>> tasks({
    String? planId,
    bool includeSnapshot = true,
  }) async => [
    {
      'id': 't1',
      'settings': {'policy': 'keep'},
      'status': key == 'a' ? 'completed' : 'pending',
      'due': '2024-02-29',
      'title': key,
      'planStatus': key == 'a' ? 'archived' : 'active',
    },
    {
      'id': 't2',
      'status': 'skipped',
      'due': '2024-02-29',
      'title': 'skip',
      'planStatus': 'active',
    },
  ];
}

void main() {
  testWidgets('全库汇总包含当天已归档的完成项并排除跳过的节点', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          boardClockProvider.overrideWithValue(() => DateTime(2024, 2, 29, 12)),
          catalogProvider.overrideWith(
            (ref) async => (
              store: _Store(),
              choices: [(id: 'a', name: '数学'), (id: 'b', name: '英语')],
              active: 'a',
            ),
          ),
        ],
        child: const MaterialApp(
          locale: Locale('zh'),
          localizationsDelegates: [
            AppLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: [Locale('zh')],
          home: Scaffold(body: ReviewBoard(calendar: false)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('1 / 1'), findsOneWidget);
    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('全部知识库').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('1 / 2'), findsOneWidget);
  });
}

class _NoSession extends Fake implements SessionStore {
  @override
  Future<bool> hasActive() async => false;
}
