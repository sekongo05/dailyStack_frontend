import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/storage/local_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui.dart';
import '../models/lesson_models.dart';
import '../services/lesson_service.dart';

class TracksState {
  final String? selectedDomain;
  final int? selectedLevel;
  final bool onlyTodo;
  final List<Track> tracks;
  final bool isLoading;
  final String? error;

  const TracksState({
    this.selectedDomain,
    this.selectedLevel,
    this.onlyTodo = false,
    this.tracks = const [],
    this.isLoading = true,
    this.error,
  });

  TracksState copyWith({
    String? selectedDomain,
    bool clearDomain = false,
    int? selectedLevel,
    bool clearLevel = false,
    bool? onlyTodo,
    List<Track>? tracks,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return TracksState(
      selectedDomain:
          clearDomain ? null : (selectedDomain ?? this.selectedDomain),
      selectedLevel: clearLevel ? null : (selectedLevel ?? this.selectedLevel),
      onlyTodo: onlyTodo ?? this.onlyTodo,
      tracks: tracks ?? this.tracks,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class TracksNotifier extends StateNotifier<TracksState> {
  final LessonService _lessonService;
  final LocalDatabase _localDb;

  TracksNotifier({
    required this._lessonService,
    required this._localDb,
  }) : super(const TracksState()) {
    loadTracks();
  }

  String _cacheKey(String? domain, int? level) =>
      'tracks_v1_${domain ?? 'ALL'}_${level ?? 'ALL'}';

  Future<void> setFilters({
    String? domain,
    bool updateDomain = false,
    int? level,
    bool updateLevel = false,
  }) async {
    state = state.copyWith(
      selectedDomain: domain,
      clearDomain: updateDomain && domain == null,
      selectedLevel: level,
      clearLevel: updateLevel && level == null,
    );
    await loadTracks();
  }

  Future<void> resetFilters() async {
    state = state.copyWith(clearDomain: true, clearLevel: true, onlyTodo: false);
    await loadTracks();
  }

  void setOnlyTodo(bool value) {
    state = state.copyWith(onlyTodo: value);
  }

  Future<void> loadTracks() async {
    final domain = state.selectedDomain;
    final level = state.selectedLevel;
    final key = _cacheKey(domain, level);

    var foundCache = false;
    try {
      final raw = await _localDb.getMetadata(key);
      if (raw != null && raw.isNotEmpty) {
        final decoded = (jsonDecode(raw) as List<dynamic>)
            .map((e) => Track.fromJson(e as Map<String, dynamic>))
            .toList();
        foundCache = true;
        if (mounted) {
          state = state.copyWith(
            tracks: decoded,
            isLoading: false,
            clearError: true,
          );
        }
      } else {
        // Filtrage instantané depuis le cache global si disponible.
        final rawAll = await _localDb.getMetadata(_cacheKey(null, null));
        if (rawAll != null && rawAll.isNotEmpty) {
          final allTracks = (jsonDecode(rawAll) as List<dynamic>)
              .map((e) => Track.fromJson(e as Map<String, dynamic>))
              .where((t) {
            if (domain != null && t.domainCode.toUpperCase() != domain) {
              return false;
            }
            if (level != null && t.level != level) return false;
            return true;
          }).toList();
          foundCache = true;
          if (mounted) {
            state = state.copyWith(
              tracks: allTracks,
              isLoading: false,
              clearError: true,
            );
          }
        }
      }
    } catch (_) {}

    if (!foundCache && mounted) {
      state = state.copyWith(isLoading: true, clearError: true);
    }

    try {
      final fresh = await _lessonService.getTracks(
        domain: domain,
        level: level,
      );
      await _localDb.setMetadata(
        key,
        jsonEncode(fresh.map((t) => t.toJson()).toList()),
      );
      if (!mounted) return;
      state = state.copyWith(
        tracks: fresh,
        isLoading: false,
        clearError: true,
      );
    } catch (e) {
      if (!mounted) return;
      if (foundCache) {
        state = state.copyWith(isLoading: false);
      } else {
        state = state.copyWith(isLoading: false, error: e.toString());
      }
    }
  }
}

final tracksNotifierProvider =
    StateNotifierProvider<TracksNotifier, TracksState>(
  (ref) => TracksNotifier(
    lessonService: ref.watch(lessonServiceProvider),
    localDb: ref.watch(localDatabaseProvider),
  ),
);

sealed class _RoadmapItem {
  const _RoadmapItem();
}

class _ChapterHeaderItem extends _RoadmapItem {
  final Track track;
  final bool isLocked;
  final bool isDone;

  const _ChapterHeaderItem({
    required this.track,
    required this.isLocked,
    required this.isDone,
  });
}

class _LessonCircleItem extends _RoadmapItem {
  final DailyLessonSummary lesson;
  final int indexInChapter;
  final int totalInChapter;
  final int chapterLevel;
  final bool isChapterLocked;
  final DailyLessonSummary? previousLesson;
  final DailyLessonSummary? nextLesson;

  const _LessonCircleItem({
    required this.lesson,
    required this.indexInChapter,
    required this.totalInChapter,
    required this.chapterLevel,
    required this.isChapterLocked,
    required this.previousLesson,
    required this.nextLesson,
  });
}

class TracksScreen extends ConsumerWidget {
  const TracksScreen({super.key});

  DailyLessonSummary? _findActiveLesson(List<Track> tracks) {
    for (final t in tracks) {
      for (final l in t.lessons) {
        if (l.status == LessonProgressStatus.IN_PROGRESS) return l;
      }
    }
    for (final t in tracks) {
      for (final l in t.lessons) {
        if (l.status == LessonProgressStatus.AVAILABLE) return l;
      }
    }
    return null;
  }

  List<_RoadmapItem> _flattenRoadmap(List<Track> tracks) {
    final items = <_RoadmapItem>[];
    for (final track in tracks) {
      final isChapterLocked = track.lessons.isNotEmpty &&
          track.lessons.every((l) => l.status == LessonProgressStatus.LOCKED);
      final isChapterDone = track.totalLessons > 0 &&
          track.completedLessons >= track.totalLessons;

      items.add(
        _ChapterHeaderItem(
          track: track,
          isLocked: isChapterLocked,
          isDone: isChapterDone,
        ),
      );

      for (var i = 0; i < track.lessons.length; i++) {
        items.add(
          _LessonCircleItem(
            lesson: track.lessons[i],
            indexInChapter: i,
            totalInChapter: track.lessons.length,
            chapterLevel: track.level,
            isChapterLocked: isChapterLocked,
            previousLesson: i > 0 ? track.lessons[i - 1] : null,
            nextLesson:
                i < track.lessons.length - 1 ? track.lessons[i + 1] : null,
          ),
        );
      }
    }
    return items;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracksState = ref.watch(tracksNotifierProvider);
    final notifier = ref.read(tracksNotifierProvider.notifier);

    final backendTracks = tracksState.tracks
        .where((t) => t.domainCode.toUpperCase() == 'BACKEND')
        .toList()
      ..sort((a, b) => a.level.compareTo(b.level));

    final totalLessons =
        backendTracks.fold<int>(0, (sum, t) => sum + t.totalLessons);
    final completedLessons =
        backendTracks.fold<int>(0, (sum, t) => sum + t.completedLessons);
    final activeLesson = _findActiveLesson(backendTracks);
    final roadmapItems = _flattenRoadmap(backendTracks);

    Future<void> openLesson(int lessonId) async {
      await context.push('/lessons/$lessonId');
      await notifier.loadTracks();
    }

    return Scaffold(
      body: Column(
        children: [
          const ScreenHeader(
            title: 'Apprendre',
            subtitle: 'Programme complet Java & Spring Boot',
          ),
          Expanded(
            child: tracksState.isLoading && tracksState.tracks.isEmpty
                ? const AppLoadingView(message: 'Chargement du programme...')
                : tracksState.error != null && tracksState.tracks.isEmpty
                    ? AppErrorView(
                        message: tracksState.error!,
                        onRetry: notifier.loadTracks,
                      )
                    : backendTracks.isEmpty
                        ? AppEmptyView(
                            title: 'Aucun chapitre disponible',
                            subtitle:
                                'Impossible de charger le programme pour le moment.',
                            icon: Icons.auto_stories_outlined,
                            onAction: notifier.loadTracks,
                            actionLabel: 'Actualiser',
                          )
                        : RefreshIndicator(
                            onRefresh: notifier.loadTracks,
                            child: CustomScrollView(
                              slivers: [
                                if (totalLessons > 0)
                                  SliverPadding(
                                    padding: const EdgeInsets.fromLTRB(
                                      AppSpacing.md,
                                      AppSpacing.xs,
                                      AppSpacing.md,
                                      AppSpacing.sm,
                                    ),
                                    sliver: SliverToBoxAdapter(
                                      child: _GlobalCurriculumBanner(
                                        completedLessons: completedLessons,
                                        totalLessons: totalLessons,
                                        activeLesson: activeLesson,
                                        onResume: activeLesson != null
                                            ? () => openLesson(activeLesson.id)
                                            : null,
                                      ),
                                    ),
                                  ),
                                SliverPadding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.md,
                                    AppSpacing.xs,
                                    AppSpacing.md,
                                    112,
                                  ),
                                  sliver: SliverList.builder(
                                    itemCount: roadmapItems.length,
                                    itemBuilder: (context, index) {
                                      final item = roadmapItems[index];
                                      return switch (item) {
                                        _ChapterHeaderItem() => Padding(
                                            padding: EdgeInsets.only(
                                              top: index == 0
                                                  ? 0
                                                  : AppSpacing.lg,
                                              bottom: AppSpacing.md,
                                            ),
                                            child: _ChapterRectangleBanner(
                                              track: item.track,
                                              isLocked: item.isLocked,
                                              isDone: item.isDone,
                                              onLockedTap: () =>
                                                  _showLockedChapterMessage(
                                                context,
                                                item.track.level,
                                              ),
                                            ),
                                          ),
                                        _LessonCircleItem() => _LessonCircleRow(
                                            item: item,
                                            onOpenLesson: openLesson,
                                            onLockedTap: () =>
                                                _showLockedLessonMessage(
                                              context,
                                              isChapterLocked:
                                                  item.isChapterLocked,
                                              chapterLevel: item.chapterLevel,
                                            ),
                                          ),
                                      };
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  void _showLockedChapterMessage(BuildContext context, int level) {
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Chapitre $level verrouillé. Terminez le chapitre ${level - 1} pour y accéder.',
          ),
        ),
      );
  }

  void _showLockedLessonMessage(
    BuildContext context, {
    required bool isChapterLocked,
    required int chapterLevel,
  }) {
    HapticFeedback.selectionClick();
    final msg = isChapterLocked && chapterLevel > 1
        ? 'Chapitre $chapterLevel verrouillé. Terminez d’abord le chapitre ${chapterLevel - 1}.'
        : 'Cours verrouillé. Validez le cours précédent pour débloquer celui-ci.';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }
}

class _GlobalCurriculumBanner extends StatelessWidget {
  final int completedLessons;
  final int totalLessons;
  final DailyLessonSummary? activeLesson;
  final VoidCallback? onResume;

  const _GlobalCurriculumBanner({
    required this.completedLessons,
    required this.totalLessons,
    this.activeLesson,
    this.onResume,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final ratio = totalLessons > 0 ? completedLessons / totalLessons : 0.0;
    final percent = (ratio * 100).round();

    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconTile(
                icon: Icons.route_rounded,
                color: tokens.brandBright,
                size: 36,
              ),
              const SizedBox(width: AppSpacing.sm + 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Progression globale',
                      style: context.text.titleSmall,
                    ),
                    Text(
                      '$completedLessons sur $totalLessons cours validés ($percent%)',
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              if (onResume != null)
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    backgroundColor: tokens.brand,
                    foregroundColor: tokens.onBrand,
                  ),
                  onPressed: onResume,
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Reprendre'),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm + 4),
          ProgressBar(value: ratio, color: tokens.brand, height: 6),
        ],
      ),
    );
  }
}

/// Bannière rectangulaire d'un chapitre (débloqué, validé ou cadenassé).
class _ChapterRectangleBanner extends StatelessWidget {
  final Track track;
  final bool isLocked;
  final bool isDone;
  final VoidCallback onLockedTap;

  const _ChapterRectangleBanner({
    required this.track,
    required this.isLocked,
    required this.isDone,
    required this.onLockedTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final progress = track.totalLessons > 0
        ? track.completedLessons / track.totalLessons
        : 0.0;

    final Color bgColor = isLocked
        ? tokens.surfaceAlt
        : isDone
            ? tokens.success
            : tokens.brand;
    final Color fgColor = isLocked ? tokens.textMuted : tokens.onBrand;
    final Color titleColor = isLocked ? tokens.textPrimary : tokens.onBrand;

    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(
          color: isLocked ? tokens.border : bgColor,
          width: 1.2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isLocked ? onLockedTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isLocked
                          ? tokens.surface
                          : Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: isLocked
                          ? Border.all(color: tokens.border)
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isLocked) ...[
                          Icon(
                            Icons.lock_rounded,
                            size: 13,
                            color: tokens.textMuted,
                          ),
                          const SizedBox(width: 4),
                        ] else if (isDone) ...[
                          Icon(
                            Icons.check_circle_rounded,
                            size: 13,
                            color: fgColor,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          'CHAPITRE ${track.level}',
                          style: context.text.labelSmall?.copyWith(
                            color: isLocked ? tokens.textMuted : fgColor,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (isLocked)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.lock_rounded,
                          size: 15,
                          color: tokens.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Verrouillé',
                          style: context.text.labelSmall?.copyWith(
                            color: tokens.textMuted,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    )
                  else
                    Text(
                      '${track.completedLessons}/${track.totalLessons} cours',
                      style: AppTheme.monoStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: fgColor,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm + 2),
              Text(
                track.title,
                style: context.text.titleLarge?.copyWith(
                  color: titleColor,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                isLocked
                    ? 'Terminez le chapitre ${track.level - 1} pour débloquer les ${track.totalLessons} cours.'
                    : (track.description != null &&
                            track.description!.isNotEmpty)
                        ? track.description!
                        : '${track.totalLessons} cours progressifs',
                style: context.text.bodySmall?.copyWith(
                  color: isLocked
                      ? tokens.textMuted
                      : fgColor.withValues(alpha: 0.85),
                ),
              ),
              if (!isLocked) ...[
                const SizedBox(height: AppSpacing.sm + 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: LinearProgressIndicator(
                    value: progress.clamp(0.0, 1.0),
                    minHeight: 6,
                    color: tokens.onBrand,
                    backgroundColor: Colors.white.withValues(alpha: 0.24),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Ligne de cours circulaire sur chemin sinueux fluide.
class _LessonCircleRow extends StatelessWidget {
  final _LessonCircleItem item;
  final void Function(int lessonId) onOpenLesson;
  final VoidCallback onLockedTap;

  const _LessonCircleRow({
    required this.item,
    required this.onOpenLesson,
    required this.onLockedTap,
  });

  static double xRatioFor(int index) => 0.50 + 0.16 * math.sin(index * 1.05);

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final lesson = item.lesson;
    final isLocked = lesson.status == LessonProgressStatus.LOCKED;
    final isDone = lesson.status == LessonProgressStatus.COMPLETED;
    final isActive = lesson.status == LessonProgressStatus.IN_PROGRESS ||
        lesson.status == LessonProgressStatus.AVAILABLE;

    final double rowHeight = isActive ? 132.0 : 112.0;
    final double circleSize = isActive ? 64.0 : 54.0;
    final double circleCenterY = isActive ? 54.0 : 38.0;

    return SizedBox(
      height: rowHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final double currX = width * xRatioFor(item.indexInChapter);
          final double? prevX = item.indexInChapter > 0
              ? width * xRatioFor(item.indexInChapter - 1)
              : null;
          final double? nextX = item.indexInChapter < item.totalInChapter - 1
              ? width * xRatioFor(item.indexInChapter + 1)
              : null;

          final double labelWidth = math.min(200.0, width - 16.0);
          final double labelLeft = (currX - labelWidth / 2)
              .clamp(0.0, math.max(0.0, width - labelWidth));

          final (
            IconData icon,
            Color circleBg,
            Color borderColor,
            Color iconColor,
          ) = isDone
              ? (
                  Icons.check_rounded,
                  tokens.success,
                  tokens.success,
                  Colors.white,
                )
              : isActive
                  ? (
                      Icons.play_arrow_rounded,
                      tokens.brand,
                      tokens.brandBright,
                      tokens.onBrand,
                    )
                  : (
                      Icons.lock_rounded,
                      tokens.surfaceAlt,
                      tokens.border,
                      tokens.textMuted,
                    );

          final String captionTitle = isLocked
              ? 'Étape ${(item.indexInChapter + 1).toString().padLeft(2, '0')}'
              : lesson.title;
          final String captionSub = isLocked
              ? 'Verrouillé'
              : isDone
                  ? 'Validé · ${lesson.estimatedMinutes} min'
                  : '${lesson.estimatedMinutes} min';

          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _StepConnectorPainter(
                    currCenter: Offset(currX, circleCenterY),
                    prevX: prevX,
                    nextX: nextX,
                    rowHeight: rowHeight,
                    isPrevCompleted: item.previousLesson?.status ==
                        LessonProgressStatus.COMPLETED,
                    isCurrUnlocked: !isLocked,
                    isCurrCompleted: isDone,
                    isNextUnlocked: item.nextLesson != null &&
                        item.nextLesson!.status != LessonProgressStatus.LOCKED,
                    tokens: tokens,
                  ),
                ),
              ),
              if (isActive)
                Positioned(
                  left: (currX - 58).clamp(0.0, math.max(0.0, width - 116)),
                  top: 0,
                  width: 116,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.brandSoft,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(color: tokens.brand),
                      ),
                      child: Text(
                        lesson.status == LessonProgressStatus.IN_PROGRESS
                            ? 'REPRENDRE'
                            : 'COMMENCER',
                        style: context.text.labelSmall?.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                          color: tokens.brandBright,
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: currX - circleSize / 2,
                top: circleCenterY - circleSize / 2,
                child: GestureDetector(
                  onTap: isLocked
                      ? onLockedTap
                      : () {
                          HapticFeedback.selectionClick();
                          onOpenLesson(lesson.id);
                        },
                  child: Container(
                    width: circleSize,
                    height: circleSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: circleBg,
                      border: Border.all(
                        color: isActive
                            ? tokens.surface
                            : borderColor,
                        width: isActive ? 3.0 : 1.8,
                      ),
                      boxShadow: [
                        if (isActive)
                          BoxShadow(
                            color: tokens.brand.withValues(alpha: 0.32),
                            blurRadius: 0,
                            spreadRadius: 3,
                          ),
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isLocked ? 0.06 : 0.14,
                          ),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Icon(
                      icon,
                      size: isActive ? 28 : 22,
                      color: iconColor,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: labelLeft,
                top: circleCenterY + circleSize / 2 + 6,
                width: labelWidth,
                child: GestureDetector(
                  onTap: isLocked
                      ? onLockedTap
                      : () {
                          HapticFeedback.selectionClick();
                          onOpenLesson(lesson.id);
                        },
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        captionTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: context.text.labelMedium?.copyWith(
                          fontSize: 12.5,
                          color: isLocked
                              ? tokens.textMuted
                              : tokens.textPrimary,
                          fontWeight:
                              isActive ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                      Text(
                        captionSub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: context.text.labelSmall?.copyWith(
                          fontSize: 10.5,
                          color: isActive
                              ? tokens.brandBright
                              : isDone
                                  ? tokens.success
                                  : tokens.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StepConnectorPainter extends CustomPainter {
  final Offset currCenter;
  final double? prevX;
  final double? nextX;
  final double rowHeight;
  final bool isPrevCompleted;
  final bool isCurrUnlocked;
  final bool isCurrCompleted;
  final bool isNextUnlocked;
  final AppThemeTokens tokens;

  const _StepConnectorPainter({
    required this.currCenter,
    required this.prevX,
    required this.nextX,
    required this.rowHeight,
    required this.isPrevCompleted,
    required this.isCurrUnlocked,
    required this.isCurrCompleted,
    required this.isNextUnlocked,
    required this.tokens,
  });

  void _drawSegment(
    Canvas canvas,
    Offset p0,
    Offset p1, {
    required bool solid,
    required Color color,
  }) {
    final midY = (p0.dy + p1.dy) / 2;
    final path = Path()
      ..moveTo(p0.dx, p0.dy)
      ..cubicTo(p0.dx, midY, p1.dx, midY, p1.dx, p1.dy);

    if (solid) {
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..strokeCap = StrokeCap.round,
      );
    } else {
      final dashPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round;
      for (final metric in path.computeMetrics()) {
        const dashLen = 6.0;
        const gapLen = 7.0;
        double d = 0.0;
        while (d < metric.length) {
          final end = math.min(d + dashLen, metric.length);
          canvas.drawPath(metric.extractPath(d, end), dashPaint);
          d += dashLen + gapLen;
        }
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (prevX != null) {
      final topMid = Offset((prevX! + currCenter.dx) / 2, 0);
      final Color topColor = isPrevCompleted && isCurrUnlocked
          ? tokens.success.withValues(alpha: 0.75)
          : isCurrUnlocked
              ? tokens.brand.withValues(alpha: 0.80)
              : tokens.border;
      _drawSegment(
        canvas,
        topMid,
        currCenter,
        solid: isCurrUnlocked,
        color: topColor,
      );
    }

    if (nextX != null) {
      final botMid = Offset((currCenter.dx + nextX!) / 2, rowHeight);
      final Color botColor = isCurrCompleted && isNextUnlocked
          ? tokens.success.withValues(alpha: 0.75)
          : isNextUnlocked
              ? tokens.brand.withValues(alpha: 0.80)
              : tokens.border;
      _drawSegment(
        canvas,
        currCenter,
        botMid,
        solid: isNextUnlocked,
        color: botColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StepConnectorPainter oldDelegate) =>
      oldDelegate.currCenter != currCenter ||
      oldDelegate.prevX != prevX ||
      oldDelegate.nextX != nextX ||
      oldDelegate.isCurrUnlocked != isCurrUnlocked ||
      oldDelegate.isCurrCompleted != isCurrCompleted ||
      oldDelegate.isNextUnlocked != isNextUnlocked ||
      oldDelegate.tokens != tokens;
}
