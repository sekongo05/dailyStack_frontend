import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/domain_badge.dart';
import '../../../core/widgets/ide_code_block.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui.dart';
import '../../practice/models/practice_models.dart';
import '../models/lesson_models.dart';

class LessonDetailScreen extends ConsumerStatefulWidget {
  final int lessonId;

  const LessonDetailScreen({super.key, required this.lessonId});

  @override
  ConsumerState<LessonDetailScreen> createState() => _LessonDetailScreenState();
}

class _LessonDetailScreenState extends ConsumerState<LessonDetailScreen> {
  static const _readingModeKey = 'lessonReadingMode';

  final ScrollController _scrollController = ScrollController();
  late PageController _pageController;
  Timer? _scrollSaveTimer;

  LessonDetail? _lesson;
  List<LessonSection> _sections = [];
  List<GlobalKey> _sectionKeys = [];
  Exercise? _inlineExercise;
  double _scrollRatio = 0.0;
  int _currentCardIndex = 0;
  String? _readingModePreference; // 'cards' | 'scroll'
  bool _isLoading = true;
  bool _isCompleted = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _scrollController.addListener(_onScroll);
    _loadLessonCacheFirst();
  }

  @override
  void dispose() {
    _scrollSaveTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  bool _isCardsMode(BuildContext context) {
    if (_readingModePreference == 'cards') return true;
    if (_readingModePreference == 'scroll') return false;
    return true;
  }

  Future<void> _setReadingMode(String mode) async {
    if (_readingModePreference == mode) return;
    HapticFeedback.selectionClick();
    setState(() => _readingModePreference = mode);
    await ref.read(localDatabaseProvider).setMetadata(_readingModeKey, mode);

    if (mode == 'cards') {
      final targetIndex = _estimatedSectionIndex();
      _currentCardIndex = targetIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_pageController.hasClients) {
          _pageController.jumpToPage(targetIndex);
        }
      });
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scrollController.hasClients) return;
        final maxExtent = _scrollController.position.maxScrollExtent;
        if (maxExtent > 0) {
          _scrollController.jumpTo(maxExtent * _scrollRatio);
        }
      });
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxExtent = _scrollController.position.maxScrollExtent;
    final ratio = maxExtent > 0
        ? (_scrollController.position.pixels / maxExtent).clamp(0.0, 1.0)
        : 1.0;

    if ((ratio - _scrollRatio).abs() >= 0.02) {
      setState(() => _scrollRatio = ratio);
    }

    _scheduleProgressSave();
  }

  void _onCardPageChanged(int index) {
    HapticFeedback.selectionClick();
    final ratio = _sections.length <= 1
        ? 1.0
        : (index / (_sections.length - 1)).clamp(0.0, 1.0);
    setState(() {
      _currentCardIndex = index;
      _scrollRatio = ratio;
    });
    _scheduleProgressSave();
  }

  void _scheduleProgressSave() {
    _scrollSaveTimer?.cancel();
    _scrollSaveTimer = Timer(const Duration(seconds: 2), () {
      if (mounted && !_isCompleted) {
        _saveProgress(markAsCompleted: false);
      }
    });
  }

  /// Stratégie Cache-First : affiche immédiatement la leçon pré-chargée (0 ms)
  /// puis rafraîchit silencieusement en arrière-plan.
  Future<void> _loadLessonCacheFirst() async {
    final localDb = ref.read(localDatabaseProvider);

    try {
      final savedMode = await localDb.getMetadata(_readingModeKey);
      if (savedMode == 'cards' || savedMode == 'scroll') {
        _readingModePreference = savedMode;
      }
    } catch (_) {}

    LessonDetail? cached;
    try {
      cached = await localDb.getCachedLesson(widget.lessonId);
    } catch (_) {}

    if (cached != null) {
      _applyLoadedLesson(cached, preserveViewport: false);
      // Rafraîchissement silencieux en arrière-plan.
      try {
        final fresh = await ref
            .read(lessonServiceProvider)
            .getLessonDetail(widget.lessonId);
        await localDb.cacheLessons([fresh]);
        if (mounted) {
          _applyLoadedLesson(fresh, preserveViewport: true);
        }
      } catch (_) {}
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final detail = await ref
          .read(lessonServiceProvider)
          .getLessonDetail(widget.lessonId);
      await localDb.cacheLessons([detail]);
      _applyLoadedLesson(detail, preserveViewport: false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  void _applyLoadedLesson(
    LessonDetail detail, {
    required bool preserveViewport,
  }) {
    final sorted = [...detail.sections]
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final savedRatio =
        (detail.userProgress?.scrollOffsetRatio ?? 0.0).clamp(0.0, 1.0);
    final savedCardIndex = sorted.isEmpty
        ? 0
        : (detail.userProgress?.lastReadSectionIndex ?? 0)
            .clamp(0, sorted.length - 1);

    if (!mounted) return;
    setState(() {
      _lesson = detail;
      _sections = sorted;
      if (!preserveViewport || _sectionKeys.length != sorted.length) {
        _sectionKeys = List.generate(sorted.length, (_) => GlobalKey());
      }
      if (!preserveViewport) {
        _scrollRatio = savedRatio;
        _currentCardIndex = savedCardIndex;
        _pageController.dispose();
        _pageController = PageController(initialPage: savedCardIndex);
      }
      _isCompleted = _isCompleted ||
          detail.userProgress?.status == LessonProgressStatus.COMPLETED;
      _isLoading = false;
      _error = null;
    });
    _loadInlineCheck();

    if (!preserveViewport && savedRatio > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scrollController.hasClients) return;
        final maxExtent = _scrollController.position.maxScrollExtent;
        if (maxExtent > 0) {
          _scrollController.jumpTo(maxExtent * savedRatio);
        }
      });
    }
  }

  int _estimatedSectionIndex() {
    if (_sections.isEmpty) return 0;
    if (_readingModePreference == 'cards') {
      return _currentCardIndex.clamp(0, _sections.length - 1);
    }
    return (_scrollRatio * (_sections.length - 1)).round().clamp(
          0,
          _sections.length - 1,
        );
  }

  Future<void> _saveProgress({bool markAsCompleted = false}) async {
    if (_sections.isEmpty) return;

    final ratio = double.parse(
      (markAsCompleted ? 1.0 : _scrollRatio).toStringAsFixed(2),
    );
    final sectionIndex =
        markAsCompleted ? _sections.length - 1 : _estimatedSectionIndex();

    try {
      await ref.read(lessonServiceProvider).updateProgress(
            lessonId: widget.lessonId,
            lastReadSectionIndex: sectionIndex,
            scrollOffsetRatio: ratio,
            markAsCompleted: markAsCompleted,
          );
      if (!mounted) return;
      if (markAsCompleted) {
        setState(() {
          _isCompleted = true;
          _scrollRatio = 1.0;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bravo ! Leçon terminée avec succès.'),
          ),
        );
      }
    } catch (_) {
      await ref.read(offlineSyncProvider.notifier).queueProgress(
            lessonId: widget.lessonId,
            lastReadSectionIndex: sectionIndex,
            scrollOffsetRatio: ratio,
            status: markAsCompleted ? 'COMPLETED' : 'IN_PROGRESS',
          );
      if (mounted && markAsCompleted) {
        setState(() {
          _isCompleted = true;
          _scrollRatio = 1.0;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Données stockées localement - en attente de synchronisation',
            ),
          ),
        );
      }
    }
  }

  MarkdownStyleSheet _markdownStyle(BuildContext context, Color accentColor) {
    return MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
      p: context.text.bodyLarge?.copyWith(height: 1.65),
      pPadding: const EdgeInsets.only(bottom: 12),
      blockSpacing: 14,
      h1: context.text.headlineMedium,
      h2: context.text.headlineSmall,
      h3: context.text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      h4: context.text.titleMedium?.copyWith(
        fontWeight: FontWeight.w700,
        color: accentColor,
      ),
      h4Padding: const EdgeInsets.only(top: 12, bottom: 6),
      listBullet: context.text.bodyLarge?.copyWith(color: accentColor),
      listIndent: 20,
      tableColumnWidth: const IntrinsicColumnWidth(),
      tableHead: context.text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      tableBody: context.text.bodyMedium?.copyWith(height: 1.45),
      tableCellsPadding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 9,
      ),
      tableBorder: TableBorder.all(
        color: context.palette.border,
        width: 1,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      code: context.text.bodyMedium?.copyWith(
        fontFamily: 'monospace',
        fontWeight: FontWeight.w600,
        backgroundColor: context.palette.surfaceAlt,
      ),
      codeblockDecoration: BoxDecoration(
        color: const Color(0xFF0B1120),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      codeblockPadding: EdgeInsets.zero,
      blockquoteDecoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.08),
        border: Border(
          left: BorderSide(color: accentColor, width: 4),
        ),
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(AppRadius.md),
          bottomRight: Radius.circular(AppRadius.md),
        ),
      ),
      blockquotePadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 4,
      ),
    );
  }

  (IconData, Color) _sectionMeta(SectionType type, Color domainAccent) {
    return switch (type) {
      SectionType.TITLE => (Icons.tips_and_updates_rounded, domainAccent),
      SectionType.INTRODUCTION => (Icons.explore_outlined, domainAccent),
      SectionType.OBJECTIVES => (Icons.track_changes_rounded, AppColors.brand),
      SectionType.EXPLANATION => (Icons.school_outlined, domainAccent),
      SectionType.EXAMPLES => (Icons.code_rounded, AppColors.brand),
      SectionType.ILLUSTRATIONS => (Icons.account_tree_outlined, domainAccent),
      SectionType.PRO_SCENARIO => (Icons.bolt_rounded, AppColors.warning),
      SectionType.SUMMARY => (Icons.task_alt_rounded, AppColors.success),
    };
  }

  String _cleanSectionMarkdown(String raw) {
    if (raw.isEmpty) return raw;
    final lines = raw.split('\n');
    final buffer = StringBuffer();
    var inFence = false;
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.trimLeft().startsWith('```')) {
        inFence = !inFence;
        buffer.write(line);
      } else if (inFence) {
        buffer.write(line);
      } else {
        buffer.write(
          line
              .replaceAll(r'\r\n', '\n')
              .replaceAll(r'\n', '\n')
              .replaceAll(r'\t', '  ')
              .replaceAll(r'\"', '"')
              .replaceAll(r'\times', '×')
              .replaceAll(r'\le', '≤')
              .replaceAll(r'\ge', '≥'),
        );
      }
      if (i < lines.length - 1) buffer.write('\n');
    }
    return buffer.toString();
  }

  /// Extrait les chaînes de flux d'architecture (`Client -> Gateway -> Service -> DB`)
  /// pour offrir un diagramme mobile lisible même sur 360px.
  List<List<String>> _extractArchitectureFlows(
    String cleanedMarkdown, {
    required bool isIllustrationSection,
  }) {
    final flows = <List<String>>[];
    final seen = <String>{};
    final arrowPattern = RegExp(r'\s*(?:-->|->|=>|→)\s*');
    final minSteps = isIllustrationSection ? 2 : 3;

    for (final rawLine in cleanedMarkdown.split('\n')) {
      var line = rawLine.trim();
      if (line.isEmpty || line.startsWith('```') || line.startsWith('//')) {
        continue;
      }
      line = line
          .replaceFirst(RegExp(r'^[-*•>]\s*'), '')
          .replaceFirst(RegExp(r'^\d+\.\s*'), '')
          .trim();
      if (!arrowPattern.hasMatch(line)) continue;
      if (line.contains('{') ||
          line.contains('}') ||
          line.contains(';') ||
          line.contains('public ') ||
          line.contains('return ')) {
        continue;
      }

      final parts = line
          .split(arrowPattern)
          .map(
            (s) => s
                .replaceAll('`', '')
                .replaceAll('**', '')
                .replaceAll('[', '')
                .replaceAll(']', '')
                .trim(),
          )
          .where((s) => s.length >= 2 && s.length <= 58)
          .toList();

      if (parts.length >= minSteps) {
        final signature = parts.join('->');
        if (seen.add(signature)) {
          flows.add(parts);
        }
      }
    }
    return flows;
  }

  /// Découpe le Markdown hors blocs de code pour mettre en valeur les encadrés
  /// Anti-Pattern (`❌`) et Bonne Pratique (`✅`) tout en conservant le rendu riche.
  List<({String kind, String content})> _segmentCallouts(String cleaned) {
    final segments = <({String kind, String content})>[];
    final currentLines = <String>[];
    var currentKind = 'normal';
    var inFence = false;

    void flush() {
      final text = currentLines.join('\n').trim();
      if (text.isNotEmpty) {
        segments.add((kind: currentKind, content: text));
      }
      currentLines.clear();
    }

    for (final line in cleaned.split('\n')) {
      final trimmed = line.trimLeft();
      if (trimmed.startsWith('```')) {
        inFence = !inFence;
        currentLines.add(line);
        continue;
      }

      if (!inFence) {
        final normalized = trimmed
            .replaceFirst(RegExp(r'^[>-]\s*'), '')
            .replaceFirst(RegExp(r'^\*\*'), '');
        final isAntiPattern = normalized.startsWith('❌');
        final isBestPractice = normalized.startsWith('✅');

        if (isAntiPattern || isBestPractice) {
          final targetKind = isAntiPattern ? 'anti' : 'best';
          if (currentKind != targetKind) {
            flush();
            currentKind = targetKind;
          }
          currentLines.add(line.replaceFirst(RegExp(r'^\s*>\s*'), ''));
          continue;
        } else if (trimmed.isEmpty && currentKind != 'normal') {
          flush();
          currentKind = 'normal';
          continue;
        } else if (currentKind != 'normal' &&
            (trimmed.startsWith('#') || trimmed.startsWith('```'))) {
          flush();
          currentKind = 'normal';
        }
      }

      currentLines.add(line);
    }
    flush();
    return segments;
  }

  Widget _buildMarkdownWithCallouts(
    LessonSection section,
    MarkdownStyleSheet mdStyle,
    Color domainAccent,
  ) {
    final cleaned = _cleanSectionMarkdown(section.contentMarkdown);
    final isIllustration = section.sectionType == SectionType.ILLUSTRATIONS;
    final flows = _extractArchitectureFlows(
      cleaned,
      isIllustrationSection: isIllustration,
    );
    final segments = _segmentCallouts(cleaned);

    final builders = <String, MarkdownElementBuilder>{
      'pre': _IdePreElementBuilder(isDiagramSection: isIllustration),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (flows.isNotEmpty) ...[
          for (final flow in flows)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: _ArchitectureFlowCard(
                steps: flow,
                accentColor: domainAccent,
              ),
            ),
        ],
        for (var i = 0; i < segments.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm + 2),
          if (segments[i].kind == 'anti')
            _CalloutBox(
              title: 'Anti-pattern à éviter',
              color: AppColors.error,
              icon: Icons.warning_amber_rounded,
              child: MarkdownBody(
                data: segments[i].content,
                selectable: true,
                styleSheet: mdStyle,
                builders: builders,
              ),
            )
          else if (segments[i].kind == 'best')
            _CalloutBox(
              title: 'Bonne pratique recommandée',
              color: AppColors.success,
              icon: Icons.verified_rounded,
              child: MarkdownBody(
                data: segments[i].content,
                selectable: true,
                styleSheet: mdStyle,
                builders: builders,
              ),
            )
          else
            _buildMarkdownBlockWithScrollableTables(
              segments[i].content,
              mdStyle,
              builders,
            ),
        ],
      ],
    );
  }

  /// Découpe les tableaux Markdown pour les rendre scrollables horizontalement sur mobile.
  Widget _buildMarkdownBlockWithScrollableTables(
    String content,
    MarkdownStyleSheet mdStyle,
    Map<String, MarkdownElementBuilder> builders,
  ) {
    final lines = content.split('\n');
    final parts = <({bool isTable, String text})>[];
    final buffer = <String>[];
    var inFence = false;
    var inTable = false;

    void flush() {
      final text = buffer.join('\n').trim();
      if (text.isNotEmpty) {
        parts.add((isTable: inTable, text: text));
      }
      buffer.clear();
    }

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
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

    if (parts.length <= 1 && (parts.isEmpty || !parts.first.isTable)) {
      return MarkdownBody(
        data: content,
        selectable: true,
        styleSheet: mdStyle,
        builders: builders,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < parts.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpacing.sm),
          if (parts[i].isTable)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: MarkdownBody(
                data: parts[i].text,
                selectable: true,
                styleSheet: mdStyle,
                builders: builders,
              ),
            )
          else
            MarkdownBody(
              data: parts[i].text,
              selectable: true,
              styleSheet: mdStyle,
              builders: builders,
            ),
        ],
      ],
    );
  }

  Future<void> _loadInlineCheck() async {
    try {
      final list = await ref
          .read(practiceServiceProvider)
          .getExercisesForLesson(widget.lessonId);
      final inline = list.where((e) => e.inlineCheck).firstOrNull;
      if (mounted && inline != null) {
        setState(() => _inlineExercise = inline);
      }
    } catch (_) {}
  }

  Widget _buildSectionBlock(
    BuildContext context,
    LessonSection section,
    MarkdownStyleSheet mdStyle,
    Color domainAccent,
  ) {
    final (icon, color) = _sectionMeta(section.sectionType, domainAccent);
    final rawMd = section.contentMarkdown;

    // Détection du comparateur interactif Mauvais code vs Code propre
    final badIdx = rawMd.indexOf('#### ❌ Mauvais code');
    final goodIdx = rawMd.indexOf('#### ✅ Code propre');
    Widget? comparisonWidget;
    String effectiveMd = rawMd;
    if (badIdx >= 0 && goodIdx > badIdx) {
      final prefix = rawMd.substring(0, badIdx).trim();
      final badPart = rawMd
          .substring(badIdx + '#### ❌ Mauvais code'.length, goodIdx)
          .trim();
      final goodPart = rawMd
          .substring(goodIdx + '#### ✅ Code propre'.length)
          .trim();
      effectiveMd = prefix;
      comparisonWidget = _CodeComparisonCard(
        badMarkdown: badPart,
        goodMarkdown: goodPart,
        mdStyle: mdStyle,
      );
    }

    // Détection de l'encadré Question d'entretien
    final interviewIdx = effectiveMd.indexOf('#### 🎤 Question d\'entretien');
    Widget? interviewWidget;
    if (interviewIdx >= 0) {
      final before = effectiveMd.substring(0, interviewIdx).trim();
      final interviewPart = effectiveMd
          .substring(interviewIdx + '#### 🎤 Question d\'entretien'.length)
          .trim();
      effectiveMd = before;
      interviewWidget = _InterviewCalloutCard(
        markdown: interviewPart,
        mdStyle: mdStyle,
      );
    }

    final cleanSection = LessonSection(
      id: section.id,
      sectionType: section.sectionType,
      title: section.title,
      contentMarkdown: effectiveMd,
      orderIndex: section.orderIndex,
    );
    final body = effectiveMd.isNotEmpty
        ? _buildMarkdownWithCallouts(cleanSection, mdStyle, domainAccent)
        : const SizedBox.shrink();

    final fullBody = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (effectiveMd.isNotEmpty) body,
        if (comparisonWidget != null) ...[
          if (effectiveMd.isNotEmpty) const SizedBox(height: AppSpacing.md),
          comparisonWidget,
        ],
        if (interviewWidget != null) ...[
          if (effectiveMd.isNotEmpty) const SizedBox(height: AppSpacing.md),
          interviewWidget,
        ],
        if (section.sectionType == SectionType.EXPLANATION &&
            _inlineExercise != null) ...[
          const SizedBox(height: AppSpacing.md),
          _InlineCheckCard(exercise: _inlineExercise!),
        ],
      ],
    );

    if (section.sectionType == SectionType.TITLE) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: domainAccent.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: domainAccent.withValues(alpha: 0.3)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: domainAccent, size: 22),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(child: fullBody),
          ],
        ),
      );
    }

    final isHighlightedCard = section.sectionType == SectionType.OBJECTIVES ||
        section.sectionType == SectionType.PRO_SCENARIO ||
        section.sectionType == SectionType.SUMMARY;

    final header = Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: AppSpacing.sm + 2),
        Expanded(
          child: Text(section.title, style: context.text.titleLarge),
        ),
      ],
    );

    if (isHighlightedCard) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(AppRadius.md + 2),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            const SizedBox(height: AppSpacing.sm + 2),
            fullBody,
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        const SizedBox(height: AppSpacing.sm + 2),
        fullBody,
      ],
    );
  }

  Widget _buildLessonHeaderMeta(LessonDetail lesson, Color domainAccent) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DomainBadge(domainCode: lesson.domainCode),
            if (lesson.curriculumCode != null &&
                lesson.curriculumCode!.isNotEmpty)
              TagPill(
                label: lesson.curriculumCode!,
                color: domainAccent,
              ),
            TagPill(
              label: DailyLessonSummary.levelLabel(lesson.level),
              color: AppColors.brand,
              icon: Icons.workspace_premium_rounded,
            ),
            TagPill(
              label: '${lesson.estimatedMinutes} min',
              color: AppColors.brand,
              icon: Icons.schedule_rounded,
            ),
            if (lesson.revisionDay)
              const TagPill(
                label: 'Révision',
                color: AppColors.warning,
                icon: Icons.auto_awesome_rounded,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Text(lesson.title, style: context.text.headlineMedium),
        if (lesson.prerequisites != null &&
            lesson.prerequisites!.trim().isNotEmpty &&
            lesson.prerequisites!.trim().toLowerCase() != 'aucun') ...[
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm + 4,
              vertical: AppSpacing.xs + 4,
            ),
            decoration: BoxDecoration(
              color: context.palette.surfaceAlt,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: context.palette.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.account_tree_outlined,
                  size: 16,
                  color: context.palette.textMuted,
                ),
                const SizedBox(width: AppSpacing.xs + 4),
                Expanded(
                  child: Text(
                    'Prérequis : ${lesson.prerequisites!.trim()}',
                    style: context.text.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCompletionCard(BuildContext context) {
    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpacing.lg - 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconTile(
                icon: _isCompleted ? Icons.check_rounded : Icons.quiz_rounded,
                color: _isCompleted ? AppColors.success : AppColors.brand,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isCompleted ? 'Leçon validée ✓' : 'Valider la leçon',
                      style: context.text.titleMedium,
                    ),
                    Text(
                      _isCompleted
                          ? 'Vous avez validé cette leçon. Vous pouvez refaire la série de QCM pour consolider vos acquis.'
                          : 'Réussissez au moins 60 % de la série de QCM (QCM, diagnostic de code & étapes) pour valider cette leçon.',
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (!_isCompleted)
            PrimaryButton(
              label: 'Passer la série de QCM pour valider',
              icon: Icons.quiz_rounded,
              onPressed: () async {
                await context.push('/lessons/${widget.lessonId}/exercises');
                await _loadLessonCacheFirst();
              },
            )
          else
            OutlinedButton.icon(
              onPressed: () async {
                await context.push('/lessons/${widget.lessonId}/exercises');
                await _loadLessonCacheFirst();
              },
              icon: const Icon(Icons.replay_rounded),
              label: const Text('Refaire la série de QCM'),
            ),
        ],
      ),
    );
  }

  Widget _buildReadingModeSwitch(bool cardsMode) {
    final isCompact = MediaQuery.sizeOf(context).width < 440;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: Row(
            children: [
              Expanded(
                child: SegmentedButton<String>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment<String>(
                      value: 'cards',
                      icon: const Icon(Icons.view_carousel_outlined, size: 17),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          isCompact ? 'Cartes' : 'Mode Cartes (Étapes)',
                          maxLines: 1,
                        ),
                      ),
                    ),
                    ButtonSegment<String>(
                      value: 'scroll',
                      icon: const Icon(Icons.article_outlined, size: 17),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          isCompact ? 'Article' : 'Mode Article',
                          maxLines: 1,
                        ),
                      ),
                    ),
                  ],
                  selected: {cardsMode ? 'cards' : 'scroll'},
                  onSelectionChanged: (s) => _setReadingMode(s.first),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCardsModeBody(
    BuildContext context,
    LessonDetail lesson,
    MarkdownStyleSheet mdStyle,
    Color domainAccent,
  ) {
    final safeIndex = _currentCardIndex.clamp(0, _sections.length - 1);
    final isFirst = safeIndex == 0;
    final isLast = safeIndex == _sections.length - 1;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () {
          if (!isFirst && _pageController.hasClients) {
            _pageController.previousPage(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
            );
          }
        },
        const SingleActivator(LogicalKeyboardKey.arrowRight): () {
          if (!isLast && _pageController.hasClients) {
            _pageController.nextPage(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
            );
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Column(
          children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      for (var i = 0; i < _sections.length; i++)
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _pageController.animateToPage(
                              i,
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                            ),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              height: 5,
                              margin: EdgeInsets.only(
                                right: i < _sections.length - 1 ? 4 : 0,
                              ),
                              decoration: BoxDecoration(
                                color: i <= safeIndex
                                    ? domainAccent
                                    : context.palette.surfaceAlt,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm + 2),
                Text(
                  '${safeIndex + 1} / ${_sections.length}',
                  style: context.text.labelSmall?.copyWith(
                    color: domainAccent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: _sections.length,
            onPageChanged: _onCardPageChanged,
            itemBuilder: (context, index) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg - 4,
                  vertical: AppSpacing.md,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 740),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (index == 0) ...[
                          _buildLessonHeaderMeta(lesson, domainAccent),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                        _buildSectionBlock(
                          context,
                          _sections[index],
                          mdStyle,
                          domainAccent,
                        ),
                        if (index == _sections.length - 1) ...[
                          const SizedBox(height: AppSpacing.xl),
                          _buildCompletionCard(context),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm + 2,
            ),
            decoration: BoxDecoration(
              color: context.colors.surface,
              border: Border(top: BorderSide(color: context.palette.border)),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 740),
                child: Row(
                  children: [
                    Flexible(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                          ),
                        ),
                        onPressed: isFirst
                            ? null
                            : () => _pageController.previousPage(
                                  duration: const Duration(milliseconds: 260),
                                  curve: Curves.easeOutCubic,
                                ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('← Précédent', maxLines: 1),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    const Spacer(),
                    if (!isLast)
                      Flexible(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: domainAccent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                            ),
                          ),
                          onPressed: () => _pageController.nextPage(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                          ),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Étape suivante →', maxLines: 1),
                          ),
                        ),
                      )
                    else
                      Flexible(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: domainAccent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                            ),
                          ),
                          onPressed: () => context.push(
                            '/lessons/${widget.lessonId}/exercises',
                          ),
                          icon: const Icon(Icons.quiz_rounded, size: 18),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Défis QCM →', maxLines: 1),
                          ),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Leçon')),
        body: const AppLoadingView(message: 'Chargement de la leçon...'),
      );
    }

    if (_error != null || _lesson == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Leçon')),
        body: AppErrorView(
          message: _error ?? 'Leçon introuvable.',
          onRetry: _loadLessonCacheFirst,
        ),
      );
    }

    final lesson = _lesson!;
    if (_sections.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(lesson.title)),
        body: const AppEmptyView(
          title: 'Contenu indisponible',
          subtitle: 'Cette leçon ne contient aucune section pour le moment.',
        ),
      );
    }

    final domainAccent = DomainBadge.colorFor(lesson.domainCode);
    final mdStyle = _markdownStyle(context, domainAccent);
    final cardsMode = _isCardsMode(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          lesson.trackTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.text.titleSmall?.copyWith(
            color: context.palette.textMuted,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Sommaire de la leçon',
            icon: const Icon(Icons.toc_rounded),
            onPressed: () => _showTableOfContents(context, cardsMode),
          ),
        ],
      ),
      body: Column(
        children: [
          ProgressBar(value: _scrollRatio, height: 4, color: domainAccent),
          _buildReadingModeSwitch(cardsMode),
          Expanded(
            child: cardsMode
                ? _buildCardsModeBody(context, lesson, mdStyle, domainAccent)
                : SingleChildScrollView(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg - 4,
                      vertical: AppSpacing.md,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 740),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildLessonHeaderMeta(lesson, domainAccent),
                            const SizedBox(height: AppSpacing.lg),
                            for (var i = 0; i < _sections.length; i++) ...[
                              Container(
                                key: i < _sectionKeys.length
                                    ? _sectionKeys[i]
                                    : null,
                                child: _buildSectionBlock(
                                  context,
                                  _sections[i],
                                  mdStyle,
                                  domainAccent,
                                ),
                              ),
                              if (i < _sections.length - 1) ...[
                                const SizedBox(height: AppSpacing.lg),
                                if (_sections[i].sectionType !=
                                    SectionType.TITLE)
                                  const Divider(),
                                if (_sections[i].sectionType !=
                                    SectionType.TITLE)
                                  const SizedBox(height: AppSpacing.lg),
                              ],
                            ],
                            const SizedBox(height: AppSpacing.xl),
                            _buildCompletionCard(context),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  void _showTableOfContents(BuildContext context, bool cardsMode) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.72,
            ),
            child: ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.lg,
            ),
            itemCount: _sections.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, index) {
              final section = _sections[index];
              return ListTile(
                leading: CircleAvatar(
                  radius: 14,
                  backgroundColor: AppColors.brand.withValues(alpha: 0.12),
                  child: Text(
                    '${index + 1}',
                    style: context.text.labelSmall
                        ?.copyWith(color: AppColors.brand),
                  ),
                ),
                title: Text(section.title),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  if (cardsMode) {
                    _pageController.animateToPage(
                      index,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                    );
                  } else if (index < _sectionKeys.length) {
                    final target = _sectionKeys[index].currentContext;
                    if (target != null) {
                      Scrollable.ensureVisible(
                        target,
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  }
                },
              );
            },
            ),
          ),
        );
      },
    );
  }
}

