import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

/// Nettoie les séquences échappées, entités HTML et backticks orphelins
/// sans jamais laisser de syntaxe brute visible.
String sanitizeInlineMarkdown(String raw) {
  if (raw.isEmpty) return raw;
  var s = raw
      .replaceAll(r'\r\n', '\n')
      .replaceAll(r'\n', '\n')
      .replaceAll(r'\t', '  ')
      .replaceAll(r'\"', '"')
      .replaceAll(r'\$', r'$')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(r'\times', '×')
      .replaceAll(r'\le', '≤')
      .replaceAll(r'\ge', '≥')
      .replaceAll(r'\neq', '≠')
      .replaceAll(r'\to', '→')
      .trim();

  // Supprime un éventuel backtick orphelin (nombre impair de `).
  var btCount = 0;
  for (var i = 0; i < s.length; i++) {
    if (s.codeUnitAt(i) == 96) btCount++;
  }
  if (btCount.isOdd) {
    final lastIdx = s.lastIndexOf('`');
    if (lastIdx >= 0) {
      s = s.substring(0, lastIdx) + s.substring(lastIdx + 1);
    }
  }
  return s.trim();
}

/// Convertit un texte Markdown court en texte brut propre (sans `` ` `` ni `**`).
String stripMarkdownToPlain(String raw) {
  final cleaned = sanitizeInlineMarkdown(raw);
  return cleaned
      .replaceAll('`', '')
      .replaceAll('**', '')
      .replaceAllMapped(RegExp(r'\*([^*]+)\*'), (m) => m.group(1) ?? '')
      .replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]+\)'), (m) => m.group(1) ?? '')
      .trim();
}

/// Affiche un texte avec mise en forme inline propre :
/// - `` `code` `` -> pilule monospace lisible (aucun backtick visible)
/// - `**gras**` -> gras
/// - `*italique*` -> italique
/// - `softWrap: true` sans jamais déborder horizontalement.
class InlineRichText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final TextAlign textAlign;
  final int? maxLines;
  final TextOverflow overflow;

  const InlineRichText({
    super.key,
    required this.text,
    this.style,
    this.textAlign = TextAlign.start,
    this.maxLines,
    this.overflow = TextOverflow.clip,
  });

  static final RegExp _tokenRegex = RegExp(
    r'`([^`]+)`|\*\*([^*]+)\*\*|\*([^*]+)\*|\[([^\]]+)\]\([^)]+\)',
  );

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final baseStyle = (style ?? context.text.bodyMedium ?? const TextStyle())
        .copyWith(color: style?.color ?? tokens.textPrimary);
    final cleaned = sanitizeInlineMarkdown(text);

    if (cleaned.isEmpty) {
      return const SizedBox.shrink();
    }

    final codeBg = tokens.surfaceAlt;
    final codeBorder = tokens.border;
    final codeFontSize = ((baseStyle.fontSize ?? 14.5) * 0.88).clamp(11.5, 16.0);
    final codeTextStyle = GoogleFonts.jetBrainsMono(
      fontSize: codeFontSize,
      fontWeight: FontWeight.w600,
      color: tokens.brandBright,
      height: baseStyle.height ?? 1.35,
    );

    final spans = <InlineSpan>[];
    var cursor = 0;

    for (final match in _tokenRegex.allMatches(cleaned)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: cleaned.substring(cursor, match.start)));
      }
      if (match.group(1) != null) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: codeBg,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: codeBorder, width: 0.8),
              ),
              child: Text(
                match.group(1)!,
                style: codeTextStyle,
              ),
            ),
          ),
        );
      } else if (match.group(2) != null) {
        spans.add(
          TextSpan(
            text: match.group(2),
            style: baseStyle.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      } else if (match.group(3) != null) {
        spans.add(
          TextSpan(
            text: match.group(3),
            style: baseStyle.copyWith(fontStyle: FontStyle.italic),
          ),
        );
      } else if (match.group(4) != null) {
        spans.add(TextSpan(text: match.group(4)));
      }
      cursor = match.end;
    }

    if (cursor < cleaned.length) {
      spans.add(TextSpan(text: cleaned.substring(cursor)));
    }

    return Text.rich(
      TextSpan(style: baseStyle, children: spans),
      textAlign: textAlign,
      softWrap: true,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}
