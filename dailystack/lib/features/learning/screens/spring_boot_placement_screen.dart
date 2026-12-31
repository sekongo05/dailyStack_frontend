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

class SpringBootPlacementScreen extends ConsumerStatefulWidget {
  const SpringBootPlacementScreen({super.key});

  @override
  ConsumerState<SpringBootPlacementScreen> createState() =>
      _SpringBootPlacementScreenState();
}

class _SpringBootPlacementScreenState
    extends ConsumerState<SpringBootPlacementScreen> {
  static const _letters = ['A', 'B', 'C', 'D', 'E', 'F'];

  bool _isLoading = true;
  bool _isStarting = false;
  bool _isSubmitting = false;
  String? _error;

  PlacementTestStatusDetail? _statusDetail;
  PlacementTestStartData? _startData;
  PlacementTestSubmitResult? _submitResult;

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
          .getSpringBootPlacementStatus();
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

  Future<void> _startTest() async {
    setState(() {
      _isStarting = true;
      _error = null;
    });
    try {
      final data =
          await ref.read(examServiceProvider).startSpringBootPlacement();
      if (!mounted) return;
      setState(() {
        _startData = data;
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

  Future<void> _submitTest() async {
    final test = _startData;
    if (test == null) return;
    setState(() => _isSubmitting = true);
    try {
      final answers = test.questions.map((q) {
        final isOrder = q.type == ExerciseType.SHORT_CHALLENGE;
        return <String, dynamic>{
          'exerciseId': q.id,
          if (!isOrder && _selectedOptionByExId[q.id] != null)
            'selectedOptionId': _selectedOptionByExId[q.id],
          if (isOrder && _orderedIdsByExId[q.id] != null)
            'orderedOptionIds': _orderedIdsByExId[q.id],
        };
      }).toList();

      final result =
          await ref.read(examServiceProvider).submitSpringBootPlacement(
                attemptId: test.attemptId,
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
    final isActive = _startData != null && _submitResult == null;
    if (!isActive) {
      if (mounted) context.pop();
      return;
    }
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quitter le Test Global ?'),
        content: const Text(
          'Votre session reste enregistrée avec exactement les mêmes 20 questions lorsque vous reviendrez.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Continuer le test'),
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
    final isActiveTest = _startData != null && _submitResult == null;

    return PopScope(
      canPop: !isActiveTest,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && isActiveTest) {
          _confirmLeaveIfActive();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Test Global · Accès Spring Boot'),
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: _confirmLeaveIfActive,
          ),
        ),
        body: _isLoading
            ? const AppLoadingView(message: 'Chargement du test global...')
            : _error != null
                ? AppErrorView(message: _error!, onRetry: _loadStatus)
                : _submitResult != null
                    ? _buildResultView(context, tokens, _submitResult!)
                    : _startData != null
                        ? _buildActiveTest(context, tokens, _startData!)
                        : _buildBriefingView(context, tokens, _statusDetail!),
      ),
    );
  }

  Widget _buildBriefingView(
    BuildContext context,
    AppThemeTokens tokens,
    PlacementTestStatusDetail detail,
  ) {
    final isCooldown = detail.status == PlacementTestStatus.COOLDOWN;
    final isUnlocked = detail.status == PlacementTestStatus.PASSED ||
        detail.status == PlacementTestStatus.ALREADY_UNLOCKED;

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
                        icon: isCooldown
                            ? Icons.hourglass_top_rounded
                            : isUnlocked
                                ? Icons.verified_rounded
                                : Icons.rocket_launch_rounded,
                        color: isCooldown
                            ? tokens.warning
                            : isUnlocked
                                ? tokens.success
                                : tokens.brandBright,
                        size: 46,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Passerelle Java → Spring Boot',
                              style: context.text.titleLarge,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Classes, interfaces, collections, exceptions & annotations',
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
                        label: '${detail.questionCount} questions rigoureuses',
                        color: tokens.brandBright,
                      ),
                      TagPill(
                        label: 'Seuil : ≥ ${detail.requiredScorePercent} %',
                        color: tokens.brand,
                      ),
                      TagPill(
                        label: 'Délai échec : ${detail.cooldownDaysOnFail} jours',
                        color: tokens.warning,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (isUnlocked)
                    Text(
                      'Spring Boot (Chapitre 3) est déjà débloqué sur votre parcours !',
                      style: context.text.bodyMedium,
                    )
                  else if (isCooldown)
                    Text(
                      'Dernier score : ${detail.lastScorePercent ?? 0} % (< ${detail.requiredScorePercent} %). Prochaine tentative disponible le ${detail.nextRetryDate ?? "dans 3 jours"}. Vous pouvez continuer votre parcours Java en attendant.',
                      style: context.text.bodyMedium,
                    )
                  else
                    const Text(
                      'Vous maîtrisez déjà Java ? Réussissez au moins 70 % (14/20) à ce test rigoureux pour débloquer immédiatement le Chapitre 3 (Spring Boot) dès BE-3-01, gagner le badge « Passeport Spring Boot » et +50 Beans.',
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
                      icon: Icons.rocket_launch_rounded,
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
                      label: detail.badge!.unlocked ? 'Débloqué' : '+50 Beans',
                      color: detail.badge!.unlocked
                          ? tokens.success
                          : tokens.brand,
                    ),
                  ],
                ),
              ),
            ],
            if (detail.weakTopics.isNotEmpty && !isUnlocked) ...[
              const SizedBox(height: AppSpacing.md),
              const SectionHeader(title: 'Thèmes Java à consolider'),
              SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final topic in detail.weakTopics) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Icon(
                              Icons.circle,
                              size: 7,
                              color: tokens.warning,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                topic,
                                style: context.text.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            if (!isCooldown && !isUnlocked)
              PrimaryButton(
                label: 'Démarrer le Test Global (20 Q)',
                icon: Icons.play_arrow_rounded,
                isLoading: _isStarting,
                onPressed: _startTest,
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

  Widget _buildActiveTest(
    BuildContext context,
    AppThemeTokens tokens,
    PlacementTestStartData test,
  ) {
    final q = test.questions[_currentIndex];
    final isOrdering = q.type == ExerciseType.SHORT_CHALLENGE;
    final currentOrder = _orderedIdsByExId[q.id] ?? const <int>[];
    final selectedOptId = _selectedOptionByExId[q.id];
    final isLast = _currentIndex == test.questions.length - 1;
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
                    'Question ${_currentIndex + 1} / ${test.questions.length}',
                    style: AppTheme.monoStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: tokens.brand,
                    ),
                  ),
                  Text(
                    'Seuil : ${test.requiredScorePercent} %',
                    style: context.text.bodySmall,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (_currentIndex + 1) / test.questions.length,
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
                    label: isLast ? 'Valider le Test Global' : 'Question suivante',
                    isLoading: _isSubmitting,
                    onPressed: !answered
                        ? null
                        : isLast
                            ? _submitTest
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
    PlacementTestSubmitResult res,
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
                    ? Icons.rocket_launch_rounded
                    : Icons.refresh_rounded,
                color: res.passed ? tokens.brandBright : tokens.error,
                size: 56,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                res.passed
                    ? 'Spring Boot débloqué !'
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
                      label: 'Chapitre 3 débloqué',
                      color: tokens.brandBright,
                    ),
                    TagPill(
                      label: 'Flamme du jour allumée',
                      color: tokens.warning,
                    ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Prochaine tentative disponible dans 3 jours (${res.nextRetryDate ?? ""}). Vous pouvez poursuivre votre parcours Java normalement.',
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
                  icon: Icons.rocket_launch_rounded,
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
        if (!res.passed && res.weakTopics.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(title: 'Thèmes Java à travailler'),
          SurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final t in res.weakTopics)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text('• $t', style: context.text.bodyMedium),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(
          label: res.passed ? 'Commencer Spring Boot' : 'Retour au programme',
          onPressed: () => context.pop(),
        ),
      ],
    );
  }
}
