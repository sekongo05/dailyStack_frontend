import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/api_response.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/domain_badge.dart';
import '../../../core/widgets/ide_code_block.dart';
import '../../../core/widgets/inline_rich_text.dart';
import '../../../core/widgets/responsive_markdown_body.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui.dart';
import '../../practice/models/practice_models.dart';
import '../models/lesson_models.dart';
import '../widgets/lesson_reading_blocks.dart';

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
  List<LessonStepGroup> _steps = [];
  List<GlobalKey> _stepKeys = [];
  final Set<int> _visitedStepIndices = <int>{0};
  Exercise? _inlineExercise;
  double _scrollRatio = 0.0;
  int _currentCardIndex = 0;
  String _readingModePreference = 'cards'; // 'cards' | 'scroll'
  bool _isLoading = true;
  bool _isCompleted = false;
  bool _rereadRequired = false;
  bool _completingReread = false;
  bool _staleLessonNotFound = false;
  String? _error;

  int get _effectiveLessonId => _lesson?.id ?? widget.lessonId;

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
    final ratio = _steps.length <= 1
        ? 1.0
        : (index / (_steps.length - 1)).clamp(0.0, 1.0);
    setState(() {
      _currentCardIndex = index;
      _visitedStepIndices.add(index);
      _scrollRatio = ratio;
    });
    _scheduleProgressSave();
  }

  Future<void> _openQuiz() async {
    if (_completingReread) return;
    if (_rereadRequired) {
      final isCards = _readingModePreference != 'scroll';
      final rereadDone = isCards
          ? _visitedStepIndices.length >= _steps.length
          : _scrollRatio >= 0.85;
      if (!rereadDone) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Parcourez toute la leçon avant de repasser le test.',
              ),
            ),
          );
        return;
      }
      setState(() => _completingReread = true);
      try {
        await ref.read(lessonServiceProvider).completeReread(_effectiveLessonId);
        if (mounted) {
          setState(() => _rereadRequired = false);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(userFriendlyError(e))),
          );
        }
        return;
      } finally {
        if (mounted) {
          setState(() => _completingReread = false);
        }
      }
    }
    if (!mounted) return;
    await context.push('/lessons/$_effectiveLessonId/exercises');
    await _loadLessonCacheFirst();
  }

  Future<void> _toggleReadingMode() async {
    HapticFeedback.selectionClick();
    final nextMode = _readingModePreference == 'cards' ? 'scroll' : 'cards';
    setState(() => _readingModePreference = nextMode);
    try {
      await ref.read(localDatabaseProvider).setMetadata(_readingModeKey, nextMode);
    } catch (_) {}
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
        _readingModePreference = savedMode!;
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
      } on ApiException catch (e) {
        if (e.statusCode == 404) {
          await localDb.removeCachedLesson(widget.lessonId);
          final code = cached.curriculumCode;
          if (code != null && code.isNotEmpty) {
            try {
              final byCode = await ref
                  .read(lessonServiceProvider)
                  .getLessonByCode(code);
              await localDb.cacheLessons([byCode]);
              if (mounted) {
                _applyLoadedLesson(byCode, preserveViewport: true);
                unawaited(_loadInlineCheck());
              }
              return;
            } catch (_) {}
          }
          if (mounted) {
            setState(() {
              _staleLessonNotFound = true;
              _lesson = null;
              _isLoading = false;
              _error =
                  'Cette leçon a été mise à jour ou déplacée. Retournez à l’accueil ou au parcours pour actualiser votre programme.';
            });
          }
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
        _error = userFriendlyError(e);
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
    final groupedSteps = groupLessonSections(sorted);
    final savedRatio =
        (detail.userProgress?.scrollOffsetRatio ?? 0.0).clamp(0.0, 1.0);
    final savedSectionIndex = sorted.isEmpty
        ? 0
        : (detail.userProgress?.lastReadSectionIndex ?? 0)
            .clamp(0, sorted.length - 1);
    final savedStepIndex = stepIndexForSection(groupedSteps, savedSectionIndex);

    if (!mounted) return;
    final wasRereadRequired = _rereadRequired;
    final needReread = detail.userProgress?.rereadRequired ?? false;
    final enteredReread = needReread && !wasRereadRequired;
    setState(() {
      _lesson = detail;
      _sections = sorted;
      _steps = groupedSteps;
      if (!preserveViewport || _stepKeys.length != groupedSteps.length) {
        _stepKeys = List.generate(groupedSteps.length, (_) => GlobalKey());
      }
      if (!preserveViewport || enteredReread) {
        _scrollRatio = needReread ? 0.0 : savedRatio;
        _currentCardIndex = needReread ? 0 : savedStepIndex;
        _visitedStepIndices
          ..clear()
          ..add(_currentCardIndex);
        _pageController.dispose();
        _pageController = PageController(initialPage: _currentCardIndex);
      }
      _rereadRequired = needReread;
      _isCompleted = _isCompleted ||
          detail.userProgress?.status == LessonProgressStatus.COMPLETED;
      _isLoading = false;
      _error = null;
    });
    _loadInlineCheck();

    if (enteredReread) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(0.0);
        }
      });
    } else if (!preserveViewport && savedRatio > 0) {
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
    if (_readingModePreference == 'cards' && _steps.isNotEmpty) {
      final safeStep = _currentCardIndex.clamp(0, _steps.length - 1);
      return _steps[safeStep].lastRawSectionIndex.clamp(0, _sections.length - 1);
    }
    return (_scrollRatio * (_sections.length - 1)).round().clamp(
          0,
          _sections.length - 1,
        );
  }

  Future<void> _saveProgress({bool markAsCompleted = false}) async {
    if (_sections.isEmpty || _staleLessonNotFound) return;

    final ratio = double.parse(
      (markAsCompleted ? 1.0 : _scrollRatio).toStringAsFixed(2),
    );
    final sectionIndex =
        markAsCompleted ? _sections.length - 1 : _estimatedSectionIndex();

    try {
      await ref.read(lessonServiceProvider).updateProgress(
            lessonId: _effectiveLessonId,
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
    } catch (e) {
      if (e is ApiException && e.statusCode == 404) {
        _staleLessonNotFound = true;
        await ref.read(localDatabaseProvider).removeCachedLesson(_effectiveLessonId);
        return;
      }
      await ref.read(offlineSyncProvider.notifier).queueProgress(
            lessonId: _effectiveLessonId,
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
              'Bravo ! Progrès sauvegardés sur votre appareil, envoi automatique dès que possible.',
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
        color: context.tokens.codeBackground,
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
    final flows = isIllustration
        ? const <List<String>>[]
        : _extractArchitectureFlows(
            cleaned,
            isIllustrationSection: false,
          );
    final segments = _segmentCallouts(cleaned);

    final builders = <String, MarkdownElementBuilder>{
      'pre': _IdePreElementBuilder(
        isDiagramSection: isIllustration,
        accentColor: domainAccent,
      ),
      'h4': EditorialSubheadingBuilder(
        accentColor: domainAccent,
        dividerColor: context.palette.border,
        textStyle: context.text.titleMedium,
      ),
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
              child: ResponsiveMarkdownBody(
                data: segments[i].content,
                selectable: true,
                styleSheet: mdStyle,
                builders: builders,
                accentColor: domainAccent,
              ),
            )
          else if (segments[i].kind == 'best')
            _CalloutBox(
              title: 'Bonne pratique recommandée',
              color: AppColors.success,
              icon: Icons.verified_rounded,
              child: ResponsiveMarkdownBody(
                data: segments[i].content,
                selectable: true,
                styleSheet: mdStyle,
                builders: builders,
                accentColor: domainAccent,
              ),
            )
          else
            ResponsiveMarkdownBody(
              data: segments[i].content,
              selectable: true,
              styleSheet: mdStyle,
              builders: builders,
              accentColor: domainAccent,
            ),
        ],
      ],
    );
  }

  Future<void> _loadInlineCheck() async {
    if (_staleLessonNotFound) return;
    try {
      final list = await ref
          .read(practiceServiceProvider)
          .getExercisesForLesson(_effectiveLessonId, inlineOnly: true);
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
    final cleanedEffectiveMd = _cleanSectionMarkdown(effectiveMd);
    final mdBuilders = <String, MarkdownElementBuilder>{
      'pre': _IdePreElementBuilder(
        isDiagramSection: section.sectionType == SectionType.ILLUSTRATIONS,
        accentColor: domainAccent,
      ),
      'h4': EditorialSubheadingBuilder(
        accentColor: domainAccent,
        dividerColor: context.palette.border,
        textStyle: context.text.titleMedium,
      ),
    };

    Widget body = const SizedBox.shrink();
    if (effectiveMd.isNotEmpty) {
      if (section.sectionType == SectionType.OBJECTIVES) {
        body = LessonObjectivesList(
          markdown: cleanedEffectiveMd,
          mdStyle: mdStyle,
          accentColor: color,
          builders: mdBuilders,
        );
      } else if (section.sectionType == SectionType.SUMMARY) {
        body = LessonTakeawaysChecklist(
          markdown: cleanedEffectiveMd,
          mdStyle: mdStyle,
          accentColor: color,
          builders: mdBuilders,
        );
      } else {
        body = _buildMarkdownWithCallouts(cleanSection, mdStyle, domainAccent);
      }
    }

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
      final tokens = context.tokens;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md + 2),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              tokens.brandSoft,
              tokens.surface,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(AppRadius.md + 2),
          border: Border(
            left: BorderSide(color: domainAccent, width: 4),
            top: BorderSide(color: domainAccent.withValues(alpha: 0.22)),
            right: BorderSide(color: domainAccent.withValues(alpha: 0.22)),
            bottom: BorderSide(color: domainAccent.withValues(alpha: 0.22)),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: domainAccent, size: 17),
                const SizedBox(width: 6),
                Text(
                  'POURQUOI C\'EST ESSENTIEL',
                  style: context.text.labelSmall?.copyWith(
                    color: domainAccent,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs + 4),
            fullBody,
          ],
        ),
      );
    }

    if (section.sectionType == SectionType.PRO_SCENARIO) {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(AppRadius.md + 2),
          border: Border.all(color: color.withValues(alpha: 0.25)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: false,
            tilePadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 4,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.md,
            ),
            leading: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    'Scénario type · Aller plus loin',
                    style: context.text.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TagPill(label: 'OPTIONNEL', color: color),
              ],
            ),
            subtitle: Text(
              'Appuyez pour afficher un exemple concret (+45 s)',
              style: context.text.bodySmall?.copyWith(
                color: context.tokens.textMuted,
              ),
            ),
            children: [fullBody],
          ),
        ),
      );
    }

    final isHighlightedCard = section.sectionType == SectionType.OBJECTIVES ||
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

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md + 2),
      decoration: BoxDecoration(
        color: context.tokens.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: context.tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          const SizedBox(height: AppSpacing.sm + 4),
          fullBody,
        ],
      ),
    );
  }

  Widget _buildLessonHeaderMeta(LessonDetail lesson, Color domainAccent) {
    final levelText = DailyLessonSummary.levelLabel(lesson.level);
    final humanPrereqs = cleanHumanPrerequisites(lesson.prerequisites);
    final keywordTags = (lesson.keywords ?? '')
        .split(RegExp(r'\s*,\s*'))
        .map((k) => k.trim())
        .where((k) => k.isNotEmpty)
        .take(3)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Java & Spring Boot  ·  $levelText  ·  ${lesson.estimatedMinutes} min',
              style: context.text.labelMedium?.copyWith(
                color: domainAccent,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (lesson.revisionDay)
              const TagPill(
                label: 'Révision',
                color: AppColors.warning,
                icon: Icons.auto_awesome_rounded,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm + 2),
        Text(lesson.title, style: context.text.headlineMedium),
        if (keywordTags.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final kw in keywordTags)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: context.tokens.surface,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: context.tokens.border),
                  ),
                  child: Text(
                    kw,
                    style: context.text.labelSmall?.copyWith(
                      color: context.tokens.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (humanPrereqs.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm + 4,
              vertical: AppSpacing.xs + 4,
            ),
            decoration: BoxDecoration(
              color: context.tokens.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: context.tokens.border),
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
                    'Prérequis : $humanPrereqs',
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

  Widget _buildCompletionCard(
    BuildContext context, {
    bool showActionButton = true,
  }) {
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
                      _isCompleted ? 'Leçon validée ✓' : 'Prêt pour le QCM',
                      style: context.text.titleMedium,
                    ),
                    Text(
                      _isCompleted
                          ? 'Vous avez validé cette leçon. Vous pouvez refaire le test pour consolider vos acquis.'
                          : 'Réussissez au moins 70 % du test (5/7) pour valider cette leçon et allumer votre flamme.',
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (showActionButton) ...[
            const SizedBox(height: AppSpacing.md),
            if (!_isCompleted)
              PrimaryButton(
                label: _rereadRequired
                    ? 'J’ai relu · Repasser le test'
                    : 'Passer le test pour valider',
                icon: Icons.quiz_rounded,
                onPressed: _openQuiz,
              )
            else
              OutlinedButton.icon(
                onPressed: _openQuiz,
                icon: const Icon(Icons.replay_rounded),
                label: const Text('Refaire le test'),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildScrollModeBody(
    BuildContext context,
    LessonDetail lesson,
    MarkdownStyleSheet mdStyle,
    Color domainAccent,
  ) {
    return SingleChildScrollView(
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
              if (_rereadRequired) ...[
                const _RereadBanner(accentColor: AppColors.warning),
                const SizedBox(height: AppSpacing.md),
              ],
              _buildLessonHeaderMeta(lesson, domainAccent),
              const SizedBox(height: AppSpacing.lg),
              for (var stepIdx = 0; stepIdx < _steps.length; stepIdx++) ...[
                if (stepIdx > 0) const SizedBox(height: AppSpacing.xl),
                Container(
                  key: stepIdx < _stepKeys.length ? _stepKeys[stepIdx] : null,
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: context.palette.border),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _steps[stepIdx].icon,
                        size: 16,
                        color: domainAccent,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'ÉTAPE ${stepIdx + 1} · ${_steps[stepIdx].title.toUpperCase()}',
                          style: context.text.labelSmall?.copyWith(
                            color: domainAccent,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                      Text(
                        '~${_steps[stepIdx].estimatedMinutes} min',
                        style: context.text.labelSmall?.copyWith(
                          color: context.palette.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                for (var sIdx = 0;
                    sIdx < _steps[stepIdx].sections.length;
                    sIdx++) ...[
                  if (sIdx > 0) const SizedBox(height: AppSpacing.lg),
                  _buildSectionBlock(
                    context,
                    _steps[stepIdx].sections[sIdx],
                    mdStyle,
                    domainAccent,
                  ),
                ],
              ],
              const SizedBox(height: AppSpacing.xl),
              _buildCompletionCard(context, showActionButton: true),
              const SizedBox(height: AppSpacing.xl),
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
    final safeIndex = _currentCardIndex.clamp(0, _steps.length - 1);
    final isFirst = safeIndex == 0;
    final isLast = safeIndex == _steps.length - 1;
    final activeStep = _steps[safeIndex];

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
                      for (var i = 0; i < _steps.length; i++)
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
                                right: i < _steps.length - 1 ? 6 : 0,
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
                  '~${activeStep.estimatedMinutes} min',
                  style: context.text.labelSmall?.copyWith(
                    color: context.palette.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: _steps.length,
            onPageChanged: _onCardPageChanged,
            itemBuilder: (context, index) {
              final step = _steps[index];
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
                          if (_rereadRequired) ...[
                            const _RereadBanner(accentColor: AppColors.warning),
                            const SizedBox(height: AppSpacing.md),
                          ],
                          _buildLessonHeaderMeta(lesson, domainAccent),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                        for (var sIdx = 0;
                            sIdx < step.sections.length;
                            sIdx++) ...[
                          if (sIdx > 0) const SizedBox(height: AppSpacing.lg),
                          _buildSectionBlock(
                            context,
                            step.sections[sIdx],
                            mdStyle,
                            domainAccent,
                          ),
                        ],
                        if (index == _steps.length - 1) ...[
                          const SizedBox(height: AppSpacing.xl),
                          _buildCompletionCard(context, showActionButton: false),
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
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(64, 48),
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
                      child: const Text('← Préc.'),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        '${safeIndex + 1} / ${_steps.length}',
                        textAlign: TextAlign.center,
                        style: context.text.labelLarge?.copyWith(
                          color: context.palette.textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    if (!isLast)
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: domainAccent,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(124, 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                          ),
                        ),
                        onPressed: () => _pageController.nextPage(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                        ),
                        child: const Text('Suivant →'),
                      )
                    else
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: domainAccent,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(128, 48),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                          ),
                        ),
                        onPressed: _openQuiz,
                        icon: const Icon(Icons.quiz_rounded, size: 18),
                        label: Text(
                          _isCompleted
                              ? 'Refaire test'
                              : _rereadRequired
                                  ? 'Repasser test'
                                  : 'Passer le test',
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
        body: const LessonSkeletonView(),
      );
    }

    if (_error != null || _lesson == null) {
      final lowerErr = (_error ?? '').toLowerCase();
      final isDailyGoalReached = lowerErr.contains('objectif du jour');
      final isLockedError = isDailyGoalReached || lowerErr.contains('verrouill');
      if (isLockedError) {
        return Scaffold(
          appBar: AppBar(
            title: Text(
              isDailyGoalReached ? 'Objectif du jour atteint' : 'Cours verrouillé',
            ),
          ),
          body: AppEmptyView(
            title: isDailyGoalReached
                ? 'Objectif du jour atteint'
                : 'Cours verrouillé',
            subtitle: isDailyGoalReached
                ? _error!
                : 'Terminez d’abord la leçon précédente pour débloquer ce cours.',
            icon: isDailyGoalReached
                ? Icons.schedule_rounded
                : Icons.lock_rounded,
            actionLabel: 'Retour au parcours',
            onAction: () => context.go('/learning'),
          ),
        );
      }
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
    final isCardsMode = _readingModePreference != 'scroll';
    final safeStepIndex = _steps.isEmpty
        ? 0
        : _currentCardIndex.clamp(0, _steps.length - 1);
    final appBarTitle = isCardsMode && _steps.isNotEmpty
        ? 'Étape ${safeStepIndex + 1} · ${_steps[safeStepIndex].title}'
        : lesson.title;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          appBarTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.text.titleSmall?.copyWith(
            color: context.palette.textMuted,
          ),
        ),
        actions: [
          IconButton(
            tooltip: isCardsMode
                ? 'Passer en mode article continu'
                : 'Passer en mode étapes',
            icon: Icon(
              isCardsMode
                  ? Icons.view_agenda_outlined
                  : Icons.style_outlined,
            ),
            onPressed: _toggleReadingMode,
          ),
          IconButton(
            tooltip: 'Taille du texte',
            icon: const Icon(Icons.text_fields_rounded),
            onPressed: () => _showTextSizeSheet(context),
          ),
          IconButton(
            tooltip: 'Sommaire de la leçon',
            icon: const Icon(Icons.toc_rounded),
            onPressed: () => _showTableOfContents(context, isCardsMode),
          ),
        ],
      ),
      body: isCardsMode
          ? _buildCardsModeBody(context, lesson, mdStyle, domainAccent)
          : Column(
              children: [
                ProgressBar(
                  value: _scrollRatio,
                  height: 4,
                  color: domainAccent,
                ),
                Expanded(
                  child: _buildScrollModeBody(
                    context,
                    lesson,
                    mdStyle,
                    domainAccent,
                  ),
                ),
              ],
            ),
    );
  }

  void _showTextSizeSheet(BuildContext context) {
    final presets = <(String label, double factor)>[
      ('Petit (90 %)', 0.9),
      ('Normal (100 %)', 1.0),
      ('Grand (115 %)', 1.15),
    ];
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        return Consumer(
          builder: (ctx, sheetRef, _) {
            final current = sheetRef.watch(textScaleFactorProvider);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.lg,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Confort de lecture',
                      style: ctx.text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    for (final preset in presets)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          (current - preset.$2).abs() < 0.02
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: (current - preset.$2).abs() < 0.02
                              ? AppColors.brand
                              : ctx.palette.textMuted,
                        ),
                        title: Text(preset.$1),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          sheetRef.read(textScaleFactorProvider.notifier).state =
                              preset.$2;
                          Navigator.of(sheetCtx).pop();
                        },
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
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
            itemCount: _steps.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, index) {
              final step = _steps[index];
              final isCurrent = cardsMode && index == _currentCardIndex;
              final isVisited =
                  (cardsMode && index < _currentCardIndex) || _isCompleted;
              return ListTile(
                tileColor: isCurrent
                    ? AppColors.brand.withValues(alpha: 0.08)
                    : null,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                leading: CircleAvatar(
                  radius: 14,
                  backgroundColor: isCurrent
                      ? AppColors.brand
                      : isVisited
                          ? AppColors.success.withValues(alpha: 0.14)
                          : AppColors.brand.withValues(alpha: 0.10),
                  child: isVisited && !isCurrent
                      ? const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: AppColors.success,
                        )
                      : Text(
                          '${index + 1}',
                          style: context.text.labelSmall?.copyWith(
                            color: isCurrent ? Colors.white : AppColors.brand,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
                title: Text(
                  step.title,
                  style: TextStyle(
                    fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                subtitle: Text(
                  '${step.subtitle} · ~${step.estimatedMinutes} min',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                    color: context.palette.textMuted,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  if (cardsMode) {
                    _pageController.animateToPage(
                      index,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                    );
                  } else if (index < _stepKeys.length) {
                    final target = _stepKeys[index].currentContext;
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
                fontSize: 11,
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
  final Color accentColor;

  _IdePreElementBuilder({
    this.isDiagramSection = false,
    this.accentColor = AppColors.brand,
  });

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
        return MentalDiagramCard(
          diagramText: code,
          accentColor: accentColor,
        );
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
          ResponsiveMarkdownBody(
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
          ResponsiveMarkdownBody(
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
          InlineRichText(
            text: ex.question,
            style: context.text.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: context.tokens.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          for (final opt in ex.options) ...[
            Builder(
              builder: (_) {
                final selected = _selectedOptionId == opt.id;
                final isRight = _result != null &&
                    (_result!.correctOptionId == opt.id ||
                        (selected && _result!.correct));
                final isWrong =
                    _result != null && selected && !_result!.correct;
                final borderColor = isRight
                    ? AppColors.success
                    : isWrong
                        ? AppColors.error
                        : selected
                            ? AppColors.brand
                            : context.tokens.border;
                final bgColor = isRight
                    ? AppColors.success.withValues(alpha: 0.08)
                    : isWrong
                        ? AppColors.error.withValues(alpha: 0.08)
                        : context.tokens.surface;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    onTap: _result == null ? () => _submit(opt.id) : null,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        border: Border.all(
                          color: borderColor,
                          width: (isRight || isWrong || selected) ? 1.4 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: InlineRichText(
                              text: opt.text,
                              style: context.text.bodyMedium,
                            ),
                          ),
                          if (isRight)
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 18,
                              color: AppColors.success,
                            )
                          else if (isWrong)
                            const Icon(
                              Icons.cancel_rounded,
                              size: 18,
                              color: AppColors.error,
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
          if (_submitting) ...[
            const SizedBox(height: AppSpacing.xs),
            const LinearProgressIndicator(),
          ],
          if (_result != null) ...[
            const SizedBox(height: AppSpacing.xs + 2),
            InlineRichText(
              text: _result!.correct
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

class _RereadBanner extends StatelessWidget {
  final Color accentColor;

  const _RereadBanner({required this.accentColor});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: accentColor.withValues(alpha: 0.45)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.menu_book_rounded, color: accentColor, size: 20),
          const SizedBox(width: AppSpacing.sm + 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Relecture obligatoire requise',
                  style: context.text.titleSmall?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Votre dernier score était inférieur à 70 %. Parcourez toutes les étapes de la leçon jusqu’au bout pour débloquer une nouvelle tentative.',
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
