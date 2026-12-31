import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/api_response.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ide_code_block.dart';
import '../../../core/widgets/inline_rich_text.dart';
import '../../../core/widgets/responsive_markdown_body.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui.dart';
import '../../home/screens/home_screen.dart';
import '../../practice/models/practice_models.dart';
import '../../practice/screens/exercises_screen.dart';
import '../../practice/screens/progress_screen.dart';
import '../models/lesson_models.dart';
import 'tracks_screen.dart';

class ChapterExamScreen extends ConsumerStatefulWidget {
  final int chapterLevel;

  const ChapterExamScreen({
    super.key,
    required this.chapterLevel,
  });

  @override
  ConsumerState<ChapterExamScreen> createState() => _ChapterExamScreenState();
}

class _ChapterExamScreenState extends ConsumerState<ChapterExamScreen> {
  static const _letters = ['A', 'B', 'C', 'D', 'E', 'F'];

  bool _isLoading = true;
  bool _isStarting = false;
  bool _isSubmitting = false;
  String? _error;

  ChapterExamStatusDetail? _statusDetail;
  ChapterExamStartData? _examData;
  ChapterExamSubmitResult? _submitResult;

  int _currentIndex = 0;
  final Map<int, int> _selectedOptionByExId = {};
  final Map<int, List<int>> _orderedIdsByExId = {};

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  Future<void> _loadStatus() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final status = await ref
          .read(examServiceProvider)
          .getChapterExamStatus(widget.chapterLevel);
      if (!mounted) return;
      setState(() {
        _statusDetail = status;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = userFriendlyError(e);
        _isLoading = false;
      });
    }
  }

  Future<void> _startExam() async {
    setState(() {
      _isStarting = true;
      _error = null;
    });
    try {
      final data = await ref
          .read(examServiceProvider)
          .startChapterExam(widget.chapterLevel);
      if (!mounted) return;
      setState(() {
        _examData = data;
        _submitResult = null;
        _currentIndex = 0;
        _selectedOptionByExId.clear();
        _orderedIdsByExId.clear();
        _isStarting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isStarting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(userFriendlyError(e))),
      );
      await _loadStatus();
    }
  }

  Future<void> _submitExam() async {
    final exam = _examData;
    if (exam == null) return;
    setState(() => _isSubmitting = true);
    try {
      final answers = exam.questions.map((q) {
        final isOrder = q.type == ExerciseType.SHORT_CHALLENGE;
        return <String, dynamic>{
          'exerciseId': q.id,
          if (!isOrder && _selectedOptionByExId[q.id] != null)
            'selectedOptionId': _selectedOptionByExId[q.id],
          if (isOrder && _orderedIdsByExId[q.id] != null)
            'orderedOptionIds': _orderedIdsByExId[q.id],
        };
      }).toList();

      final result = await ref.read(examServiceProvider).submitChapterExam(
            level: widget.chapterLevel,
            attemptId: exam.attemptId,
            answers: answers,
          );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      ref.invalidate(todayLessonProvider);
      ref.read(homeBootstrapProvider.notifier).refresh();
      ref.read(tracksNotifierProvider.notifier).loadTracks();
      ref.read(progressSummaryProvider.notifier).refresh();
      try {
        final updatedProfile = await ref.read(authServiceProvider).getMe();
        if (mounted) {
          ref.read(currentUserProvider.notifier).state = updatedProfile;
        }
      } catch (_) {}

      setState(() {
        _submitResult = result;
        _isSubmitting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(userFriendlyError(e))),
      );
    }
  }

  bool _isQuestionAnswered(Exercise q) {
    if (q.type == ExerciseType.SHORT_CHALLENGE) {
      final list = _orderedIdsByExId[q.id];
      return list != null && list.length == q.options.length;
    }
    return _selectedOptionByExId[q.id] != null;
  }

  Future<void> _confirmLeaveIfActive() async {
    final isActive = _examData != null && _submitResult == null;
    if (!isActive) {
      if (mounted) context.pop();
      return;
    }
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quitter l’examen en cours ?'),
        content: const Text(
          'Votre tentative reste active avec exactement les mêmes 15 questions lorsque vous reviendrez.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Continuer l’examen'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Quitter'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final isActiveExam = _examData != null && _submitResult == null;

    return PopScope(
      canPop: !isActiveExam,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && isActiveExam) {
          _confirmLeaveIfActive();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('Examen · Chapitre ${widget.chapterLevel}'),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: _confirmLeaveIfActive,
          ),
        ),
        body: _isLoading
            ? const AppLoadingView(message: 'Chargement de l’examen...')
            : _error != null
                ? AppErrorView(message: _error!, onRetry: _loadStatus)
                : _submitResult != null
                    ? _buildResultView(context, tokens, _submitResult!)
                    : _examData != null
                        ? _buildActiveExam(context, tokens, _examData!)
                        : _buildBriefingView(context, tokens, _statusDetail!),
      ),
    );
  }

  Widget _buildBriefingView(
    BuildContext context,
    AppThemeTokens tokens,
    ChapterExamStatusDetail detail,
  ) {
    final isLocked = detail.status == ChapterExamStatus.LOCKED;
    final isCooldown = detail.status == ChapterExamStatus.COOLDOWN;
    final isPassed = detail.status == ChapterExamStatus.PASSED;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            SurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconTile(
                        icon: isLocked
                            ? Icons.lock_rounded
                            : isCooldown
                                ? Icons.hourglass_top_rounded
                                : isPassed
                                    ? Icons.verified_rounded
                                    : Icons.workspace_premium_rounded,
                        color: isLocked
                            ? tokens.textMuted
                            : isCooldown
                                ? tokens.warning
                                : tokens.brandBright,
                        size: 46,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Examen final · Chapitre ${detail.chapterLevel}',
                              style: context.text.titleLarge,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              detail.chapterTitle,
                              style: context.text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      TagPill(
                        label: '${detail.questionCount} questions',
                        color: tokens.brandBright,
                      ),
                      TagPill(
                        label: 'Seuil : ≥ ${detail.requiredScorePercent} %',
                        color: tokens.brand,
                      ),
                      TagPill(
                        label: '+50 Beans & Badge',
                        color: tokens.success,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (isLocked)
                    Text(
                      'Terminez toutes les leçons du chapitre (${detail.completedLessons}/${detail.totalLessons} validées) pour débloquer cet examen.',
                      style: context.text.bodyMedium,
                    )
                  else if (isCooldown)
                    Text(
                      'Dernier score : ${detail.lastScorePercent ?? 0} % (< ${detail.requiredScorePercent} %). Nouvelle tentative disponible demain à 00h00 avec de nouvelles questions.',
                      style: context.text.bodyMedium,
                    )
                  else if (isPassed)
                    Text(
                      'Examen déjà validé (${detail.lastScorePercent ?? 70} %) ! Le chapitre suivant est débloqué. Vous pouvez repasser l’épreuve pour vous entraîner.',
                      style: context.text.bodyMedium,
                    )
                  else
                    const Text(
                      'Épreuve en conditions réelles : 15 questions tirées sur l’ensemble du chapitre, sans correction immédiate avant la fin. Un score ≥ 70 % débloque le chapitre suivant, allume votre flamme du jour et débloque votre badge.',
                    ),
                ],
              ),
            ),
            if (detail.badge != null) ...[
              const SizedBox(height: AppSpacing.md),
              SurfaceCard(
                child: Row(
                  children: [
                    IconTile(
                      icon: Icons.military_tech_rounded,
                      color: detail.badge!.unlocked
                          ? tokens.brandBright
                          : tokens.textMuted,
                      size: 40,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            detail.badge!.title,
                            style: context.text.titleSmall,
                          ),
                          Text(
                            detail.badge!.subtitle,
                            style: context.text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    TagPill(
                      label: detail.badge!.unlocked ? 'Débloqué' : 'À gagner',
                      color: detail.badge!.unlocked
                          ? tokens.success
                          : tokens.brand,
                    ),
                  ],
                ),
              ),
            ],
            if (detail.failedLessons.isNotEmpty && !isPassed) ...[
              const SizedBox(height: AppSpacing.md),
              const SectionHeader(title: 'Leçons à revoir en priorité'),
              for (final refLesson in detail.failedLessons) ...[
                SurfaceCard(
                  onTap: () => context.push('/lessons/${refLesson.lessonId}'),
                  child: Row(
                    children: [
                      IconTile(
                        icon: Icons.menu_book_rounded,
                        color: tokens.warning,
                        size: 36,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Text(
                          refLesson.title,
                          style: context.text.titleSmall,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: tokens.textMuted,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
            const SizedBox(height: AppSpacing.lg),
            if (!isLocked && !isCooldown)
              PrimaryButton(
                label: isPassed
                    ? 'Repasser pour réviser (15 Q)'
                    : 'Démarrer l’examen (15 Q)',
                icon: Icons.play_arrow_rounded,
                isLoading: _isStarting,
                onPressed: _startExam,
              )
            else
              OutlinedButton(
                onPressed: () => context.pop(),
                child: const Text('Retour au programme'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveExam(
    BuildContext context,
    AppThemeTokens tokens,
    ChapterExamStartData exam,
  ) {
    final q = exam.questions[_currentIndex];
    final isOrdering = q.type == ExerciseType.SHORT_CHALLENGE;
    final currentOrder = _orderedIdsByExId[q.id] ?? const <int>[];
    final selectedOptId = _selectedOptionByExId[q.id];
    final isLast = _currentIndex == exam.questions.length - 1;
    final answered = _isQuestionAnswered(q);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Question ${_currentIndex + 1} / ${exam.questions.length}',
                    style: AppTheme.monoStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: tokens.brand,
                    ),
                  ),
                  Text(
                    'Mode examen · Seuil ${exam.requiredScorePercent} %',
                    style: context.text.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (_currentIndex + 1) / exam.questions.length,
                  minHeight: 6,
                  backgroundColor: tokens.surfaceElevated,
                  valueColor: AlwaysStoppedAnimation<Color>(tokens.brand),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              ResponsiveMarkdownBody(
                data: sanitizeQuizMarkdown(q.question),
                styleSheet: MarkdownStyleSheet(
                  p: context.text.titleMedium?.copyWith(height: 1.45),
                ),
              ),
              if (q.codeSnippet != null && q.codeSnippet!.trim().isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                IdeCodeBlock(
                  code: q.codeSnippet!,
                  language: 'java',
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              if (isOrdering) ...[
                Text(
                  'Touchez les étapes dans le bon ordre (${currentOrder.length}/${q.options.length}) :',
                  style: context.text.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final opt in q.options) ...[
                  Builder(
                    builder: (_) {
                      final pos = currentOrder.indexOf(opt.id);
                      final selected = pos >= 0;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: SurfaceCard(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              final next = List<int>.from(currentOrder);
                              if (selected) {
                                next.remove(opt.id);
                              } else {
                                next.add(opt.id);
                              }
                              _orderedIdsByExId[q.id] = next;
                            });
                          },
                          borderColor:
                              selected ? tokens.brand : tokens.border,
                          child: Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: selected
                                      ? tokens.brand
                                      : tokens.surfaceElevated,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  selected ? '${pos + 1}' : '•',
                                  style: AppTheme.monoStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: selected
                                        ? tokens.onBrand
                                        : tokens.textMuted,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm + 4),
                              Expanded(
                                child: InlineRichText(
                                  text: opt.text,
                                  style: context.text.bodyMedium,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ] else ...[
                for (var i = 0; i < q.options.length; i++) ...[
                  Builder(
                    builder: (_) {
                      final opt = q.options[i];
                      final selected = selectedOptId == opt.id;
                      final letter = i < _letters.length ? _letters[i] : '${i + 1}';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: SurfaceCard(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _selectedOptionByExId[q.id] = opt.id;
                            });
                          },
                          borderColor:
                              selected ? tokens.brand : tokens.border,
                          color: selected
                              ? tokens.brand.withValues(alpha: 0.06)
                              : null,
                          child: Row(
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: selected
                                      ? tokens.brand
                                      : tokens.surfaceElevated,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  letter,
                                  style: AppTheme.monoStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: selected
                                        ? tokens.onBrand
                                        : tokens.textMuted,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm + 4),
                              Expanded(
                                child: InlineRichText(
                                  text: opt.text,
                                  style: context.text.bodyMedium,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                if (_currentIndex > 0) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() => _currentIndex--),
                      child: const Text('Précédent'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                Expanded(
                  flex: 2,
                  child: PrimaryButton(
                    label: isLast ? 'Terminer l’examen' : 'Question suivante',
                    isLoading: _isSubmitting,
                    onPressed: !answered
                        ? null
                        : isLast
                            ? _submitExam
                            : () => setState(() => _currentIndex++),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResultView(
    BuildContext context,
    AppThemeTokens tokens,
    ChapterExamSubmitResult res,
  ) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        SurfaceCard(
          borderColor: res.passed ? tokens.brand : tokens.error,
          child: Column(
            children: [
              IconTile(
                icon: res.passed
                    ? Icons.workspace_premium_rounded
                    : Icons.refresh_rounded,
                color: res.passed ? tokens.brandBright : tokens.error,
                size: 56,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                res.passed
                    ? 'Examen Chapitre ${res.chapterLevel} validé !'
                    : 'Score insuffisant (${res.scorePercent} %)',
                style: context.text.headlineSmall,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                '${res.correctCount} / ${res.totalCount} bonnes réponses · Seuil requis : ${res.requiredPercent} %',
                style: context.text.bodyMedium,
                textAlign: TextAlign.center,
              ),
              if (res.passed) ...[
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  alignment: WrapAlignment.center,
                  children: [
                    if (res.beansAwarded > 0)
                      TagPill(
                        label: res.beansMultiplier > 1.0
                            ? '+${res.beansAwarded} Beans (×${res.beansMultiplier})'
                            : '+${res.beansAwarded} Beans',
                        color: tokens.success,
                      ),
                    TagPill(
                      label: 'Flamme du jour allumée',
                      color: tokens.warning,
                    ),
                    if (res.unlockedNextChapterLevel != null)
                      TagPill(
                        label: 'Chapitre ${res.unlockedNextChapterLevel} débloqué',
                        color: tokens.brandBright,
                      ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Nouvelle tentative disponible demain à 00h00 avec 15 nouvelles questions.',
                  style: context.text.bodySmall?.copyWith(color: tokens.error),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
        if (res.passed && res.awardedBadge != null) ...[
          const SizedBox(height: AppSpacing.md),
          SurfaceCard(
            borderColor: tokens.brandBright,
            child: Row(
              children: [
                IconTile(
                  icon: Icons.military_tech_rounded,
                  color: tokens.brandBright,
                  size: 46,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Badge débloqué : ${res.awardedBadge!.title}',
                        style: context.text.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        res.awardedBadge!.subtitle,
                        style: context.text.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        if (!res.passed && res.failedLessons.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(title: 'Leçons ratées à revoir'),
          for (final l in res.failedLessons) ...[
            SurfaceCard(
              onTap: () => context.push('/lessons/${l.lessonId}'),
              child: Row(
                children: [
                  IconTile(
                    icon: Icons.menu_book_rounded,
                    color: tokens.warning,
                    size: 38,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(l.title, style: context.text.titleSmall),
                  ),
                  Icon(Icons.chevron_right_rounded, color: tokens.textMuted),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
        const SizedBox(height: AppSpacing.lg),
        const SectionHeader(title: 'Bilan détaillé'),
        for (var i = 0; i < res.questionResults.length; i++) ...[
          Builder(
            builder: (_) {
              final qr = res.questionResults[i];
              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: SurfaceCard(
                  borderColor: qr.correct ? tokens.success : tokens.error,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            qr.correct
                                ? Icons.check_circle_rounded
                                : Icons.cancel_rounded,
                            color: qr.correct ? tokens.success : tokens.error,
                            size: 18,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Q${i + 1}${qr.lessonTitle != null ? ' · ${qr.lessonTitle}' : ''}',
                              style: context.text.labelMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      InlineRichText(
                        text: qr.question,
                        style: context.text.bodyMedium,
                      ),
                      if (qr.explanation != null &&
                          qr.explanation!.trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        InlineRichText(
                          text: qr.explanation!,
                          style: context.text.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ],
        const SizedBox(height: AppSpacing.md),
        PrimaryButton(
          label: 'Retour au programme',
          onPressed: () => context.pop(),
        ),
        if (res.passed) ...[
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(
            onPressed: () => context.go('/profile'),
            child: const Text('Voir mes badges sur le profil'),
          ),
        ],
      ],
    );
  }
}
