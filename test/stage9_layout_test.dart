import 'package:ebbinghaus_notes/features/navigation/notes_shell.dart';
import 'package:ebbinghaus_notes/features/review/presentation/review_calendar.dart';
import 'package:ebbinghaus_notes/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show launchEmptyNotes, tapText;

void main() {
  for (final language in ['zh', 'en']) {
    for (final reduced in [false, true]) {
      final mode = '$language，减少动画 $reduced';
      final l = lookupAppLocalizations(Locale(language));

      Future<void> launch(WidgetTester tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 640);
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        SharedPreferences.setMockInitialValues({
          'onboarded': true,
          'languageCode': language,
          'display.size': 2,
          'display.reduced': reduced,
        });
        await launchEmptyNotes(tester);
        final context = tester.element(find.byType(SectionPage));
        expect(MediaQuery.textScalerOf(context).scale(10), 24);
        expect(MediaQuery.disableAnimationsOf(context), reduced);
      }

      testWidgets('320 宽、系统字号 200% 叠加应用最大字号，保留五页入口和日历操作 ($mode)', (
        tester,
      ) async {
        await launch(tester);
        for (final section in NotesSection.values) {
          final tab = find
              .byWidgetPredicate(
                (widget) =>
                    widget is Tooltip && widget.message == section.title(l),
              )
              .hitTestable();
          expect(tab, findsOneWidget);
          expect(tester.getSize(tab).shortestSide, greaterThanOrEqualTo(48));
        }

        await tapText(tester, l.navCalendar);
        final grid = find.byType(ReviewCalendar);
        ReviewCalendar calendar() => tester.widget<ReviewCalendar>(grid);
        expect(calendar().monthly, isTrue);
        expect(
          find.descendant(of: grid, matching: find.byType(PageView)),
          reduced ? findsNothing : findsOneWidget,
        );
        final weekButton = find.ancestor(
          of: find.text(l.rbWeek),
          matching: find.byType(TextButton),
        );
        expect(tester.getSize(weekButton).height, greaterThanOrEqualTo(48));
        await tapText(tester, l.rbWeek);
        expect(calendar().monthly, isFalse);
        final next = find.byTooltip(l.rbForward);
        await Scrollable.ensureVisible(tester.element(next), alignment: .5);
        await tester.pumpAndSettle();
        await tester.tap(next);
        await tester.pumpAndSettle();
        expect(calendar().selected, '2027-01-05');
        await Scrollable.ensureVisible(
          tester.element(find.text(l.rbToday)),
          alignment: .5,
        );
        await tester.pumpAndSettle();
        await tapText(tester, l.rbToday);
        expect(calendar().selected, calendar().today);

        await tapText(tester, l.navMe);
        expect(
          tester.widget<SectionPage>(find.byType(SectionPage)).section,
          NotesSection.me,
        );
        await tapText(tester, l.library);
        expect(
          tester.widget<SectionPage>(find.byType(SectionPage)).section,
          NotesSection.library,
        );
        await tapText(tester, l.navAdd);
        expect(find.byType(TextField), findsNWidgets(2));
      });

      testWidgets('窄屏大字号弹出键盘后仍可输入正文 ($mode)', (tester) async {
        await launch(tester);
        await tapText(tester, l.navAdd);
        final fields = find.byType(TextField);
        expect(fields, findsNWidgets(2));
        await tester.showKeyboard(fields.last);
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(fields.last.hitTestable(), findsOneWidget);
        expect(tester.getSize(fields.last).height, greaterThanOrEqualTo(48));
      });
    }
  }
}
