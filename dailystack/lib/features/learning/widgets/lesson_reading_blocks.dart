import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/responsive_markdown_body.dart';
import '../models/lesson_models.dart';

/// Étape pédagogique regroupant une ou plusieurs sections brutes d'une leçon.
class LessonStepGroup {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<LessonSection> sections;
  final List<int> rawSectionIndices;
  final int estimatedMinutes;

  const LessonStepGroup({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.sections,
    required this.rawSectionIndices,
    required this.estimatedMinutes,
  });

  int get lastRawSectionIndex =>
      rawSectionIndices.isEmpty ? 0 : rawSectionIndices.last;
}

/// Regroupe les sections triées d'une leçon en 4 étapes pédagogiques équilibrées :
/// 1. Mise en contexte (`TITLE`, `INTRODUCTION`, `OBJECTIVES`)
/// 2. Comprendre (`EXPLANATION`)
/// 3. Voir en pratique (`EXAMPLES`, `ILLUSTRATIONS`)
/// 4. Retenir & Pratiquer (`PRO_SCENARIO`, `SUMMARY`)
///
/// Les étapes sans section correspondante sont omises automatiquement.
List<LessonStepGroup> groupLessonSections(List<LessonSection> sortedSections) {
  if (sortedSections.isEmpty) return const [];

  final buckets = <int, List<({int rawIndex, LessonSection section})>>{
    0: [],
    1: [],
    2: [],
    3: [],
  };

  for (var i = 0; i < sortedSections.length; i++) {
    final s = sortedSections[i];
    final bucketIdx = switch (s.sectionType) {
      SectionType.TITLE ||
      SectionType.INTRODUCTION ||
      SectionType.OBJECTIVES =>
        0,
      SectionType.EXPLANATION => 1,
      SectionType.EXAMPLES || SectionType.ILLUSTRATIONS => 2,
      SectionType.PRO_SCENARIO || SectionType.SUMMARY => 3,
    };
    buckets[bucketIdx]!.add((rawIndex: i, section: s));
  }

  const meta = <int, ({String title, String subtitle, IconData icon})>{
    0: (
      title: 'Mise en contexte',
      subtitle: 'Accroche, introduction & objectifs',
      icon: Icons.explore_outlined,
    ),
    1: (
      title: 'Comprendre',
      subtitle: 'Explication détaillée & vérification',
      icon: Icons.school_outlined,
    ),
    2: (
      title: 'Voir en pratique',
      subtitle: 'Exemples de code & schémas',
      icon: Icons.code_rounded,
    ),
    3: (
      title: 'Retenir & Pratiquer',
      subtitle: 'Scénario type & points clés',
      icon: Icons.task_alt_rounded,
    ),
  };

  final groups = <LessonStepGroup>[];
  for (var bucketIdx = 0; bucketIdx < 4; bucketIdx++) {
    final items = buckets[bucketIdx]!;
    if (items.isEmpty) continue;
    final info = meta[bucketIdx]!;
    final totalWords = items.fold<int>(
      0,
      (sum, item) => sum + _estimateWordCount(item.section.contentMarkdown),
    );
    final mins = math.max(1, (totalWords / 170).ceil());
    groups.add(
      LessonStepGroup(
        title: info.title,
        subtitle: info.subtitle,
        icon: info.icon,
        sections: [for (final item in items) item.section],
        rawSectionIndices: [for (final item in items) item.rawIndex],
        estimatedMinutes: mins,
      ),
    );
  }
  return groups;
}

/// Convertit un index de section brute (`0..N-1`) vers l'index d'étape correspondant.
int stepIndexForSection(List<LessonStepGroup> steps, int rawSectionIndex) {
  if (steps.isEmpty) return 0;
  for (var i = 0; i < steps.length; i++) {
    if (steps[i].rawSectionIndices.contains(rawSectionIndex)) {
      return i;
    }
  }
  return 0;
}

int _estimateWordCount(String markdown) {
  final stripped = markdown
      .replaceAll(RegExp(r'```[\s\S]*?```'), ' code ')
      .replaceAll(RegExp(r'[#*_`>|[\]()]'), ' ')
      .trim();
  if (stripped.isEmpty) return 0;
  return stripped.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
}

