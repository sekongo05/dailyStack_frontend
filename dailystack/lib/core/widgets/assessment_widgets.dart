import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../theme/app_theme.dart';
import 'ide_code_block.dart';
import 'inline_rich_text.dart';
import 'responsive_markdown_body.dart';

/// En-tête unifié pour Quiz, Examen de chapitre et Test Global.
class AssessmentProgressHeader extends StatelessWidget {
  final int currentIndex;
  final int totalCount;
  final String badgeLabel;
  final Color? accentColor;

  const AssessmentProgressHeader({
    super.key,
    required this.currentIndex,
    required this.totalCount,
    required this.badgeLabel,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final accent = accentColor ?? tokens.brand;
    final safeTotal = totalCount > 0 ? totalCount : 1;
    final ratio = ((currentIndex + 1) / safeTotal).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.sm + 2,
      ),
      decoration: BoxDecoration(
        color: tokens.surface,
        border: Border(bottom: BorderSide(color: tokens.border)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                'Question ${currentIndex + 1} / $safeTotal',
                style: AppTheme.monoStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: tokens.brandSoft,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  badgeLabel,
                  style: context.text.labelSmall?.copyWith(
                    color: tokens.brandBright,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: tokens.surfaceAlt,
              valueColor: AlwaysStoppedAnimation<Color>(accent),
            ),
          ),
        ],
      ),
    );
  }
}

/// Carte éditoriale blanche présentant l'énoncé d'une question et son bloc de code éventuel.
class AssessmentQuestionCard extends StatelessWidget {
  final String typeLabel;
  final IconData typeIcon;
  final Color typeColor;
  final String questionMarkdown;
  final String? codeSnippet;
  final String? conceptLabel;
  final int? points;

  const AssessmentQuestionCard({
    super.key,
    required this.typeLabel,
    required this.typeIcon,
    required this.typeColor,
    required this.questionMarkdown,
    this.codeSnippet,
    this.conceptLabel,
    this.points,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: tokens.border),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.xs + 2,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: typeColor.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(typeIcon, size: 13.5, color: typeColor),
                    const SizedBox(width: 5),
                    Text(
                      typeLabel,
                      style: context.text.labelSmall?.copyWith(
                        color: typeColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (conceptLabel != null && conceptLabel!.trim().isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.surfaceAlt,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    stripMarkdownToPlain(conceptLabel!),
                    style: context.text.labelSmall?.copyWith(
                      color: tokens.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              if (points != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.streak.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '$points pts',
                    style: context.text.labelSmall?.copyWith(
                      color: tokens.warningFg,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          ResponsiveMarkdownBody(
            data: sanitizeInlineMarkdown(questionMarkdown),
            styleSheet: MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
              p: context.text.titleMedium?.copyWith(
                fontSize: 16.5,
                fontWeight: FontWeight.w600,
                height: 1.50,
                color: tokens.textPrimary,
              ),
              pPadding: EdgeInsets.zero,
            ),
          ),
          if (codeSnippet != null && codeSnippet!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            IdeCodeBlock(
              code: codeSnippet!,
              margin: EdgeInsets.zero,
            ),
          ],
        ],
      ),
    );
  }
}

/// Tuile d'option tactile unifiée avec pastille lettre/ordre animée et `InlineRichText`.
class AssessmentOptionTile extends StatelessWidget {
  final String badgeText;
  final String optionText;
  final bool isSelected;
  final bool isCorrect;
  final bool isWrong;
  final VoidCallback? onTap;
  final IconData? trailingIcon;

  const AssessmentOptionTile({
    super.key,
    required this.badgeText,
    required this.optionText,
    this.isSelected = false,
    this.isCorrect = false,
    this.isWrong = false,
    this.onTap,
    this.trailingIcon,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    Color accent = tokens.textMuted;
    Color bgColor = tokens.surface;
    Color borderColor = tokens.border;
    Color badgeBg = tokens.surfaceAlt;
    Color badgeFg = tokens.textMuted;

    if (isCorrect) {
      accent = tokens.success;
      bgColor = tokens.success.withValues(alpha: 0.08);
      borderColor = tokens.success;
      badgeBg = tokens.success;
      badgeFg = Colors.white;
    } else if (isWrong) {
      accent = tokens.warning;
      bgColor = tokens.warning.withValues(alpha: 0.09);
      borderColor = tokens.warning;
      badgeBg = tokens.warning;
      badgeFg = Colors.white;
    } else if (isSelected) {
      accent = tokens.brand;
      bgColor = tokens.brandSoft;
      borderColor = tokens.brand;
      badgeBg = tokens.brand;
      badgeFg = tokens.onBrand;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
      child: Material(
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(
            color: borderColor,
            width: (isSelected || isCorrect || isWrong) ? 1.5 : 1.0,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 14,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(9),
                    border: (isSelected || isCorrect || isWrong)
                        ? null
                        : Border.all(color: tokens.border),
                  ),
                  child: Text(
                    badgeText,
                    style: AppTheme.monoStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: badgeFg,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: InlineRichText(
                    text: optionText,
                    style: context.text.bodyLarge?.copyWith(
                      fontSize: 15.0,
                      height: 1.48,
                      fontWeight: (isSelected || isCorrect)
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
                if (trailingIcon != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Icon(trailingIcon, color: accent, size: 22),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
