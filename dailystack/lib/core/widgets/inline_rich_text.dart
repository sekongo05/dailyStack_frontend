import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:google_fonts/google_fonts.dart';
// ignore: depend_on_referenced_packages
import 'package:markdown/markdown.dart' as md;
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

/// Nettoie les prérequis pour ne jamais afficher de code interne (`BE-3-11`, `DO-1-02`).
String cleanHumanPrerequisites(String? raw) {
  if (raw == null) return '';
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.toLowerCase() == 'aucun') return '';
  final parts = trimmed
      .split(RegExp(r'\s*[,;]\s*'))
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty && !RegExp(r'^(?:BE|DO)-\d+-\d+$', caseSensitive: false).hasMatch(p))
      .toList();
  return parts.join(' · ');
}

/// Pilule de code inline uniforme (JetBrains Mono sur fond doux arrondi).
class InlineCodePill extends StatelessWidget {
  final String code;
  final double fontSize;
  final double? lineHeight;

  const InlineCodePill({
    super.key,
    required this.code,
    this.fontSize = 13.0,
    this.lineHeight,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 1.5),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: isDark ? tokens.surfaceAlt : tokens.brandSoft,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: tokens.brand.withValues(alpha: isDark ? 0.30 : 0.20),
          width: 0.8,
        ),
      ),
      child: Text(
        code,
        style: GoogleFonts.jetBrainsMono(
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          color: isDark ? tokens.brandBright : tokens.brandDark,
          height: lineHeight ?? 1.35,
        ),
      ),
    );
  }
}

/// Builder `flutter_markdown` pour afficher les balises `<code>` inline
/// comme des pilules arrondies (sans affecter les blocs `<pre><code>`).
class InlineCodeMarkdownBuilder extends MarkdownElementBuilder {
  final BuildContext context;
  final double fontSize;
  bool _insidePre = false;

  InlineCodeMarkdownBuilder(this.context, {this.fontSize = 13.2});

  @override
  void visitElementBefore(md.Element element) {
    if (element.tag == 'pre') {
      _insidePre = true;
    }
  }

  @override
  Widget? visitElementAfter(md.Element element, TextStyle? preferredStyle) {
    if (element.tag == 'pre') {
      _insidePre = false;
      return null;
    }
    if (_insidePre || element.tag != 'code') return null;
    final text = element.textContent;
    if (text.contains('\n')) return null;

    final tokens = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final size = ((preferredStyle?.fontSize ?? fontSize) * 0.88).clamp(11.5, 16.0);

    return RichText(
      text: WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
          decoration: BoxDecoration(
            color: isDark ? tokens.surfaceAlt : tokens.brandSoft,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: tokens.brand.withValues(alpha: isDark ? 0.30 : 0.20),
              width: 0.8,
            ),
          ),
          child: Text(
            text,
            style: GoogleFonts.jetBrainsMono(
              fontSize: size,
              fontWeight: FontWeight.w600,
              color: isDark ? tokens.brandBright : tokens.brandDark,
              height: 1.35,
            ),
          ),
        ),
      ),
    );
  }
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

    final codeFontSize = ((baseStyle.fontSize ?? 14.8) * 0.88).clamp(11.5, 16.0);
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
            child: InlineCodePill(
              code: match.group(1)!,
              fontSize: codeFontSize,
              lineHeight: baseStyle.height,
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
