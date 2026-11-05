import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/utils/open_media.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Renders a small, safe subset of Markdown as themed text — matching what the
/// web handbook editor supports:
///
/// * `#`, `##`, `###` headings
/// * `**bold**`, `*italic*`, `` `code` ``
/// * `-`/`*` unordered and `1.` ordered lists
/// * `[label](url)` links (opened via [openMediaUrl])
///
/// Anything else renders as plain text. It's intentionally lightweight (no
/// package dependency) — good enough for handbook articles, not a full CommonMark
/// parser.
class AppMarkdown extends StatefulWidget {
  const AppMarkdown(this.data, {super.key});

  final String data;

  @override
  State<AppMarkdown> createState() => _AppMarkdownState();
}

class _AppMarkdownState extends State<AppMarkdown> {
  // Link tap recognizers are long-lived per build; keep them so we can dispose
  // them (and rebuild fresh) instead of leaking one per rebuild.
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  Widget build(BuildContext context) {
    // Rebuilding regenerates every span, so drop the previous recognizers first.
    _disposeRecognizers();

    final text = context.appText;
    final colors = context.appColors;
    final bodyStyle = text.bodyLarge.copyWith(color: colors.textSecondary);
    final lines = widget.data.replaceAll('\r\n', '\n').split('\n');
    final blocks = <Widget>[];

    for (final raw in lines) {
      final line = raw.trimRight();
      final trimmed = line.trimLeft();

      if (trimmed.isEmpty) {
        blocks.add(const SizedBox(height: AppSpacing.md));
        continue;
      }
      if (trimmed.startsWith('### ')) {
        blocks.add(_paragraph(trimmed.substring(4), text.titleMedium));
        continue;
      }
      if (trimmed.startsWith('## ')) {
        blocks.add(_paragraph(trimmed.substring(3), text.titleLarge));
        continue;
      }
      if (trimmed.startsWith('# ')) {
        blocks.add(_paragraph(trimmed.substring(2), text.headlineMedium));
        continue;
      }

      final bullet = RegExp(r'^[-*]\s+(.*)$').firstMatch(trimmed);
      if (bullet != null) {
        blocks.add(_listItem('•', bullet.group(1)!, bodyStyle));
        continue;
      }
      final ordered = RegExp(r'^(\d+)\.\s+(.*)$').firstMatch(trimmed);
      if (ordered != null) {
        blocks.add(
          _listItem('${ordered.group(1)}.', ordered.group(2)!, bodyStyle),
        );
        continue;
      }

      blocks.add(_paragraph(line, bodyStyle));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < blocks.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.xs),
          blocks[i],
        ],
      ],
    );
  }

  Widget _paragraph(String source, TextStyle style) =>
      Text.rich(TextSpan(children: _inlineSpans(source, style)));

  Widget _listItem(String marker, String source, TextStyle style) => Padding(
    padding: const EdgeInsets.only(left: AppSpacing.xs),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(marker, style: style),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text.rich(TextSpan(children: _inlineSpans(source, style))),
        ),
      ],
    ),
  );

  /// Splits [source] into styled inline spans for bold/italic/code/link,
  /// leaving the rest as plain text.
  List<InlineSpan> _inlineSpans(String source, TextStyle base) {
    final colors = context.appColors;
    final pattern = RegExp(
      r'\*\*(?<bold>[^*]+)\*\*|\*(?<italic>[^*]+)\*|`(?<code>[^`]+)`|\[(?<linktext>[^\]]+)\]\((?<linkurl>[^)]+)\)',
    );

    final spans = <InlineSpan>[];
    var index = 0;
    for (final m in pattern.allMatches(source)) {
      if (m.start > index) {
        spans.add(
          TextSpan(text: source.substring(index, m.start), style: base),
        );
      }
      final bold = m.namedGroup('bold');
      final italic = m.namedGroup('italic');
      final code = m.namedGroup('code');
      final linkText = m.namedGroup('linktext');

      if (bold != null) {
        spans.add(
          TextSpan(
            text: bold,
            style: base.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      } else if (italic != null) {
        spans.add(
          TextSpan(
            text: italic,
            style: base.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      } else if (code != null) {
        spans.add(
          TextSpan(
            text: code,
            style: base.copyWith(
              fontFamily: 'monospace',
              backgroundColor: colors.surfaceVariant,
            ),
          ),
        );
      } else if (linkText != null) {
        final url = m.namedGroup('linkurl')!;
        final recognizer = TapGestureRecognizer()
          ..onTap = () => openMediaUrl(context, url);
        _recognizers.add(recognizer);
        spans.add(
          TextSpan(
            text: linkText,
            style: base.copyWith(
              color: colors.primary,
              decoration: TextDecoration.underline,
            ),
            recognizer: recognizer,
          ),
        );
      }
      index = m.end;
    }
    if (index < source.length) {
      spans.add(TextSpan(text: source.substring(index), style: base));
    }
    return spans;
  }
}
