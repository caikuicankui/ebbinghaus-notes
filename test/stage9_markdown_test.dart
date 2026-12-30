import 'dart:math' as math;

import 'package:ebbinghaus_notes/design/notes_theme.dart';
import 'package:ebbinghaus_notes/features/editor/note_preview.dart';
import 'package:ebbinghaus_notes/features/library/data/library_store.dart';
import 'package:ebbinghaus_notes/features/settings/display_page.dart';
import 'package:ebbinghaus_notes/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Vault extends Fake implements VaultStore {}

void main() {
  for (final brightness in Brightness.values) {
    for (final accent in Accent.values) {
      testWidgets(
        'Markdown 预览各类文字在笔记底色上清晰可读（${brightness.name} · ${accent.name}）',
        (tester) async {
          final theme = notesTheme(brightness, accent);
          final paper = theme.colorScheme.surface;
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(
                backgroundColor: paper,
                body: NotePreview(
                  vault: _Vault(),
                  body: '''
# 知识标题

普通正文 **加粗内容** [网页链接](https://example.org)

- 列表条目

| 表格标题 | 另一列 |
| --- | --- |
| 表格正文 | 数据 |

> 引用文字
''',
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          const samples = {
            '知识标题',
            '普通正文',
            '加粗内容',
            '网页链接',
            '列表条目',
            '表格标题',
            '表格正文',
            '引用文字',
          };
          final ratios = <String, double>{};
          // 直接检查渲染树中的文本及继承色，避免只验证应用色板而漏掉 Markdown 的默认样式。
          void collect(InlineSpan span, Color? inherited, Color background) {
            if (span is! TextSpan) return;
            final ink =
                span.style?.foreground?.color ?? span.style?.color ?? inherited;
            for (final sample in samples) {
              if (!(span.text?.contains(sample) ?? false)) continue;
              if (sample == '网页链接') expect(ink, theme.colorScheme.primary);
              final a = Color.alphaBlend(ink!, background).computeLuminance();
              final b = background.computeLuminance();
              ratios[sample] = (math.max(a, b) + .05) / (math.min(a, b) + .05);
            }
            for (final child in span.children ?? const <InlineSpan>[]) {
              collect(child, ink, background);
            }
          }

          for (final rich in tester.widgetList<RichText>(
            find.descendant(
              of: find.byType(NotePreview),
              matching: find.byType(RichText),
            ),
          )) {
            var background = paper;
            if (rich.text.toPlainText().contains('引用文字')) {
              final box = tester
                  .widgetList<DecoratedBox>(
                    find.ancestor(
                      of: find.byWidget(rich),
                      matching: find.byType(DecoratedBox),
                    ),
                  )
                  .map((widget) => widget.decoration)
                  .whereType<BoxDecoration>()
                  .firstWhere((d) => d.color != null);
              background = Color.alphaBlend(box.color!, paper);
            }
            collect(rich.text, null, background);
          }
          expect(ratios.keys, unorderedEquals(samples));
          expect(
            ratios.values,
            everyElement(greaterThanOrEqualTo(4.5)),
            reason: ratios.toString(),
          );
        },
      );
    }
  }
}