class _CalloutBox extends StatelessWidget {
  final String title;
  final Color color;
  final IconData icon;
  final Widget child;

  const _CalloutBox({
    required this.title,
    required this.color,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border(
          left: BorderSide(color: color, width: 4),
          top: BorderSide(color: color.withValues(alpha: 0.25)),
          right: BorderSide(color: color.withValues(alpha: 0.25)),
          bottom: BorderSide(color: color.withValues(alpha: 0.25)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: context.text.labelSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          child,
        ],
      ),
    );
  }
}

class _ArchitectureFlowCard extends StatelessWidget {
  final List<String> steps;
  final Color accentColor;

  const _ArchitectureFlowCard({
    required this.steps,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).width < 460;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: accentColor.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.account_tree_rounded,
                size: 16,
                color: accentColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'FLUX D\'ARCHITECTURE',
                  style: context.text.labelSmall?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm + 4),
          if (isCompact)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < steps.length; i++) ...[
                  _FlowNodePill(
                    index: i + 1,
                    label: steps[i],
                    accentColor: accentColor,
                  ),
                  if (i < steps.length - 1)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Center(
                        child: Icon(
                          Icons.arrow_downward_rounded,
                          size: 18,
                          color: accentColor,
                        ),
                      ),
                    ),
                ],
              ],
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (var i = 0; i < steps.length; i++) ...[
                  _FlowNodePill(
                    index: i + 1,
                    label: steps[i],
                    accentColor: accentColor,
                  ),
                  if (i < steps.length - 1)
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 18,
                      color: accentColor,
                    ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _FlowNodePill extends StatelessWidget {
  final int index;
  final String label;
  final Color accentColor;

  const _FlowNodePill({
    required this.index,
    required this.label,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: accentColor.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Text(
              '$index',
              style: context.text.labelSmall?.copyWith(
                fontSize: 10.5,
                color: accentColor,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: context.text.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IdePreElementBuilder extends MarkdownElementBuilder {
  final bool isDiagramSection;

  _IdePreElementBuilder({this.isDiagramSection = false});

  @override
  Widget? visitElementAfter(element, TextStyle? preferredStyle) {
    final code = element.textContent.trimRight();
    if (code.isEmpty) return null;

    String? explicitLang;
    try {
      final children = element.children;
      if (children != null && children.isNotEmpty) {
        final first = children.first as dynamic;
        final attrs = first.attributes as Map<String, String>?;
        final cls = attrs?['class'];
        if (cls != null && cls.startsWith('language-')) {
          explicitLang = cls.substring('language-'.length).trim();
        }
      }
    } catch (_) {}

    if (explicitLang == null && isDiagramSection) {
      final inferred = IdeCodeBlock.inferLanguage(code);
      if (inferred == 'CODE') {
        explicitLang = 'SCHÉMA';
      }
    }

    return IdeCodeBlock(
      code: code,
      language: explicitLang,
    );
  }
}

class _CodeComparisonCard extends StatefulWidget {
  final String badMarkdown;
  final String goodMarkdown;
  final MarkdownStyleSheet mdStyle;

  const _CodeComparisonCard({
    required this.badMarkdown,
    required this.goodMarkdown,
    required this.mdStyle,
  });

  @override
  State<_CodeComparisonCard> createState() => _CodeComparisonCardState();
}

class _CodeComparisonCardState extends State<_CodeComparisonCard> {
  bool _showGood = true;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: palette.surfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: (_showGood ? AppColors.success : AppColors.error)
              .withValues(alpha: 0.4),
        ),
      ),
      padding: const EdgeInsets.all(AppSpacing.sm + 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Text('❌ À éviter'),
                  selected: !_showGood,
                  onSelected: (_) => setState(() => _showGood = false),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: ChoiceChip(
                  label: const Text('✅ Code propre'),
                  selected: _showGood,
                  onSelected: (_) => setState(() => _showGood = true),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          MarkdownBody(
            data: _showGood ? widget.goodMarkdown : widget.badMarkdown,
            selectable: true,
            styleSheet: widget.mdStyle,
            builders: {'pre': _IdePreElementBuilder()},
          ),
        ],
      ),
    );
  }
}

class _InterviewCalloutCard extends StatelessWidget {
  final String markdown;
  final MarkdownStyleSheet mdStyle;

  const _InterviewCalloutCard({
    required this.markdown,
    required this.mdStyle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.brand.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.brand.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.mic_rounded, size: 18, color: AppColors.brand),
              const SizedBox(width: AppSpacing.xs + 2),
              Text(
                'Question d’entretien technique',
                style: context.text.titleSmall?.copyWith(
                  color: AppColors.brand,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          MarkdownBody(
            data: markdown,
            selectable: true,
            styleSheet: mdStyle,
          ),
        ],
      ),
    );
  }
}

class _InlineCheckCard extends ConsumerStatefulWidget {
  final Exercise exercise;

  const _InlineCheckCard({required this.exercise});

  @override
  ConsumerState<_InlineCheckCard> createState() => _InlineCheckCardState();
}

class _InlineCheckCardState extends ConsumerState<_InlineCheckCard> {
  int? _selectedOptionId;
  EvaluationResult? _result;
  bool _submitting = false;

  Future<void> _submit(int optionId) async {
    if (_submitting || _result != null) return;
    HapticFeedback.selectionClick();
    setState(() {
      _selectedOptionId = optionId;
      _submitting = true;
    });
    try {
      final res = await ref.read(practiceServiceProvider).submitAnswer(
            exerciseId: widget.exercise.id,
            selectedOptionId: optionId,
            confidenceLevel: 2,
          );
      if (mounted) {
        setState(() {
          _result = res;
          _submitting = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ex = widget.exercise;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.streak.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.streak.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt_rounded, size: 18, color: AppColors.streak),
              const SizedBox(width: 6),
              Text(
                'Micro-vérification rapide',
                style: context.text.titleSmall?.copyWith(
                  color: AppColors.streak,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs + 2),
          Text(ex.question, style: context.text.bodyMedium),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final opt in ex.options)
                ChoiceChip(
                  label: Text(opt.text),
                  selected: _selectedOptionId == opt.id,
                  onSelected:
                      _result == null ? (_) => _submit(opt.id) : null,
                ),
            ],
          ),
          if (_submitting) ...[
            const SizedBox(height: AppSpacing.xs),
            const LinearProgressIndicator(),
          ],
          if (_result != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              _result!.correct
                  ? '✅ ${_result!.optionFeedback ?? _result!.explanation}'
                  : '❌ ${_result!.optionFeedback ?? _result!.explanation}',
              style: context.text.bodySmall?.copyWith(
                color: _result!.correct ? AppColors.success : AppColors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
