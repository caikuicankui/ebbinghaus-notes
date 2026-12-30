import 'dart:math' as math;

import 'package:ebbinghaus_notes/design/notes_theme.dart';
import 'package:ebbinghaus_notes/design/theme_transition.dart';
import 'package:ebbinghaus_notes/features/settings/display_page.dart';
import 'package:ebbinghaus_notes/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'widget_test.dart' show launchEmptyNotes, tapText;

double _ratio(Color foreground, Color background) {
  final a = Color.alphaBlend(foreground, background).computeLuminance();
  final b = background.computeLuminance();
  return (math.max(a, b) + .05) / (math.min(a, b) + .05);
}

void main() {
  for (final brightness in Brightness.values) {
    test('${brightness.name} 的五种强调色均满足正文与按钮对比度', () {
      for (final accent in Accent.values) {
        final theme = notesTheme(brightness, accent);
        final c = theme.colorScheme;
        final pairs = <(Color, Color)>[
          for (final surface in [
            c.surface,
            theme.scaffoldBackgroundColor,
            c.surfaceContainerHigh,
            c.surfaceContainerHighest,
          ])
            for (final text in [
              c.onSurface,
              c.onSurfaceVariant,
              c.primary,
              c.error,
            ])
              (text, surface),
          (c.onPrimary, c.primary),
          (c.onPrimaryContainer, c.primaryContainer),
          (c.onSecondaryContainer, c.secondaryContainer),
          (
            theme.inputDecorationTheme.hintStyle!.color!,
            theme.inputDecorationTheme.fillColor!,
          ),
        ];
        for (final (text, surface) in pairs) {
          expect(
            _ratio(text, surface),
            greaterThanOrEqualTo(4.5),
            reason: '${accent.name} · $text / $surface',
          );
        }
      }
    });
    for (final language in ['zh', 'en']) {
      testWidgets('显示页的色样、勾选和说明文字可辨认 ($language ${brightness.name})', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(400, 860);
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({
          'onboarded': true,
          'languageCode': language,
          'themeMode': brightness.name,
        });
        final l = lookupAppLocalizations(Locale(language));
        await launchEmptyNotes(tester);
        await tapText(tester, l.navMe);
        await tapText(tester, l.displayOptions);
        for (final accent in Accent.values) {
          final button = find.byTooltip(accent.label(l));
          await tester.tap(button);
          await tester.pumpAndSettle();
          final swatch = find.descendant(
            of: button,
            matching: find.byType(CircleAvatar),
          );
          final theme = Theme.of(tester.element(swatch));
          expect(theme.brightness, brightness);
          final color = tester.widget<CircleAvatar>(swatch).backgroundColor!;
          final check = tester.widget<Icon>(
            find.descendant(
              of: swatch,
              matching: find.byIcon(Icons.check_rounded),
            ),
          );
          final paper = theme.cardTheme.color!;
          expect(
            _ratio(color, paper),
            greaterThanOrEqualTo(3),
            reason: '${accent.name} 色样与卡片',
          );
          expect(_ratio(check.color!, color), greaterThanOrEqualTo(3));
          expect(color, theme.colorScheme.primary);
          for (final label in [l.accentColor, l.typeDefault, l.motionHint]) {
            final text = tester.widget<RichText>(
              find.descendant(
                of: find.text(label),
                matching: find.byType(RichText),
              ),
            );
            expect(
              _ratio(text.text.style!.color!, paper),
              greaterThanOrEqualTo(4.5),
              reason: label,
            );
          }
        }
      });
    }
  }

  for (final system in [true, false]) {
    testWidgets('${system ? '系统' : '应用'}减少动画时显示页立即就位，换主题无过渡图层', (tester) async {
      final dispatcher = tester.platformDispatcher;
      addTearDown(dispatcher.clearAccessibilityFeaturesTestValue);
      addTearDown(dispatcher.clearPlatformBrightnessTestValue);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      dispatcher.platformBrightnessTestValue = Brightness.light;
      dispatcher.accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
        disableAnimations: system,
      );
      SharedPreferences.setMockInitialValues({
        'onboarded': true,
        'languageCode': 'zh',
        'display.reduced': !system,
      });
      await launchEmptyNotes(tester);
      await tapText(tester, '我的');
      expect(
        tester.widget<ThemeTransition>(find.byType(ThemeTransition)).reduced,
        isTrue,
      );
      await tester.tap(find.text('显示与动效'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));
      final details = find.byType(DisplayPage);
      expect(MediaQuery.disableAnimationsOf(tester.element(details)), isTrue);
      expect(tester.getTopLeft(details), Offset.zero);
      await tester.pumpAndSettle();
      dispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pump();
      expect(Theme.of(tester.element(details)).brightness, Brightness.dark);
      expect(
        find.byWidgetPredicate((w) => w is RawImage && w.opacity != null),
        findsNothing,
      );
      await tester.pumpAndSettle();
    });
  }
}
