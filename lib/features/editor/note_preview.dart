import 'dart:io';

import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:just_audio/just_audio.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';
import 'package:re_highlight/re_highlight.dart';
import 'package:re_highlight/languages/dart.dart';
import 'package:re_highlight/languages/python.dart';
import 'package:re_highlight/languages/javascript.dart';
import 'package:re_highlight/styles/a11y-dark.dart';
import 'package:re_highlight/styles/a11y-light.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/app_localizations.dart';
import '../library/data/library_store.dart' as data;

Uri? externalWebLink(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
          {'http', 'https'}.contains(uri.scheme) &&
          uri.host.isNotEmpty &&
          uri.userInfo.isEmpty
      ? uri
      : null;
}

class NotePreview extends StatelessWidget {
  const NotePreview({super.key, required this.vault, required this.body});
  final data.VaultStore vault;
  final String body;
  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return MarkdownBody(
      data: body,
      styleSheet: _previewStyle(theme),
      extensionSet: md.ExtensionSet.gitHubFlavored,
      inlineSyntaxes: [_Formula()],
      builders: {'formula': _FormulaBuilder()},
      syntaxHighlighter: _Highlighter(theme.brightness == Brightness.dark),
      imageBuilder: (uri, _, alt) {
        if (uri.scheme != 'attachment') {
          return Text(
            alt?.isNotEmpty == true
                ? '$alt · ${t.editorBlocked}'
                : t.editorBlocked,
          );
        }
        return _Media(
          key: ValueKey((vault.id, uri.path)),
          vault: vault,
          id: uri.path,
        );
      },
      onTapLink: (_, href, _) async {
        final uri = externalWebLink(href ?? '');
        if (uri == null) return;
        try {
          if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
            return;
          }
        } catch (_) {}
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(t.editorFailure)));
        }
      },
    );
  }
}

// Markdown 组件使用 Flutter 内置 Material 主题，无法自动读取应用的
// material_ui 主题。显式传入当前页面的排版和颜色，避免暗色背景配上深色文字。
MarkdownStyleSheet _previewStyle(ThemeData theme) {
  final text = theme.textTheme;
  final colors = theme.colorScheme;
  final paragraph = text.bodyMedium!;
  final block = colors.surfaceContainerHigh;
  return MarkdownStyleSheet(
    p: paragraph,
    h1: text.headlineSmall,
    h2: text.titleLarge,
    h3: text.titleMedium,
    h4: text.bodyLarge,
    h5: text.bodyLarge,
    h6: text.bodyLarge,
    a: TextStyle(color: colors.primary, decoration: TextDecoration.underline),
    listBullet: paragraph,
    checkbox: paragraph.copyWith(color: colors.primary),
    img: paragraph,
    tableHead: paragraph.copyWith(fontWeight: FontWeight.w600),
    tableBody: paragraph,
    tableBorder: TableBorder.all(color: colors.outlineVariant),
    blockquote: paragraph,
    blockquoteDecoration: BoxDecoration(
      color: block,
      border: Border(left: BorderSide(color: colors.primary, width: 3)),
    ),
    code: paragraph.copyWith(fontFamily: 'monospace', backgroundColor: block),
    codeblockDecoration: BoxDecoration(
      color: block,
      borderRadius: BorderRadius.circular(6),
    ),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(top: BorderSide(color: colors.outlineVariant)),
    ),
  );
}

class _Formula extends md.InlineSyntax {
  _Formula() : super(r'\$\$([\s\S]+?)\$\$|\$([^\n$]+?)\$');
  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final el = md.Element.text('formula', match[1] ?? match[2]!);
    el.attributes['display'] = (match[1] != null).toString();
    parser.addNode(el);
    return true;
  }
}

class _FormulaBuilder extends MarkdownElementBuilder {
  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Math.tex(
      element.textContent,
      mathStyle: element.attributes['display'] == 'true'
          ? MathStyle.display
          : MathStyle.text,
      textStyle: parentStyle,
      onErrorFallback: (_) => Text(element.textContent),
    ),
  );
}

class _Highlighter extends SyntaxHighlighter {
  _Highlighter(this.dark);
  final bool dark;
  static final parser = Highlight()
    ..registerLanguages({
      'dart': langDart,
      'python': langPython,
      'javascript': langJavascript,
    });
  @override
  TextSpan format(String source) {
    final style = const TextStyle(fontFamily: 'monospace');
    if (source.length > 16000) return TextSpan(text: source, style: style);
    final renderer = TextSpanRenderer(
      style,
      dark ? a11YDarkTheme : a11YLightTheme,
    );
    parser.highlightAuto(source).render(renderer);
    return renderer.span ?? TextSpan(text: source, style: style);
  }
}

class _Media extends StatefulWidget {
  const _Media({super.key, required this.vault, required this.id});
  final data.VaultStore vault;
  final String id;
  @override
  State<_Media> createState() => _MediaState();
}

class _MediaState extends State<_Media> {
  late final file = widget.vault.attachment(widget.id);
  AudioPlayer? player;
  bool loading = false;
  @override
  void dispose() {
    player?.dispose();
    super.dispose();
  }

  Future<void> toggle(String path) async {
    if (loading) return;
    loading = true;
    try {
      final audio = player ??= AudioPlayer();
      if (audio.audioSource == null) await audio.setFilePath(path);
      if (!mounted) return;
      if (audio.playing) {
        await audio.pause();
      } else {
        if (audio.processingState == ProcessingState.completed) {
          await audio.seek(Duration.zero);
        }
        loading = false;
        await audio.play();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.editorMediaUnavailable),
          ),
        );
      }
    } finally {
      loading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;
    return FutureBuilder<data.Row?>(
      future: file,
      builder: (_, s) {
        final attachment = s.data;
        if (attachment == null) return Text(t.editorMediaUnavailable);
        final path = attachment['path'] as String;
        if ((attachment['mime'] as String).startsWith('audio/')) {
          return TextButton.icon(
            onPressed: () => toggle(path),
            icon: const Icon(Icons.audiotrack),
            label: Text('${t.editorAudio} · ${attachment['name']}'),
          );
        }
        return Image.file(
          File(path),
          cacheWidth: 1024,
          fit: BoxFit.contain,
          semanticLabel: attachment['name'],
          errorBuilder: (_, _, _) => Text(t.editorMediaUnavailable),
        );
      },
    );
  }
}
