import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import 'inline_rich_text.dart';

/// Affiche du contenu Markdown avec gestion responsive des tableaux :
/// - Jusqu'à 3 colonnes : vrai tableau ajusté à la largeur disponible avec retour à la ligne.
/// - À partir de 4 colonnes : cartes empilées sur écran étroit (1re colonne en titre gras,
///   suivie des paires « En-tête : valeur »), ou vrai tableau sur écran large.
class ResponsiveMarkdownBody extends StatelessWidget {
  final String data;
  final MarkdownStyleSheet styleSheet;
  final Map<String, MarkdownElementBuilder> builders;
  final bool selectable;
  final Color? accentColor;

  /// Largeur minimale souhaitée par colonne pour afficher un tableau à >= 4 colonnes.
  static const double minWidthPerColumnForWideTable = 95.0;

  const ResponsiveMarkdownBody({
    super.key,
    required this.data,
    required this.styleSheet,
    this.builders = const {},
    this.selectable = false,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveBuilders = <String, MarkdownElementBuilder>{
      'code': InlineCodeMarkdownBuilder(context),
      ...builders,
    };
    final segments = _splitMarkdownAndTables(data);
    if (segments.length <= 1 && (segments.isEmpty || !segments.first.isTable)) {
      return MarkdownBody(
        data: data,
        selectable: selectable,
        styleSheet: styleSheet,
        builders: effectiveBuilders,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < segments.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          if (segments[i].isTable && segments[i].table != null)
            _ResponsiveTableView(
              table: segments[i].table!,
              styleSheet: styleSheet,
              accentColor: accentColor,
            )
          else
            MarkdownBody(
              data: segments[i].text,
              selectable: selectable,
              styleSheet: styleSheet,
              builders: effectiveBuilders,
            ),
        ],
      ],
    );
  }
}

class _ParsedMarkdownTable {
  final List<String> headers;
  final List<List<String>> rows;

  const _ParsedMarkdownTable({
    required this.headers,
    required this.rows,
  });
}

class _MarkdownSegment {
  final bool isTable;
  final String text;
  final _ParsedMarkdownTable? table;

  const _MarkdownSegment({
    required this.isTable,
    required this.text,
    this.table,
  });
}

final RegExp _gfmSeparatorRegex = RegExp(
  r'^\|?(?:\s*:?-{2,}:?\s*\|)+\s*(?::?-{2,}:?\s*\|?)?$',
);

List<_MarkdownSegment> _splitMarkdownAndTables(String content) {
  final lines = content.split('\n');
  final segments = <_MarkdownSegment>[];
  final buffer = <String>[];
  var inFence = false;
  var inTable = false;

  void flush() {
    final text = buffer.join('\n').trim();
    buffer.clear();
    if (text.isEmpty) return;

    if (inTable) {
      final parsed = _tryParseGfmTable(text);
      if (parsed != null) {
        segments.add(_MarkdownSegment(isTable: true, text: text, table: parsed));
        return;
      }
    }
    segments.add(_MarkdownSegment(isTable: false, text: text));
  }

  for (final line in lines) {
    final trimmed = line.trim();
    if (trimmed.startsWith('```')) {
      if (inTable) {
        flush();
        inTable = false;
      }
      inFence = !inFence;
      buffer.add(line);
      continue;
    }

    if (!inFence) {
      final looksLikeTableLine = trimmed.startsWith('|') && trimmed.contains('|');
      if (looksLikeTableLine && !inTable) {
        flush();
        inTable = true;
      } else if (!looksLikeTableLine && inTable) {
        flush();
        inTable = false;
      }
    }
    buffer.add(line);
  }
  flush();
  return segments;
}

_ParsedMarkdownTable? _tryParseGfmTable(String raw) {
  final lines = raw
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
  if (lines.length < 2) return null;
  if (!_gfmSeparatorRegex.hasMatch(lines[1])) return null;

  final headers = _splitRowCells(lines[0]);
  if (headers.isEmpty) return null;

  final rows = <List<String>>[];
  for (var i = 2; i < lines.length; i++) {
    final cells = _splitRowCells(lines[i]);
    if (cells.isEmpty) continue;
    final normalized = List<String>.generate(
      headers.length,
      (idx) => idx < cells.length ? cells[idx] : '',
    );
    rows.add(normalized);
  }

  return _ParsedMarkdownTable(headers: headers, rows: rows);
}

List<String> _splitRowCells(String line) {
  var work = line.trim();
  if (work.startsWith('|')) {
    work = work.substring(1);
  }
  if (work.endsWith('|') && !work.endsWith(r'\|')) {
    work = work.substring(0, work.length - 1);
  }

  final cells = <String>[];
  final current = StringBuffer();
  for (var i = 0; i < work.length; i++) {
    final ch = work[i];
    if (ch == r'\' && i + 1 < work.length && work[i + 1] == '|') {
      current.write('|');
      i++;
      continue;
    }
    if (ch == '|') {
      cells.add(current.toString().trim());
      current.clear();
      continue;
    }
    current.write(ch);
  }
  cells.add(current.toString().trim());
  return cells;
}

