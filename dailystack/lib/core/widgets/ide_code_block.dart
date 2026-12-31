import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

/// Bloc de code style IDE / Terminal sombre avec coloration syntaxique légère
/// et bouton de copie interactif.
class IdeCodeBlock extends StatefulWidget {
  final String code;
  final String? language;
  final EdgeInsetsGeometry margin;

  const IdeCodeBlock({
    super.key,
    required this.code,
    this.language,
    this.margin = const EdgeInsets.symmetric(vertical: AppSpacing.sm),
  });

  /// Détecte la langue d'un extrait de code si aucune étiquette explicite n'est fournie.
  static String inferLanguage(String rawCode, [String? explicitLanguage]) {
    if (explicitLanguage != null && explicitLanguage.trim().isNotEmpty) {
      return explicitLanguage.trim().toUpperCase();
    }
    final sample = rawCode.trim();
    if (sample.isEmpty) return 'CODE';

    if (RegExp(r'^(FROM|WORKDIR|ENTRYPOINT)\b', multiLine: true)
            .hasMatch(sample) &&
        RegExp(r'\b(RUN|COPY|EXPOSE|CMD)\b').hasMatch(sample)) {
      return 'DOCKERFILE';
    }
    if (RegExp(
      r'(@Transactional|@RestController|@Service|@Entity|public\s+class|public\s+record|private\s+final|System\.out)',
    ).hasMatch(sample)) {
      return 'JAVA';
    }
    if (RegExp(
      r'\b(SELECT|INSERT\s+INTO|UPDATE\s+\w+\s+SET|CREATE\s+(UNIQUE\s+)?INDEX|CREATE\s+TABLE|EXPLAIN\s+ANALYZE)\b',
      caseSensitive: false,
    ).hasMatch(sample)) {
      return 'SQL';
    }
    if (RegExp(
      r'^(apiVersion:|kind:|services:|replicas:|livenessProbe:|readinessProbe:|spring:)',
      multiLine: true,
    ).hasMatch(sample)) {
      return 'YAML';
    }
    if ((sample.startsWith('{') && sample.endsWith('}')) ||
        (sample.startsWith('[') &&
            sample.endsWith(']') &&
            sample.contains('":'))) {
      return 'JSON';
    }
    if (RegExp(
      r'(^#!/bin/|\b(kubectl|docker|curl|git|mvn|chmod|systemctl|grep|awk)\b)',
      multiLine: true,
    ).hasMatch(sample)) {
      return 'BASH';
    }
    if (RegExp(r'^(GET|POST|PUT|PATCH|DELETE)\s+/\S*\s*HTTP', multiLine: true)
        .hasMatch(sample)) {
      return 'HTTP';
    }
    return 'CODE';
  }

  /// Extrait le code propre et la langue éventuelle si `raw` contient des balises ```lang.
  static (String cleanCode, String? fenceLang) stripOuterFence(String raw) {
    final trimmed = raw.trimRight();
    if (!trimmed.trimLeft().startsWith('```')) {
      return (trimmed, null);
    }
    final lines = trimmed.trimLeft().split('\n');
    if (lines.length < 2) return (trimmed, null);
    final firstLine = lines.first.trim();
    final lang = firstLine.substring(3).trim();
    final bodyLines = lines.sublist(1);
    if (bodyLines.isNotEmpty && bodyLines.last.trim() == '```') {
      bodyLines.removeLast();
    }
    return (
      bodyLines.join('\n').trimRight(),
      lang.isEmpty ? null : lang,
    );
  }

  @override
  State<IdeCodeBlock> createState() => _IdeCodeBlockState();
}

class _IdeCodeBlockState extends State<IdeCodeBlock> {
  static final RegExp _tokenRegex = RegExp(
    r'(?<comment>//[^\n]*|#[^\n]*)'
    r'|(?<string>"(?:\\.|[^"\\])*"|'
    r"'(?:\\.|[^'\\])*')"
    r'|(?<annotation>@[A-Za-z_][A-Za-z0-9_]*)'
    r'|(?<keyword>\b(?:public|private|protected|class|interface|record|enum|extends|implements|return|if|else|for|while|switch|case|try|catch|finally|throw|throws|new|void|static|final|synchronized|volatile|async|await|import|package|var|val|const|true|false|null|boolean|int|long|double|String|List|Map|Optional|SELECT|FROM|WHERE|AND|OR|NOT|IN|IS|NULL|JOIN|LEFT|RIGHT|INNER|ON|GROUP|BY|ORDER|ASC|DESC|LIMIT|OFFSET|INSERT|INTO|VALUES|UPDATE|SET|DELETE|CREATE|ALTER|DROP|TABLE|UNIQUE|INDEX|CONCURRENTLY|EXPLAIN|ANALYZE|BEGIN|COMMIT|ROLLBACK|PRIMARY|KEY|FOREIGN|REFERENCES|RUN|COPY|ADD|WORKDIR|EXPOSE|ENTRYPOINT|CMD|ENV|ARG|USER|HEALTHCHECK|AS|apiVersion|kind|metadata|spec|replicas|containers|ports|livenessProbe|readinessProbe|startupProbe|resources|limits|requests|services|image|volumes|environment|depends_on)\b)'
    r'|(?<number>\b\d+(?:\.\d+)?\b)',
    multiLine: true,
  );