/// Extrait les puces d'une section Markdown (`- `, `* `, `1. `) tout en conservant
/// les éventuels paragraphes introductifs ou conclusifs.
({List<String> items, String extraMarkdown}) _parseBulletItems(String raw) {
  final items = <String>[];
  final extraLines = <String>[];
  final bulletPattern = RegExp(r'^\s*(?:[-*•]|\d+[.)])\s+(.+)$');

  for (final rawLine in raw.split('\n')) {
    final trimmed = rawLine.trim();
    final match = bulletPattern.firstMatch(trimmed);
    if (match != null) {
      final itemText = match.group(1)!.trim();
      if (itemText.isNotEmpty) {
        items.add(itemText);
      }
    } else if (trimmed.isNotEmpty) {
      extraLines.add(rawLine);
    } else if (extraLines.isNotEmpty && extraLines.last.isNotEmpty) {
      extraLines.add('');
    }
  }

  return (items: items, extraMarkdown: extraLines.join('\n').trim());
}

/// Affiche les objectifs pédagogiques avec des badges numérotés (`01`, `02`, `03`)
/// scannables en un coup d'œil.
class LessonObjectivesList extends StatelessWidget {
  final String markdown;
  final MarkdownStyleSheet mdStyle;
  final Color accentColor;
  final Map<String, MarkdownElementBuilder> builders;

  const LessonObjectivesList({
    super.key,
    required this.markdown,
    required this.mdStyle,
    required this.accentColor,
    this.builders = const {},
  });