class _ResponsiveTableView extends StatelessWidget {
  final _ParsedMarkdownTable table;
  final MarkdownStyleSheet styleSheet;
  final Color? accentColor;

  const _ResponsiveTableView({
    required this.table,
    required this.styleSheet,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = Theme.of(context).extension<AppThemeTokens>();
    final colorScheme = Theme.of(context).colorScheme;

    final primaryColor = accentColor ?? tokens?.brand ?? colorScheme.primary;
    final surfaceColor = tokens?.surface ?? colorScheme.surface;
    final surfaceAltColor = tokens?.surfaceAlt ?? colorScheme.surfaceContainerLow;
    final borderColor = tokens?.border ?? colorScheme.outlineVariant;
    final textPrimaryColor = tokens?.textPrimary ?? colorScheme.onSurface;
    final textBodyColor = tokens?.textBody ?? colorScheme.onSurface;
    final textMutedColor = tokens?.textMuted ?? colorScheme.onSurfaceVariant;

    final baseHeadStyle = (styleSheet.tableHead ??
            Theme.of(context).textTheme.labelLarge ??
            const TextStyle(fontSize: 13))
        .copyWith(
      fontWeight: FontWeight.w700,
      color: textPrimaryColor,
      height: 1.35,
    );
    final baseBodyStyle = (styleSheet.tableBody ??
            Theme.of(context).textTheme.bodyMedium ??
            const TextStyle(fontSize: 14))
        .copyWith(
      color: textBodyColor,
      height: 1.45,
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inlineCodeStyle = GoogleFonts.jetBrainsMono(
      fontWeight: FontWeight.w600,
      fontSize: ((baseBodyStyle.fontSize ?? 14) * 0.88).clamp(11.5, 15.0),
      color: isDark ? (tokens?.brandBright ?? colorScheme.primary) : (tokens?.brandDark ?? colorScheme.primary),
      backgroundColor: isDark ? surfaceAltColor : (tokens?.brandSoft ?? surfaceAltColor),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final colCount = table.headers.length;
        final useCards = colCount >= 4 &&
            availableWidth <
                colCount * ResponsiveMarkdownBody.minWidthPerColumnForWideTable;

        if (useCards) {
          return _buildStackedCards(
            primaryColor: primaryColor,
            surfaceColor: surfaceColor,
            surfaceAltColor: surfaceAltColor,
            borderColor: borderColor,
            textPrimaryColor: textPrimaryColor,
            textMutedColor: textMutedColor,
            baseHeadStyle: baseHeadStyle,
            baseBodyStyle: baseBodyStyle,
            inlineCodeStyle: inlineCodeStyle,
          );
        }

        return _buildFitTable(
          primaryColor: primaryColor,
          surfaceColor: surfaceColor,
          surfaceAltColor: surfaceAltColor,
          borderColor: borderColor,
          baseHeadStyle: baseHeadStyle,
          baseBodyStyle: baseBodyStyle,
          inlineCodeStyle: inlineCodeStyle,
        );
      },
    );
  }

  Widget _buildFitTable({
    required Color primaryColor,
    required Color surfaceColor,
    required Color surfaceAltColor,
    required Color borderColor,
    required TextStyle baseHeadStyle,
    required TextStyle baseBodyStyle,
    required TextStyle inlineCodeStyle,
  }) {
    final headerTint = primaryColor.withValues(alpha: 0.08);
    final zebraTint = surfaceAltColor.withValues(alpha: 0.45);
    final innerBorder = BorderSide(
      color: borderColor.withValues(alpha: 0.75),
      width: 1,
    );

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.sm - 1),
        child: Table(
          defaultColumnWidth: const FlexColumnWidth(),
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          border: TableBorder(
            horizontalInside: innerBorder,
            verticalInside: innerBorder,
          ),
          children: [
            TableRow(
              decoration: BoxDecoration(color: headerTint),
              children: [
                for (final header in table.headers)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    child: _InlineMarkdownText(
                      text: header,
                      baseStyle: baseHeadStyle,
                      codeStyle: inlineCodeStyle,
                    ),
                  ),
              ],
            ),
            for (var r = 0; r < table.rows.length; r++)
              TableRow(
                decoration: BoxDecoration(
                  color: r.isOdd ? zebraTint : Colors.transparent,
                ),
                children: [
                  for (final cell in table.rows[r])
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      child: _InlineMarkdownText(
                        text: cell,
                        baseStyle: baseBodyStyle,
                        codeStyle: inlineCodeStyle,
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStackedCards({
    required Color primaryColor,
    required Color surfaceColor,
    required Color surfaceAltColor,
    required Color borderColor,
    required Color textPrimaryColor,
    required Color textMutedColor,
    required TextStyle baseHeadStyle,
    required TextStyle baseBodyStyle,
    required TextStyle inlineCodeStyle,
  }) {
    if (table.rows.isEmpty) {
      return const SizedBox.shrink();
    }

    final headerTint = primaryColor.withValues(alpha: 0.08);
    final labelStyle = baseHeadStyle.copyWith(
      fontSize: (baseBodyStyle.fontSize ?? 14) - 1,
      color: textMutedColor,
    );
    final titleStyle = baseHeadStyle.copyWith(
      fontSize: (baseBodyStyle.fontSize ?? 14) + 0.5,
      color: textPrimaryColor,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var r = 0; r < table.rows.length; r++) ...[
          if (r > 0) const SizedBox(height: AppSpacing.sm),
          Container(
            decoration: BoxDecoration(
              color: r.isOdd
                  ? surfaceAltColor.withValues(alpha: 0.35)
                  : surfaceColor,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: headerTint,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(AppRadius.sm - 1),
                    ),
                    border: Border(
                      bottom: BorderSide(
                        color: borderColor.withValues(alpha: 0.75),
                        width: 1,
                      ),
                    ),
                  ),
                  child: _InlineMarkdownText(
                    text: table.rows[r][0],
                    baseStyle: titleStyle,
                    codeStyle: inlineCodeStyle,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var c = 1; c < table.headers.length; c++) ...[
                        if (c > 1) const SizedBox(height: 6),
                        _InlineMarkdownKeyValue(
                          header: table.headers[c],
                          value: table.rows[r][c],
                          labelStyle: labelStyle,
                          valueStyle: baseBodyStyle,
                          codeStyle: inlineCodeStyle,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _InlineMarkdownKeyValue extends StatelessWidget {
  final String header;
  final String value;
  final TextStyle labelStyle;
  final TextStyle valueStyle;
  final TextStyle codeStyle;

  const _InlineMarkdownKeyValue({
    required this.header,
    required this.value,
    required this.labelStyle,
    required this.valueStyle,
    required this.codeStyle,
  });

  @override
  Widget build(BuildContext context) {
    final cleanHeader = _stripInlineMarkers(header);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$cleanHeader : ', style: labelStyle),
          ..._parseInlineMarkdownSpans(
            value.replaceAll('<br>', '\n').replaceAll('<br/>', '\n'),
            baseStyle: valueStyle,
            codeStyle: codeStyle,
          ),
        ],
      ),
      softWrap: true,
    );
  }
}

class _InlineMarkdownText extends StatelessWidget {
  final String text;
  final TextStyle baseStyle;
  final TextStyle codeStyle;

  const _InlineMarkdownText({
    required this.text,
    required this.baseStyle,
    required this.codeStyle,
  });

  @override
  Widget build(BuildContext context) {
    final normalized = text.replaceAll('<br>', '\n').replaceAll('<br/>', '\n');
    return Text.rich(
      TextSpan(
        children: _parseInlineMarkdownSpans(
          normalized,
          baseStyle: baseStyle,
          codeStyle: codeStyle,
        ),
      ),
      softWrap: true,
    );
  }
}

String _stripInlineMarkers(String raw) {
  return raw
      .replaceAll('**', '')
      .replaceAll('`', '')
      .replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]+\)'), (m) => m.group(1) ?? '')
      .trim();
}

final RegExp _inlineTokenRegex = RegExp(
  r'`([^`]+)`|\*\*([^*]+)\*\*|\*([^*]+)\*|\[([^\]]+)\]\([^)]+\)',
);

List<InlineSpan> _parseInlineMarkdownSpans(
  String text, {
  required TextStyle baseStyle,
  required TextStyle codeStyle,
}) {
  if (text.isEmpty) {
    return [TextSpan(text: '', style: baseStyle)];
  }
  final spans = <InlineSpan>[];
  var cursor = 0;

  for (final match in _inlineTokenRegex.allMatches(text)) {
    if (match.start > cursor) {
      spans.add(
        TextSpan(text: text.substring(cursor, match.start), style: baseStyle),
      );
    }

    if (match.group(1) != null) {
      spans.add(TextSpan(text: match.group(1), style: codeStyle));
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
      spans.add(TextSpan(text: match.group(4), style: baseStyle));
    }
    cursor = match.end;
  }

  if (cursor < text.length) {
    spans.add(TextSpan(text: text.substring(cursor), style: baseStyle));
  }

  return spans;
}