  Timer? _resetTimer;
  bool _copied = false;

  @override
  void dispose() {
    _resetTimer?.cancel();
    super.dispose();
  }

  void _copyCode(String cleanCode) {
    Clipboard.setData(ClipboardData(text: cleanCode));
    HapticFeedback.lightImpact();
    _resetTimer?.cancel();
    setState(() => _copied = true);
    _resetTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() => _copied = false);
      }
    });
  }

  List<TextSpan> _highlightCode(
    String source,
    TextStyle baseStyle,
    AppThemeTokens tokens,
  ) {
    final spans = <TextSpan>[];
    var cursor = 0;

    for (final match in _tokenRegex.allMatches(source)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: source.substring(cursor, match.start)));
      }
      final token = match.group(0)!;
      if (match.namedGroup('comment') != null) {
        spans.add(
          TextSpan(
            text: token,
            style: baseStyle.copyWith(
              color: tokens.codeComment,
              fontStyle: FontStyle.italic,
            ),
          ),
        );
      } else if (match.namedGroup('string') != null) {
        spans.add(
          TextSpan(
            text: token,
            style: baseStyle.copyWith(color: tokens.codeString),
          ),
        );
      } else if (match.namedGroup('annotation') != null) {
        spans.add(
          TextSpan(
            text: token,
            style: baseStyle.copyWith(
              color: tokens.codeAnnotation,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      } else if (match.namedGroup('keyword') != null) {
        spans.add(
          TextSpan(
            text: token,
            style: baseStyle.copyWith(
              color: tokens.codeKeyword,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      } else if (match.namedGroup('number') != null) {
        spans.add(
          TextSpan(
            text: token,
            style: baseStyle.copyWith(color: tokens.codeNumber),
          ),
        );
      } else {
        spans.add(TextSpan(text: token));
      }
      cursor = match.end;
    }

    if (cursor < source.length) {
      spans.add(TextSpan(text: source.substring(cursor)));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final (cleanCode, fenceLang) = IdeCodeBlock.stripOuterFence(widget.code);
    if (cleanCode.isEmpty) return const SizedBox.shrink();

    final tokens = context.tokens;
    final langBadge = IdeCodeBlock.inferLanguage(
      cleanCode,
      widget.language ?? fenceLang,
    );

    final isNarrow = MediaQuery.sizeOf(context).width < 440;
    final monoStyle = GoogleFonts.jetBrainsMono(
      fontSize: isNarrow ? 12.2 : 13.0,
      height: 1.55,
      color: tokens.codeText,
    );

    final firstLine = cleanCode.split('\n').first.trim().toUpperCase();
    final isBadCode = firstLine.startsWith('// MAUVAIS') ||
        firstLine.startsWith('// ❌') ||
        firstLine.startsWith('-- MAUVAIS') ||
        firstLine.startsWith('# MAUVAIS');
    final isGoodCode = firstLine.startsWith('// BON') ||
        firstLine.startsWith('// ✅') ||
        firstLine.startsWith('-- BON') ||
        firstLine.startsWith('# BON');
    final Color borderColor = isBadCode
        ? tokens.error.withValues(alpha: 0.45)
        : isGoodCode
            ? tokens.success.withValues(alpha: 0.45)
            : tokens.codeBorder;

    return Container(
      width: double.infinity,
      margin: widget.margin,
      decoration: BoxDecoration(
        color: tokens.codeBackground,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: borderColor, width: (isBadCode || isGoodCode) ? 1.3 : 1.0),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.10),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: tokens.codeHeader,
              border: Border(
                bottom: BorderSide(color: tokens.codeBorder),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _MacDot(color: tokens.error),
                          const SizedBox(width: 6),
                          _MacDot(color: tokens.warning),
                          const SizedBox(width: 6),
                          _MacDot(color: tokens.success),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.codeLangAccent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: tokens.codeLangAccent.withValues(alpha: 0.30),
                          ),
                        ),
                        child: Text(
                          langBadge,
                          style: GoogleFonts.jetBrainsMono(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: tokens.codeLangAccent,
                          ),
                        ),
                      ),
                      if (isBadCode || isGoodCode)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: (isBadCode ? tokens.error : tokens.success)
                                .withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isBadCode ? '✗ À ÉVITER' : '✓ BONNE PRATIQUE',
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                              color: isBadCode
                                  ? const Color(0xFFFCA5A5)
                                  : const Color(0xFF6EE7B7),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => _copyCode(cleanCode),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 38),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _copied
                                  ? Icons.check_rounded
                                  : Icons.copy_rounded,
                              size: 14,
                              color:
                                  _copied ? tokens.success : tokens.codeMuted,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              _copied ? 'Copié ✓' : 'Copier',
                              style: context.text.labelSmall?.copyWith(
                                color:
                                    _copied ? tokens.success : tokens.codeMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.all(isNarrow ? 12.0 : AppSpacing.md),
            child: SelectableText.rich(
              TextSpan(
                style: monoStyle,
                children: _highlightCode(cleanCode, monoStyle, tokens),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MacDot extends StatelessWidget {
  final Color color;
  const _MacDot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 9,
      height: 9,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.78),
        shape: BoxShape.circle,
      ),
    );
  }
}