  @override
  Widget build(BuildContext context) {
    final parsed = _parseBulletItems(markdown);
    if (parsed.items.isEmpty) {
      return ResponsiveMarkdownBody(
        data: markdown,
        selectable: true,
        styleSheet: mdStyle,
        builders: builders,
        accentColor: accentColor,
      );
    }

    final compactMdStyle = mdStyle.copyWith(pPadding: EdgeInsets.zero);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (parsed.extraMarkdown.isNotEmpty) ...[
          ResponsiveMarkdownBody(
            data: parsed.extraMarkdown,
            selectable: true,
            styleSheet: mdStyle,
            builders: builders,
            accentColor: accentColor,
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        for (var i = 0; i < parsed.items.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 28,
                height: 24,
                margin: const EdgeInsets.only(top: 2),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  '${i + 1}'.padLeft(2, '0'),
                  style: context.text.labelSmall?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: ResponsiveMarkdownBody(
                  data: parsed.items[i],
                  selectable: true,
                  styleSheet: compactMdStyle,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Checklist interactive des points clés à retenir avant de lancer le QCM.
class LessonTakeawaysChecklist extends StatefulWidget {
  final String markdown;
  final MarkdownStyleSheet mdStyle;
  final Color accentColor;
  final Map<String, MarkdownElementBuilder> builders;

  const LessonTakeawaysChecklist({
    super.key,
    required this.markdown,
    required this.mdStyle,
    required this.accentColor,
    this.builders = const {},
  });

  @override
  State<LessonTakeawaysChecklist> createState() =>
      _LessonTakeawaysChecklistState();
}

class _LessonTakeawaysChecklistState extends State<LessonTakeawaysChecklist> {
  final Set<int> _checkedIndices = <int>{};

  @override
  void didUpdateWidget(covariant LessonTakeawaysChecklist oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.markdown != widget.markdown) {
      _checkedIndices.clear();
    }
  }

  void _toggle(int index) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_checkedIndices.contains(index)) {
        _checkedIndices.remove(index);
      } else {
        _checkedIndices.add(index);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final parsed = _parseBulletItems(widget.markdown);
    if (parsed.items.isEmpty) {
      return ResponsiveMarkdownBody(
        data: widget.markdown,
        selectable: true,
        styleSheet: widget.mdStyle,
        builders: widget.builders,
        accentColor: widget.accentColor,
      );
    }

    final total = parsed.items.length;
    final checkedCount = _checkedIndices.length.clamp(0, total);
    final allChecked = checkedCount == total;
    final compactMdStyle = widget.mdStyle.copyWith(pPadding: EdgeInsets.zero);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Cochez chaque notion assimilée avant le QCM :',
                style: context.text.bodySmall?.copyWith(
                  color: context.palette.textMuted,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: (allChecked ? AppColors.success : widget.accentColor)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                '$checkedCount / $total assimilés',
                style: context.text.labelSmall?.copyWith(
                  color: allChecked ? AppColors.success : widget.accentColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        if (parsed.extraMarkdown.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          ResponsiveMarkdownBody(
            data: parsed.extraMarkdown,
            selectable: true,
            styleSheet: widget.mdStyle,
            builders: widget.builders,
            accentColor: widget.accentColor,
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.xs + 2),
          _TakeawayCheckRow(
            checked: _checkedIndices.contains(i),
            text: parsed.items[i],
            mdStyle: compactMdStyle,
            onTap: () => _toggle(i),
          ),
        ],
      ],
    );
  }
}

class _TakeawayCheckRow extends StatelessWidget {
  final bool checked;
  final String text;
  final MarkdownStyleSheet mdStyle;
  final VoidCallback onTap;

  const _TakeawayCheckRow({
    required this.checked,
    required this.text,
    required this.mdStyle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = checked
        ? AppColors.success.withValues(alpha: 0.45)
        : context.palette.border;
    final bgColor = checked
        ? AppColors.success.withValues(alpha: 0.06)
        : context.colors.surface;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm + 2),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm + 4,
          vertical: AppSpacing.sm + 2,
        ),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(AppRadius.sm + 2),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22,
              height: 22,
              margin: const EdgeInsets.only(top: 1),
              decoration: BoxDecoration(
                color: checked ? AppColors.success : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: checked ? AppColors.success : context.palette.textMuted,
                  width: 1.6,
                ),
              ),
              child: checked
                  ? const Icon(
                      Icons.check_rounded,
                      size: 15,
                      color: Colors.white,
                    )
                  : null,
            ),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(
              child: ResponsiveMarkdownBody(
                data: text,
                selectable: false,
                styleSheet: mdStyle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cadre éditorial natif dédié aux schémas de la section `ILLUSTRATIONS`.
/// Transforme automatiquement les arbres (`+-->`), flux (`->` / `-->`) et boîtes
/// ASCII (`+---+`) en cartes visuelles lisibles sur mobile sans rétrécissement.
class MentalDiagramCard extends StatefulWidget {
  final String diagramText;
  final Color accentColor;

  const MentalDiagramCard({
    super.key,
    required this.diagramText,
    required this.accentColor,
  });

  @override
  State<MentalDiagramCard> createState() => _MentalDiagramCardState();
}

enum _DiagramKind { tree, sequence, flow, structured }

class _DiagramItem {
  final String? badge;
  final String title;
  final String? detail;
  final bool isArrowDown;

  const _DiagramItem({
    this.badge,
    required this.title,
    this.detail,
    this.isArrowDown = false,
  });
}

class _MentalDiagramCardState extends State<MentalDiagramCard> {
  void _openFullScreenZoom(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Schéma original'),
            leading: IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ),
          body: InteractiveViewer(
            minScale: 0.5,
            maxScale: 3.5,
            boundaryMargin: const EdgeInsets.all(48),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: SelectableText(
                  widget.diagramText,
                  style: GoogleFonts.jetBrainsMono(
                    fontSize: 13.5,
                    height: 1.5,
                    color: ctx.tokens.textPrimary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  ({
    _DiagramKind kind,
    String? heading,
    List<_DiagramItem> items,
    List<String> cleanLines,
  }) _parseDiagram(String raw) {
    final lines = raw
        .split('\n')
        .map((l) => l.trimRight())
        .where((l) => l.trim().isNotEmpty)
        .toList();

    if (lines.isEmpty) {
      return (
        kind: _DiagramKind.structured,
        heading: null,
        items: const [],
        cleanLines: const [],
      );
    }

    // 1. Détection d'un arbre de décision (+--> / |-- / └── / ├──)
    final branchLines = lines
        .where((l) => RegExp(r'^\s*(?:\+-->|\|-->|├──|└──|\|--)').hasMatch(l))
        .toList();
    if (branchLines.length >= 2) {
      final firstNonBranch = lines.firstWhere(
        (l) => !RegExp(r'^\s*(?:\||└|├|\+--)').hasMatch(l),
        orElse: () => '',
      );
      final items = <_DiagramItem>[];
      for (final bl in branchLines) {
        final cleaned = bl
            .replaceFirst(RegExp(r'^\s*(?:\+-->|\|-->|├──|└──|\|--+)\s*'), '')
            .trim();
        final arrowSplit = cleaned.split(RegExp(r'\s*-{2,}>\s*|\s*→\s*'));
        if (arrowSplit.length >= 2) {
          items.add(
            _DiagramItem(
              title: arrowSplit.first.trim(),
              detail: arrowSplit.sublist(1).join(' → ').trim(),
            ),
          );
        } else {
          items.add(_DiagramItem(title: cleaned));
        }
      }
      return (
        kind: _DiagramKind.tree,
        heading: firstNonBranch.isNotEmpty ? firstNonBranch.trim() : null,
        items: items,
        cleanLines: const [],
      );
    }

    // 2. Détection d'un diagramme de séquence (|--- msg --->| ou |<-- msg ---|)
    final seqLines = lines
        .where((l) => RegExp(r'\|[-<=]{2,}|[-=]{2,}>\|').hasMatch(l))
        .toList();
    if (seqLines.length >= 2) {
      final heading = lines
          .where((l) => !l.contains('|') && !l.contains('---'))
          .take(1)
          .join(' ')
          .trim();
      final items = <_DiagramItem>[];
      for (final sl in seqLines) {
        final msg = sl
            .replaceAll(RegExp(r'[|<>]+'), ' ')
            .replaceAll(RegExp(r'[-=]{2,}'), ' ')
            .replaceAll(RegExp(r'\s{2,}'), ' · ')
            .trim();
        if (msg.isNotEmpty) {
          items.add(
            _DiagramItem(
              badge: '${items.length + 1}',
              title: msg,
            ),
          );
        }
      }
      if (items.isNotEmpty) {
        return (
          kind: _DiagramKind.sequence,
          heading: heading.isNotEmpty ? heading : null,
          items: items,
          cleanLines: const [],
        );
      }
    }

    // 3. Détection d'un flux vertical/horizontal propre (ex. [ A ] -> [ B ] -> [ C ])
    final nonBorderLines = lines
        .where((l) => !RegExp(r'^\s*[+\-=|─┌┐└┘┬┴┼\s]+$').hasMatch(l))
        .toList();
    if (nonBorderLines.length >= 2 && nonBorderLines.length <= 10) {
      final hasVerticalArrows = lines.any((l) => l.trim() == 'v' || l.trim() == '↓');
      if (hasVerticalArrows) {
        final items = <_DiagramItem>[];
        for (final l in nonBorderLines) {
          final t = l.trim();
          if (t == 'v' || t == '↓' || t == '|') continue;
          final cleaned = t
              .replaceAll(RegExp(r'^\[|\]$'), '')
              .replaceAll(RegExp(r'\s*<--\s*'), ' · ')
              .trim();
          if (cleaned.isNotEmpty) {
            items.add(
              _DiagramItem(
                badge: '${items.length + 1}',
                title: cleaned,
                isArrowDown: true,
              ),
            );
          }
        }
        if (items.length >= 2) {
          return (
            kind: _DiagramKind.flow,
            heading: null,
            items: items,
            cleanLines: const [],
          );
        }
      }
    }

    if (nonBorderLines.length == 1 &&
        RegExp(r'-{1,}>|→').hasMatch(nonBorderLines.first)) {
      final parts = nonBorderLines.first
          .split(RegExp(r'\s*-{1,}>\s*|\s*→\s*'))
          .map((p) => p.replaceAll(RegExp(r'^\[|\]$'), '').trim())
          .where((p) => p.isNotEmpty)
          .toList();
      if (parts.length >= 2) {
        final items = [
          for (var i = 0; i < parts.length; i++)
            _DiagramItem(
              badge: '${i + 1}',
              title: parts[i],
              isArrowDown: true,
            ),
        ];
        return (
          kind: _DiagramKind.flow,
          heading: null,
          items: items,
          cleanLines: const [],
        );
      }
    }

    // 4. Nettoyage propre des bordures ASCII (+---+ et |) pour affichage structuré lisible
    final cleanedLines = <String>[];
    for (final line in lines) {
      if (RegExp(r'^\s*[+\-=─┌┐└┘┬┴┼\s]+$').hasMatch(line)) {
        continue;
      }
      var clean = line
          .replaceAll(RegExp(r'^\s*\|\s*'), '')
          .replaceAll(RegExp(r'\s*\|\s*$'), '')
          .replaceAll(RegExp(r'\s*\|\s*'), '  ·  ')
          .replaceAll(RegExp(r'-{3,}>'), '→')
          .replaceAll(RegExp(r'<-{3,}'), '←')
          .replaceAll(RegExp(r'={3,}>'), '⇒')
          .replaceAll(RegExp(r'<={3,}'), '⇐')
          .replaceAll(RegExp(r'\s{3,}'), '  ')
          .trim();
      if (clean.isNotEmpty) {
        cleanedLines.add(clean);
      }
    }

    return (
      kind: _DiagramKind.structured,
      heading: null,
      items: const [],
      cleanLines: cleanedLines.isNotEmpty ? cleanedLines : lines,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final parsed = _parseDiagram(widget.diagramText);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(AppRadius.md + 2),
        border: Border.all(color: widget.accentColor.withValues(alpha: 0.28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs + 2,
            ),
            decoration: BoxDecoration(
              color: widget.accentColor.withValues(alpha: 0.08),
              border: Border(
                bottom: BorderSide(
                  color: widget.accentColor.withValues(alpha: 0.18),
                ),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.hub_outlined,
                  size: 16,
                  color: widget.accentColor,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'SCHÉMA VISUEL',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelSmall?.copyWith(
                      color: widget.accentColor,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => _openFullScreenZoom(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.zoom_out_map_rounded,
                          size: 14,
                          color: widget.accentColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Agrandir',
                          style: context.text.labelSmall?.copyWith(
                            color: widget.accentColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: switch (parsed.kind) {
              _DiagramKind.tree => _buildTreeBody(context, tokens, parsed),
              _DiagramKind.sequence || _DiagramKind.flow =>
                _buildFlowBody(context, tokens, parsed),
              _DiagramKind.structured =>
                _buildStructuredBody(context, tokens, parsed.cleanLines),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTreeBody(
    BuildContext context,
    AppThemeTokens tokens,
    ({
      _DiagramKind kind,
      String? heading,
      List<_DiagramItem> items,
      List<String> cleanLines,
    }) parsed,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (parsed.heading != null && parsed.heading!.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: widget.accentColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Text(
              parsed.heading!,
              style: context.text.titleSmall?.copyWith(
                color: widget.accentColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        for (var i = 0; i < parsed.items.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: tokens.surfaceAlt,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border(
                left: BorderSide(color: widget.accentColor, width: 3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  parsed.items[i].title,
                  style: context.text.bodyMedium?.copyWith(
                    color: tokens.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (parsed.items[i].detail != null &&
                    parsed.items[i].detail!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.subdirectory_arrow_right_rounded,
                        size: 16,
                        color: widget.accentColor,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          parsed.items[i].detail!,
                          style: GoogleFonts.jetBrainsMono(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: widget.accentColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFlowBody(
    BuildContext context,
    AppThemeTokens tokens,
    ({
      _DiagramKind kind,
      String? heading,
      List<_DiagramItem> items,
      List<String> cleanLines,
    }) parsed,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (parsed.heading != null && parsed.heading!.isNotEmpty) ...[
          Text(
            parsed.heading!,
            style: context.text.labelLarge?.copyWith(
              color: tokens.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        for (var i = 0; i < parsed.items.length; i++) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: tokens.surfaceAlt,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: tokens.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: widget.accentColor.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    parsed.items[i].badge ?? '${i + 1}',
                    style: AppTheme.monoStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: widget.accentColor,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    parsed.items[i].title,
                    style: context.text.bodyMedium?.copyWith(
                      color: tokens.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (i < parsed.items.length - 1)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Center(
                child: Icon(
                  Icons.arrow_downward_rounded,
                  size: 16,
                  color: widget.accentColor.withValues(alpha: 0.75),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildStructuredBody(
    BuildContext context,
    AppThemeTokens tokens,
    List<String> cleanLines,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < cleanLines.length; i++) ...[
          if (i > 0) const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: i == 0
                  ? widget.accentColor.withValues(alpha: 0.08)
                  : tokens.surfaceAlt,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              cleanLines[i],
              style: (i == 0
                      ? context.text.labelLarge?.copyWith(
                          color: widget.accentColor,
                          fontWeight: FontWeight.w700,
                        )
                      : context.text.bodyMedium?.copyWith(
                          color: tokens.textPrimary,
                          height: 1.45,
                        )),
            ),
          ),
        ],
      ],
    );
  }
}

/// Met en valeur les sous-titres `####` des explications longues avec un filet
/// de séparation discret et une barre verticale d'accent bleu roi.
class EditorialSubheadingBuilder extends MarkdownElementBuilder {
  final Color accentColor;
  final Color dividerColor;
  final TextStyle? textStyle;

  EditorialSubheadingBuilder({
    required this.accentColor,
    required this.dividerColor,
    this.textStyle,
  });

  @override
  Widget? visitElementAfter(element, TextStyle? preferredStyle) {
    final title = element.textContent.trim();
    if (title.isEmpty) return null;

    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
      padding: const EdgeInsets.only(top: AppSpacing.sm + 2),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: dividerColor.withValues(alpha: 0.65)),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 3,
            height: 18,
            decoration: BoxDecoration(
              color: accentColor,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              title,
              style: (textStyle ?? preferredStyle)?.copyWith(
                fontWeight: FontWeight.w700,
                color: accentColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
