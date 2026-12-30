import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/api_response.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ide_code_block.dart';
import '../../../core/widgets/responsive_markdown_body.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui.dart';
import '../../home/screens/home_screen.dart';
import '../../learning/screens/tracks_screen.dart';
import '../models/practice_models.dart';
import 'progress_screen.dart';

String sanitizeQuizMarkdown(String raw) {
  if (raw.isEmpty) return raw;
  return raw
      .replaceAll(r'\r\n', '\n')
      .replaceAll(r'\n', '\n')
      .replaceAll(r'\t', '  ')
      .replaceAll(r'\"', '"')
      .replaceAll(r'\times', '×')
      .replaceAll(r'\le', '≤')
      .replaceAll(r'\ge', '≥')
      .trim();
}

class ExercisesScreen extends ConsumerStatefulWidget {
  final int lessonId;
  final bool recoveryMode;

  const ExercisesScreen({
    super.key,
    required this.lessonId,
    this.recoveryMode = false,
  });

  @override
  ConsumerState<ExercisesScreen> createState() => _ExercisesScreenState();
}

class _ExercisesScreenState extends ConsumerState<ExercisesScreen> {
  static const _letters = ['A', 'B', 'C', 'D', 'E', 'F'];

  final TextEditingController _textController = TextEditingController();
  List<Exercise> _exercises = [];
  int _initialExerciseCount = 0;
  final Set<int> _masteredExerciseIds = {};
  int _currentIndex = 0;
  int? _selectedOptionId;
  final List<int> _selectedOrderIds = [];
  EvaluationResult? _result;
  int _earnedPoints = 0;
  int _correctCount = 0;
  bool _sessionFinished = false;
  bool _lessonValidated = false;
  bool _isValidatingLesson = false;
  bool _isLoading = true;
  bool _isSubmitting = false;
  LivesStatus? _livesStatus;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadExercises();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _loadExercises() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final service = ref.read(practiceServiceProvider);
      final results = await Future.wait([
        service.getExercisesForLesson(widget.lessonId),
        service.getLivesStatus().catchError((_) => const LivesStatus()),
      ]);
      final list = results[0] as List<Exercise>;
      final lives = results[1] as LivesStatus;
      final finalList = list.where((e) => !e.inlineCheck).toList();
      final activeExercises = finalList.isNotEmpty ? finalList : list;
      if (!mounted) return;
      setState(() {
        _exercises = activeExercises;
        _livesStatus = lives;
        _initialExerciseCount = activeExercises.length;
        _masteredExerciseIds.clear();
        _currentIndex = 0;
        _selectedOptionId = null;
        _selectedOrderIds.clear();
        _result = null;
        _earnedPoints = 0;
        _correctCount = 0;
        _sessionFinished = false;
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

  bool _isOrderingChallenge(Exercise exercise) {
    return exercise.type == ExerciseType.SHORT_CHALLENGE &&
        exercise.options.isNotEmpty;
  }

  void _toggleOrderedOption(int optionId) {
    if (_result != null) return;
    HapticFeedback.selectionClick();
    setState(() {
      if (_selectedOrderIds.contains(optionId)) {
        _selectedOrderIds.remove(optionId);
      } else {
        _selectedOrderIds.add(optionId);
      }
    });
  }

  void _resetOrder() {
    if (_result != null) return;
    HapticFeedback.lightImpact();
    setState(_selectedOrderIds.clear);
  }

  Future<void> _submit() async {
    final exercise = _exercises[_currentIndex];
    final hasOptions = exercise.options.isNotEmpty;
    final isOrdering = _isOrderingChallenge(exercise);

    if (isOrdering && _selectedOrderIds.length != exercise.options.length) {
      return;
    }
    if (!isOrdering && hasOptions && _selectedOptionId == null) return;
    if (!hasOptions && _textController.text.trim().isEmpty) return;

    setState(() => _isSubmitting = true);
    final selectedOpt = (!isOrdering && hasOptions) ? _selectedOptionId : null;
    final orderedIds = isOrdering ? List<int>.from(_selectedOrderIds) : null;
    final textAnswer = hasOptions ? null : _textController.text.trim();

    try {
      final result = await ref.read(practiceServiceProvider).submitAnswer(
            exerciseId: exercise.id,
            selectedOptionId: selectedOpt,
            orderedOptionIds: orderedIds,
            submittedText: textAnswer,
            confidenceLevel: 2,
            recoveryMode: widget.recoveryMode,
          );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      setState(() {
        _result = result;
        if (result.livesStatus != null) {
          _livesStatus = result.livesStatus;
        }
        if (result.correct) {
          if (_masteredExerciseIds.add(exercise.id)) {
            _earnedPoints += result.scoreEarned;
            _correctCount++;
          }
        } else {
          // Boucle de maîtrise : ré-enfile l'exercice raté en fin de séance s'il n'y est pas déjà
          final alreadyQueuedLater = _exercises
              .skip(_currentIndex + 1)
              .any((e) => e.id == exercise.id);
          if (!alreadyQueuedLater) {
            _exercises.add(exercise);
          }
        }
      });
    } catch (e) {
      if (e.toString().contains('LIVES_DEPLETED')) {
        if (!mounted) return;
        setState(() {
          _livesStatus = const LivesStatus(currentLives: 0);
        });
        return;
      }
      await ref.read(offlineSyncProvider.notifier).queueAttempt(
            exerciseId: exercise.id,
            selectedOptionId: selectedOpt,
            orderedOptionIds: orderedIds,
            submittedText: textAnswer,
            confidenceLevel: 2,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Données stockées localement - en attente de synchronisation',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _nextExercise() {
    if (_currentIndex < _exercises.length - 1) {
      setState(() {
        _currentIndex++;
        _selectedOptionId = null;
        _selectedOrderIds.clear();
        _textController.clear();
        _result = null;
      });
    } else {
      setState(() => _sessionFinished = true);
      _finalizeLessonIfPassed();
    }
  }

  Future<void> _finalizeLessonIfPassed() async {
    if (_initialExerciseCount == 0) return;
    final ratio = _correctCount / _initialExerciseCount;
    if (ratio < 0.60) return;

    setState(() => _isValidatingLesson = true);
    try {
      await ref.read(lessonServiceProvider).updateProgress(
            lessonId: widget.lessonId,
            lastReadSectionIndex: 7,
            scrollOffsetRatio: 1.0,
            markAsCompleted: true,
          );
      if (!mounted) return;
      ref.invalidate(todayLessonProvider);
      ref.read(homeBootstrapProvider.notifier).refresh();
      ref.read(tracksNotifierProvider.notifier).loadTracks();
      ref.read(progressSummaryProvider.notifier).refresh();
      setState(() => _lessonValidated = true);
    } catch (_) {
      await ref.read(offlineSyncProvider.notifier).queueProgress(
            lessonId: widget.lessonId,
            lastReadSectionIndex: 7,
            scrollOffsetRatio: 1.0,
            status: 'COMPLETED',
          );
      if (mounted) {
        setState(() => _lessonValidated = true);
      }
    } finally {
      if (mounted) {
        setState(() => _isValidatingLesson = false);
      }
    }
  }

  void _restartQuiz() {
    setState(() {
      _currentIndex = 0;
      _selectedOptionId = null;
      _selectedOrderIds.clear();
      _textController.clear();
      _result = null;
      _earnedPoints = 0;
      _correctCount = 0;
      _lessonValidated = false;
      _isValidatingLesson = false;
      _sessionFinished = false;
    });
  }

  (String label, Color color, IconData icon) _formatBadgeMeta(
    ExerciseType type,
  ) {
    return switch (type) {
      ExerciseType.CODE_SNIPPET => (
          'Diagnostic de code',
          AppColors.devops,
          Icons.terminal_rounded,
        ),
      ExerciseType.SHORT_CHALLENGE => (
          'Ordonner les étapes',
          AppColors.backend,
          Icons.format_list_numbered_rounded,
        ),
      ExerciseType.FILL_BLANK => (
          'Compléter le code',
          AppColors.brand,
          Icons.extension_rounded,
        ),
      ExerciseType.BUG_LINE => (
          'Chasse au bug',
          AppColors.warning,
          Icons.bug_report_outlined,
        ),
      ExerciseType.TRUE_FALSE => (
          'Vrai ou Faux',
          AppColors.success,
          Icons.flaky_rounded,
        ),
      _ => (
          'QCM Conceptuel',
          AppColors.brand,
          Icons.quiz_outlined,
        ),
    };
  }

  MarkdownStyleSheet _inlineMarkdownStyle(
    BuildContext context, {
    TextStyle? baseStyle,
    bool neutralizeEmphasis = false,
  }) {
    final pStyle = baseStyle ?? context.text.bodyLarge;
    return MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
      p: pStyle,
      pPadding: EdgeInsets.zero,
      strong: neutralizeEmphasis ? pStyle : null,
      code: pStyle?.copyWith(
        fontFamily: 'monospace',
        fontWeight: neutralizeEmphasis
            ? (pStyle.fontWeight ?? FontWeight.w400)
            : FontWeight.w600,
        backgroundColor: context.palette.surfaceAlt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Défis pratiques')),
        body: const ExercisesSkeletonView(),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Défis pratiques')),
        body: AppErrorView(message: _error!, onRetry: _loadExercises),
      );
    }

    if (_exercises.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Défis pratiques')),
        body: AppEmptyView(
          title: 'Aucun exercice disponible',
          subtitle: 'Cette leçon ne possède pas encore de défi pratique.',
          icon: Icons.quiz_outlined,
          onAction: () => context.pop(),
          actionLabel: 'Retour à la leçon',
        ),
      );
    }

    if (_sessionFinished) {
      return _buildSummaryScreen(context);
    }

    final exercise = _exercises[_currentIndex];
    final isOrdering = _isOrderingChallenge(exercise);
    final options = [...exercise.options]
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final isLast = _currentIndex == _exercises.length - 1;

    final canSubmit = _result == null &&
        !_isSubmitting &&
        (isOrdering
            ? _selectedOrderIds.length == options.length
            : (options.isNotEmpty
                ? _selectedOptionId != null
                : _textController.text.trim().isNotEmpty));

    final (formatLabel, formatColor, formatIcon) =
        _formatBadgeMeta(exercise.type);

    void selectOptionByIndex(int idx) {
      if (_result != null || isOrdering || idx >= options.length) return;
      HapticFeedback.selectionClick();
      setState(() => _selectedOptionId = options[idx].id);
    }

    if (!widget.recoveryMode &&
        _livesStatus != null &&
        _livesStatus!.isEmpty &&
        _result == null &&
        !exercise.inlineCheck) {
      return _buildFocusEnergyDepletedScreen(context, _livesStatus!);
    }

    final shouldConfirmExit =
        !_sessionFinished && (_currentIndex > 0 || _result != null);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final transitionDuration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 220);

    return PopScope(
      canPop: !shouldConfirmExit,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final confirmLeave = await showDialog<bool>(
          context: context,
          builder: (dialogCtx) => AlertDialog(
            title: const Text('Quitter le quiz ?'),
            content: const Text(
              'Votre progression sur cette série ne sera pas enregistrée.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(false),
                child: const Text('Continuer'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogCtx).pop(true),
                child: const Text('Quitter'),
              ),
            ],
          ),
        );
        if (confirmLeave == true && context.mounted) {
          context.pop();
        }
      },
      child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.digit1): () =>
            selectOptionByIndex(0),
        const SingleActivator(LogicalKeyboardKey.digit2): () =>
            selectOptionByIndex(1),
        const SingleActivator(LogicalKeyboardKey.digit3): () =>
            selectOptionByIndex(2),
        const SingleActivator(LogicalKeyboardKey.digit4): () =>
            selectOptionByIndex(3),
        const SingleActivator(LogicalKeyboardKey.enter): () {
          if (_result != null) {
            _nextExercise();
          } else if (canSubmit && (options.isNotEmpty || isOrdering)) {
            _submit();
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
      appBar: AppBar(
        title: Text(
          _currentIndex >= _initialExerciseCount
              ? 'Rattrapage ${_currentIndex - _initialExerciseCount + 1}/${_exercises.length - _initialExerciseCount}'
              : 'Défi ${_currentIndex + 1}/$_initialExerciseCount',
        ),
        actions: [
          if (_livesStatus != null)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Center(
                child: TagPill(
                  label: widget.recoveryMode
                      ? 'Récup. +1'
                      : '${_livesStatus!.currentLives}/${_livesStatus!.maxLives}',
                  color: widget.recoveryMode
                      ? AppColors.success
                      : _livesStatus!.isEmpty
                          ? AppColors.error
                          : AppColors.brand,
                  icon: Icons.bolt_rounded,
                ),
              ),
            ),
          IconButton(
            tooltip: 'Relire la leçon',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: () => context.push('/lessons/${widget.lessonId}'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: Row(
              children: [
                for (var i = 0; i < _exercises.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: AnimatedContainer(
                      duration: transitionDuration,
                      height: 6,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        color: i <= _currentIndex
                            ? (i >= _initialExerciseCount
                                ? AppColors.warning
                                : AppColors.brand)
                            : context.palette.surfaceAlt,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: AnimatedSwitcher(
                    duration: transitionDuration,
                    child: KeyedSubtree(
                      key: ValueKey<int>(exercise.id),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              TagPill(
                                label: formatLabel,
                                color: formatColor,
                                icon: formatIcon,
                              ),
                              if (exercise.conceptName != null)
                                TagPill(
                                  label: sanitizeQuizMarkdown(
                                    exercise.conceptName!,
                                  ),
                                  color: AppColors.brand,
                                  icon: Icons.lightbulb_outline_rounded,
                                ),
                              TagPill(
                                label: '${exercise.points} pts',
                                color: AppColors.streak,
                                icon: Icons.bolt_rounded,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          ResponsiveMarkdownBody(
                            data: sanitizeQuizMarkdown(exercise.question),
                            styleSheet: _inlineMarkdownStyle(
                              context,
                              baseStyle: context.text.titleLarge,
                            ),
                          ),
                          if (exercise.codeSnippet != null &&
                              exercise.codeSnippet!.trim().isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.md),
                            IdeCodeBlock(
                              code: exercise.type == ExerciseType.FILL_BLANK &&
                                      _selectedOptionId != null
                                  ? exercise.codeSnippet!.replaceFirst(
                                      '___',
                                      options
                                          .firstWhere(
                                            (o) => o.id == _selectedOptionId,
                                            orElse: () => options.first,
                                          )
                                          .text
                                          .replaceAll('`', ''),
                                    )
                                  : exercise.codeSnippet!,
                            ),
                          ],
                          const SizedBox(height: AppSpacing.lg),
                          if (isOrdering) ...[
                            _buildOrderingChallengeSection(context, options),
                          ] else if (exercise.type == ExerciseType.FILL_BLANK &&
                              options.isNotEmpty) ...[
                            Text(
                              'Touchez la bonne puce pour compléter `___` :',
                              style: context.text.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Wrap(
                              spacing: AppSpacing.sm,
                              runSpacing: AppSpacing.sm,
                              children: [
                                for (final opt in options)
                                  ChoiceChip(
                                    label: Text(
                                      sanitizeQuizMarkdown(opt.text)
                                          .replaceAll('`', ''),
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    selected: _selectedOptionId == opt.id,
                                    onSelected: _result == null
                                        ? (_) {
                                            HapticFeedback.selectionClick();
                                            setState(() =>
                                                _selectedOptionId = opt.id);
                                          }
                                        : null,
                                  ),
                              ],
                            ),
                          ] else if (exercise.type == ExerciseType.TRUE_FALSE &&
                              options.length == 2) ...[
                            Row(
                              children: [
                                for (var idx = 0; idx < 2; idx++) ...[
                                  if (idx > 0)
                                    const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: _buildOptionTile(
                                      context,
                                      options[idx],
                                      idx == 0 ? 'V' : 'F',
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ] else if (options.isNotEmpty) ...[
                            for (var idx = 0; idx < options.length; idx++)
                              _buildOptionTile(
                                context,
                                options[idx],
                                idx < _letters.length
                                    ? _letters[idx]
                                    : '${idx + 1}',
                              ),
                          ] else ...[
                            TextField(
                              controller: _textController,
                              enabled: _result == null,
                              maxLines: 5,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Votre réponse',
                                alignLabelWithHint: true,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (_result == null)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 680),
                    child: PrimaryButton(
                      label: isOrdering
                          ? 'Valider l\'ordre (${_selectedOrderIds.length}/${options.length})'
                          : 'Valider ma réponse',
                      isLoading: _isSubmitting,
                      onPressed: canSubmit ? _submit : null,
                    ),
                  ),
                ),
              ),
            )
          else
            _BottomCorrectionDrawer(
              result: _result!,
              isOrdering: isOrdering,
              options: options,
              isLast: isLast,
              onContinue: _nextExercise,
            ),
        ],
      ),
        ),
      ),
      ),
    );
  }

  Widget _buildOrderingChallengeSection(
    BuildContext context,
    List<ExerciseOption> options,
  ) {
    final hasSubmitted = _result != null;
    final correctOrder = _result?.correctOrderedOptionIds;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              Icons.touch_app_rounded,
              size: 16,
              color: context.palette.textMuted,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Touchez les cartes dans l\'ordre chronologique (1 → ${options.length}).',
                style: context.text.bodySmall,
              ),
            ),
            if (!hasSubmitted && _selectedOrderIds.isNotEmpty) ...[
              IconButton(
                tooltip: 'Annuler la dernière étape',
                onPressed: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedOrderIds.removeLast());
                },
                icon: const Icon(Icons.undo_rounded, size: 19),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                onPressed: _resetOrder,
                icon: const Icon(Icons.restart_alt_rounded, size: 17),
                label: const Text('Réinitialiser'),
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final opt in options)
          Builder(
            builder: (context) {
              final chosenPos = _selectedOrderIds.indexOf(opt.id);
              final isSelected = chosenPos != -1;
              final stepNumber = isSelected ? chosenPos + 1 : null;

              var isPositionCorrect = false;
              var isPositionWrong = false;
              if (hasSubmitted && isSelected) {
                if (_result!.correct) {
                  isPositionCorrect = true;
                } else if (correctOrder != null &&
                    chosenPos < correctOrder.length) {
                  isPositionCorrect = correctOrder[chosenPos] == opt.id;
                  isPositionWrong = !isPositionCorrect;
                } else {
                  isPositionWrong = true;
                }
              }

              Color? cardBg;
              Color? borderColor;
              var badgeColor = context.palette.textMuted;
              IconData? trailingIcon;

              if (isPositionCorrect) {
                cardBg = AppColors.success.withValues(alpha: 0.10);
                borderColor = AppColors.success;
                badgeColor = AppColors.success;
                trailingIcon = Icons.check_circle_rounded;
              } else if (isPositionWrong) {
                cardBg = AppColors.warning.withValues(alpha: 0.10);
                borderColor = AppColors.warning;
                badgeColor = AppColors.warning;
                trailingIcon = Icons.swap_vert_circle_outlined;
              } else if (isSelected) {
                cardBg = AppColors.backend.withValues(alpha: 0.09);
                borderColor = AppColors.backend;
                badgeColor = AppColors.backend;
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
                child: SurfaceCard(
                  onTap:
                      hasSubmitted ? null : () => _toggleOrderedOption(opt.id),
                  color: cardBg,
                  borderColor: borderColor,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? badgeColor
                              : badgeColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: badgeColor.withValues(alpha: 0.45),
                          ),
                        ),
                        child: stepNumber != null
                            ? Text(
                                '$stepNumber',
                                style: context.text.labelLarge?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                              )
                            : Icon(
                                Icons.drag_indicator_rounded,
                                size: 16,
                                color: context.palette.textMuted,
                              ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: MarkdownBody(
                          data: sanitizeQuizMarkdown(opt.text),
                          styleSheet: _inlineMarkdownStyle(
                            context,
                            neutralizeEmphasis: true,
                            baseStyle: context.text.bodyLarge?.copyWith(
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                      if (trailingIcon != null) ...[
                        const SizedBox(width: AppSpacing.sm),
                        Icon(trailingIcon, color: badgeColor, size: 22),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  Widget _buildOptionTile(
    BuildContext context,
    ExerciseOption opt,
    String letter,
  ) {
    final isSelected = _selectedOptionId == opt.id;
    final hasSubmitted = _result != null;
    final isCorrectOption = hasSubmitted &&
        (_result!.correctOptionId == opt.id ||
            (isSelected && _result!.correct));
    final isWrongSelected = hasSubmitted && isSelected && !_result!.correct;

    Color? cardBg;
    Color? borderColor;
    Color badgeColor = context.palette.textMuted;
    IconData? trailingIcon;

    if (isCorrectOption) {
      cardBg = AppColors.success.withValues(alpha: 0.10);
      borderColor = AppColors.success;
      badgeColor = AppColors.success;
      trailingIcon = Icons.check_circle_rounded;
    } else if (isWrongSelected) {
      cardBg = AppColors.warning.withValues(alpha: 0.10);
      borderColor = AppColors.warning;
      badgeColor = AppColors.warning;
      trailingIcon = Icons.cancel_rounded;
    } else if (isSelected) {
      cardBg = AppColors.brand.withValues(alpha: 0.08);
      borderColor = AppColors.brand;
      badgeColor = AppColors.brand;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
      child: SurfaceCard(
        onTap: hasSubmitted
            ? null
            : () {
                HapticFeedback.selectionClick();
                setState(() => _selectedOptionId = opt.id);
              },
        color: cardBg,
        borderColor: borderColor,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 14,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 30,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
              ),
              child: Text(
                letter,
                style: context.text.labelLarge?.copyWith(
                  color: badgeColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: MarkdownBody(
                data: sanitizeQuizMarkdown(opt.text),
                styleSheet: _inlineMarkdownStyle(
                  context,
                  neutralizeEmphasis: true,
                  baseStyle: context.text.bodyLarge?.copyWith(
                    fontWeight: (isSelected || isCorrectOption)
                        ? FontWeight.w600
                        : FontWeight.w400,
                  ),
                ),
              ),
            ),
            if (trailingIcon != null) ...[
              const SizedBox(width: AppSpacing.sm),
              Icon(trailingIcon, color: badgeColor, size: 22),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFocusEnergyDepletedScreen(
    BuildContext context,
    LivesStatus status,
  ) {
    final tokens = context.tokens;
    return Scaffold(
      appBar: AppBar(title: const Text('Énergie Focus épuisée')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: SurfaceCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: IconTile(
                      icon: Icons.bolt_rounded,
                      color: AppColors.error,
                      size: 56,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Plus d\'Énergie Focus (0/${status.maxLives})',
                    textAlign: TextAlign.center,
                    style: context.text.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Prochaine recharge automatique (+1) dans ${status.formattedNextLife}. '
                    'Vous pouvez relire le cours gratuitement ou réviser une notion pour regagner +1 Énergie.',
                    textAlign: TextAlign.center,
                    style: context.text.bodyMedium?.copyWith(
                      color: tokens.textMuted,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  if (status.canRecoverToday) ...[
                    PrimaryButton(
                      label: 'Réviser pour regagner +1 Énergie',
                      icon: Icons.replay_rounded,
                      onPressed: () => context.go('/reviews'),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  OutlinedButton.icon(
                    onPressed: () => context.pop(),
                    icon: const Icon(Icons.menu_book_outlined, size: 18),
                    label: const Text('Relire le cours gratuitement'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryScreen(BuildContext context) {
    final totalCount =
        _initialExerciseCount > 0 ? _initialExerciseCount : _exercises.length;
    final totalPoints = _exercises
        .take(totalCount)
        .fold<int>(0, (sum, item) => sum + item.points);
    final ratio = totalCount > 0 ? (_correctCount / totalCount) : 1.0;
    final percent = (ratio * 100).round();
    final passed = ratio >= 0.60;
    final accent = passed ? AppColors.success : AppColors.warning;

    return Scaffold(
      appBar: AppBar(title: const Text('Bilan des défis')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SurfaceCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ProgressRing(
                    value: ratio.clamp(0.0, 1.0),
                    size: 96,
                    stroke: 8,
                    color: accent,
                    center: Text(
                      '$percent%',
                      style:
                          context.text.headlineSmall?.copyWith(color: accent),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    passed
                        ? (_lessonValidated
                            ? 'Leçon validée avec succès !'
                            : 'Excellent travail !')
                        : 'Score insuffisant pour valider (60 % requis)',
                    style: context.text.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '$_correctCount sur $totalCount défi(s) réussi(s) · +$_earnedPoints / $totalPoints pts',
                    style: context.text.bodyMedium?.copyWith(
                      color: context.palette.textMuted,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (_isValidatingLesson) ...[
                    const SizedBox(height: AppSpacing.md),
                    const LinearProgressIndicator(),
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  if (passed) ...[
                    PrimaryButton(
                      label: 'Terminer',
                      icon: Icons.check_rounded,
                      onPressed: () => context.pop(),
                    ),
                    const SizedBox(height: AppSpacing.sm + 2),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _restartQuiz,
                        icon: const Icon(Icons.replay_rounded),
                        label: const Text('Refaire les défis pour consolider'),
                      ),
                    ),
                  ] else ...[
                    PrimaryButton(
                      label: 'Refaire la série pour valider',
                      icon: Icons.replay_rounded,
                      onPressed: _restartQuiz,
                    ),
                    const SizedBox(height: AppSpacing.sm + 2),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => context.pop(),
                        icon: const Icon(Icons.menu_book_outlined),
                        label: const Text('Relire la leçon'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderedSolutionCard extends StatelessWidget {
  final List<int> correctOrderedIds;
  final List<ExerciseOption> options;

  const _OrderedSolutionCard({
    required this.correctOrderedIds,
    required this.options,
  });

  @override
  Widget build(BuildContext context) {
    final optionById = {for (final opt in options) opt.id: opt};

    return SurfaceCard(
      color: AppColors.success.withValues(alpha: 0.07),
      borderColor: AppColors.success.withValues(alpha: 0.40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.format_list_numbered_rounded,
                size: 18,
                color: AppColors.success,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Séquence exacte attendue (1 → ${correctOrderedIds.length})',
                  style: context.text.titleSmall?.copyWith(
                    color: AppColors.success,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          for (var i = 0; i < correctOrderedIds.length; i++) ...[
            if (optionById[correctOrderedIds[i]] != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.success,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${i + 1}',
                        style: context.text.labelSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        sanitizeQuizMarkdown(
                          optionById[correctOrderedIds[i]]!.text,
                        ),
                        style: context.text.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _BottomCorrectionDrawer extends StatelessWidget {
  final EvaluationResult result;
  final bool isOrdering;
  final List<ExerciseOption> options;
  final bool isLast;
  final VoidCallback onContinue;

  const _BottomCorrectionDrawer({
    required this.result,
    required this.isOrdering,
    required this.options,
    required this.isLast,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    final color = result.correct ? AppColors.success : AppColors.warning;
    final icon =
        result.correct ? Icons.check_circle_rounded : Icons.lightbulb_rounded;
    final title = result.correct
        ? 'Bien joué ! (+${result.scoreEarned} pts)'
        : 'À consolider';

    final mdStyle = MarkdownStyleSheet.fromTheme(Theme.of(context)).copyWith(
      p: context.text.bodyMedium?.copyWith(height: 1.45),
      pPadding: EdgeInsets.zero,
      code: context.text.bodyMedium?.copyWith(
        fontFamily: 'monospace',
        fontWeight: FontWeight.w600,
        backgroundColor: context.palette.surfaceAlt,
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: Color.lerp(context.colors.surface, color, 0.10),
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.lg),
        ),
        border: Border(
          top: BorderSide(color: color.withValues(alpha: 0.65), width: 1.5),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(icon, color: color, size: 22),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          title,
                          style: context.text.titleMedium?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (result.lifeLost)
                        const TagPill(
                          label: '-1 Énergie',
                          color: AppColors.error,
                          icon: Icons.bolt_rounded,
                        )
                      else if (result.lifeRecovered)
                        const TagPill(
                          label: '+1 Énergie',
                          color: AppColors.success,
                          icon: Icons.bolt_rounded,
                        ),
                    ],
                  ),
                  if (!result.correct) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Cette question reviendra en fin de séance pour consolider votre réponse.',
                      style: context.text.bodySmall?.copyWith(
                        color: color,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: (MediaQuery.sizeOf(context).height * 0.32)
                          .clamp(180.0, 280.0),
                    ),
                    child: Scrollbar(
                      thumbVisibility: true,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.only(top: AppSpacing.sm),
                        child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (isOrdering &&
                              !result.correct &&
                              result.correctOrderedOptionIds != null &&
                              result.correctOrderedOptionIds!.isNotEmpty) ...[
                            _OrderedSolutionCard(
                              correctOrderedIds:
                                  result.correctOrderedOptionIds!,
                              options: options,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                          ],
                          if (result.optionFeedback != null &&
                              result.optionFeedback!.isNotEmpty) ...[
                            ResponsiveMarkdownBody(
                              data: sanitizeQuizMarkdown(result.optionFeedback!),
                              styleSheet: mdStyle.copyWith(
                                p: context.text.titleSmall
                                    ?.copyWith(height: 1.4),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs + 2),
                          ],
                          if (result.explanation.isNotEmpty)
                            ResponsiveMarkdownBody(
                              data: sanitizeQuizMarkdown(result.explanation),
                              styleSheet: mdStyle,
                            ),
                          if (result.reviewIntervalDays != null) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                Icon(
                                  Icons.event_repeat_rounded,
                                  size: 15,
                                  color: color,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Révision programmée dans ${result.reviewIntervalDays} jour(s)',
                                    style: context.text.labelSmall?.copyWith(
                                      color: color,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PrimaryButton(
                    label: isLast ? 'Voir mon bilan' : 'Continuer',
                    icon: isLast
                        ? Icons.emoji_events_outlined
                        : Icons.arrow_forward_rounded,
                    color: color,
                    onPressed: onContinue,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
