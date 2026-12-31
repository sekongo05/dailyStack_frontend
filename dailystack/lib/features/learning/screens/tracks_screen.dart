import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/api_response.dart';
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
        state = state.copyWith(isLoading: false, error: userFriendlyError(e));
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

enum _StepNodeKind { standard, milestone, boss }

_StepNodeKind _stepNodeKindFor(int indexInChapter, int totalInChapter) {
  if (totalInChapter > 0 && indexInChapter == totalInChapter - 1) {
    return _StepNodeKind.boss;
  }
  if (indexInChapter == 9 || indexInChapter == 19) {
    return _StepNodeKind.milestone;
  }
  return _StepNodeKind.standard;
}

sealed class _RoadmapItem {
  const _RoadmapItem();
}

class _ChapterHeaderItem extends _RoadmapItem {
  final Track track;
  final bool isLocked;
  final bool isDone;
  final bool isCollapsed;

  const _ChapterHeaderItem({
    required this.track,
    required this.isLocked,
    required this.isDone,
    required this.isCollapsed,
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

class _ChapterExamItem extends _RoadmapItem {
  final Track track;
  final ChapterExamSummary exam;

  const _ChapterExamItem({
    required this.track,
    required this.exam,
  });
}

class TracksScreen extends ConsumerStatefulWidget {
  const TracksScreen({super.key});

  @override
  ConsumerState<TracksScreen> createState() => _TracksScreenState();
}

class _TracksScreenState extends ConsumerState<TracksScreen> {
  final ScrollController _scrollController = ScrollController();
  final Set<int> _collapsedLevels = <int>{};
  bool _showJumpToActive = false;
  double? _lastActiveOffset;

  static const double _globalBannerApproxHeight = 176.0;
  static const double _chapterHeaderApproxHeight = 192.0;
  static const double _standardRowHeight = 138.0;
  static const double _activeRowHeight = 162.0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    final target = _lastActiveOffset;
    if (target == null || !_scrollController.hasClients) return;
    final shouldShow = (_scrollController.offset - target).abs() > 280;
    if (shouldShow != _showJumpToActive) {
      setState(() => _showJumpToActive = shouldShow);
    }
  }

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

  Track? _findActiveTrack(List<Track> tracks) {
    for (final t in tracks) {
      final hasOpen = t.lessons.any(
        (l) =>
            l.status == LessonProgressStatus.IN_PROGRESS ||
            l.status == LessonProgressStatus.AVAILABLE,
      );
      if (hasOpen) return t;
    }
    return tracks.isNotEmpty ? tracks.last : null;
  }

  List<_RoadmapItem> _flattenRoadmap(List<Track> tracks) {
    final items = <_RoadmapItem>[];
    for (final track in tracks) {
      final isChapterLocked = track.lessons.isNotEmpty &&
          track.lessons.every((l) => l.status == LessonProgressStatus.LOCKED);
      final isChapterDone = track.totalLessons > 0 &&
          track.completedLessons >= track.totalLessons;
      final isCollapsed = _collapsedLevels.contains(track.level);

      items.add(
        _ChapterHeaderItem(
          track: track,
          isLocked: isChapterLocked,
          isDone: isChapterDone,
          isCollapsed: isCollapsed,
        ),
      );

      if (!isCollapsed) {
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
        if (track.chapterExam != null) {
          items.add(
            _ChapterExamItem(
              track: track,
              exam: track.chapterExam!,
            ),
          );
        }
      }
    }
    return items;
  }

  ({Map<int, double> chapterOffsets, double? activeOffset}) _computeOffsets(
    List<_RoadmapItem> items,
    int? activeLessonId,
  ) {
    final chapterOffsets = <int, double>{};
    double? activeOffset;
    double y = _globalBannerApproxHeight;

    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (item is _ChapterHeaderItem) {
        final topSpacing = i == 0 ? AppSpacing.sm : AppSpacing.xl;
        chapterOffsets[item.track.level] = math.max(0.0, y + topSpacing - 12);
        y += topSpacing + _chapterHeaderApproxHeight + AppSpacing.lg;
      } else if (item is _LessonCircleItem) {
        final isActive =
            item.lesson.status == LessonProgressStatus.IN_PROGRESS ||
                item.lesson.status == LessonProgressStatus.AVAILABLE;
        if (activeLessonId != null && item.lesson.id == activeLessonId) {
          activeOffset = math.max(0.0, y - 160);
        }
        y += isActive ? _activeRowHeight : _standardRowHeight;
      } else if (item is _ChapterExamItem) {
        y += 136.0;
      }
    }
    return (chapterOffsets: chapterOffsets, activeOffset: activeOffset);
  }

  Future<void> _scrollToOffset(double target) async {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final clamped = target.clamp(0.0, maxScroll);
    await _scrollController.animateTo(
      clamped,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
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
    final activeTrack = _findActiveTrack(backendTracks);
    final chapter3Track =
        backendTracks.where((t) => t.level == 3).firstOrNull;
    final isChapter3Locked = chapter3Track != null &&
        chapter3Track.lessons.isNotEmpty &&
        chapter3Track.lessons
            .every((l) => l.status == LessonProgressStatus.LOCKED);
    final roadmapItems = _flattenRoadmap(backendTracks);
    final offsets = _computeOffsets(roadmapItems, activeLesson?.id);
    _lastActiveOffset = offsets.activeOffset;

    Future<void> openLesson(int lessonId) async {
      await context.push('/lessons/$lessonId');
      await notifier.loadTracks();
    }

    Future<void> openQuiz(int lessonId) async {
      await context.push('/lessons/$lessonId/exercises');
      await notifier.loadTracks();
    }

    Future<void> openChapterExam(int level) async {
      await context.push('/exams/chapter/$level');
      await notifier.loadTracks();
    }

    void toggleCollapse(int level) {
      HapticFeedback.selectionClick();
      setState(() {
        if (_collapsedLevels.contains(level)) {
          _collapsedLevels.remove(level);
        } else {
          _collapsedLevels.add(level);
        }
      });
    }

    void showQuickPreview(_LessonCircleItem item) {
      HapticFeedback.selectionClick();
      _showLessonQuickPreviewSheet(
        context,
        item: item,
        onOpenLesson: () => openLesson(item.lesson.id),
        onOpenQuiz: () => openQuiz(item.lesson.id),
      );
    }

    return Scaffold(
      body: Stack(
        children: [
          Column(
            children: [
              const ScreenHeader(
                title: 'Apprendre',
                subtitle: 'Programme complet Java & Spring Boot',
              ),
              Expanded(
                child: tracksState.isLoading && tracksState.tracks.isEmpty
                    ? const AppLoadingView(
                        message: 'Chargement du programme...',
                      )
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
                                  controller: _scrollController,
                                  slivers: [
                                    SliverPersistentHeader(
                                      pinned: true,
                                      delegate: _ChapterQuickNavDelegate(
                                        tracks: backendTracks,
                                        onSelectLevel: (level) {
                                          HapticFeedback.selectionClick();
                                          if (_collapsedLevels.contains(level)) {
                                            setState(
                                              () =>
                                                  _collapsedLevels.remove(level),
                                            );
                                          }
                                          final offset =
                                              offsets.chapterOffsets[level];
                                          if (offset != null) {
                                            _scrollToOffset(offset);
                                          }
                                        },
                                      ),
                                    ),
                                    if (totalLessons > 0)
                                      SliverPadding(
                                        padding: const EdgeInsets.fromLTRB(
                                          AppSpacing.md,
                                          AppSpacing.md,
                                          AppSpacing.md,
                                          AppSpacing.md,
                                        ),
                                        sliver: SliverToBoxAdapter(
                                          child: Column(
                                            children: [
                                              _GlobalCurriculumBanner(
                                                completedLessons:
                                                    completedLessons,
                                                totalLessons: totalLessons,
                                                activeTrack: activeTrack,
                                                activeLesson: activeLesson,
                                                onResume: activeLesson != null
                                                    ? () => openLesson(
                                                        activeLesson.id)
                                                    : null,
                                              ),
                                              if (isChapter3Locked) ...[
                                                const SizedBox(
                                                  height: 14,
                                                ),
                                                _SpringBootFastTrackCard(
                                                  onTap: () async {
                                                    await context.push(
                                                      '/exams/spring-boot-placement',
                                                    );
                                                    await notifier.loadTracks();
                                                  },
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    SliverPadding(
                                      padding: const EdgeInsets.fromLTRB(
                                        AppSpacing.md,
                                        AppSpacing.xs,
                                        AppSpacing.md,
                                        56,
                                      ),
                                      sliver: SliverList.builder(
                                        itemCount: roadmapItems.length,
                                        itemBuilder: (context, index) {
                                          final item = roadmapItems[index];
                                          return switch (item) {
                                            _ChapterHeaderItem() => Padding(
                                                padding: EdgeInsets.only(
                                                  top: index == 0
                                                      ? AppSpacing.sm
                                                      : AppSpacing.xl,
                                                  bottom: item.isCollapsed
                                                      ? AppSpacing.sm
                                                      : AppSpacing.lg,
                                                ),
                                                child: _ChapterRectangleBanner(
                                                  track: item.track,
                                                  isLocked: item.isLocked,
                                                  isDone: item.isDone,
                                                  isCollapsed: item.isCollapsed,
                                                  onToggleCollapse: () =>
                                                      toggleCollapse(
                                                    item.track.level,
                                                  ),
                                                  onLockedTap: () =>
                                                      _showLockedChapterMessage(
                                                    context,
                                                    item.track.level,
                                                  ),
                                                ),
                                              ),
                                            _LessonCircleItem() =>
                                              _LessonCircleRow(
                                                item: item,
                                                onTapUnlocked: () =>
                                                    showQuickPreview(item),
                                                onLockedTap: () =>
                                                    _showLockedLessonMessage(
                                                  context,
                                                  isChapterLocked:
                                                      item.isChapterLocked,
                                                  chapterLevel:
                                                      item.chapterLevel,
                                                  awaitingDailyUnlock:
                                                      activeLesson == null &&
                                                          completedLessons > 0,
                                                ),
                                              ),
                                            _ChapterExamItem() =>
                                              _ChapterExamRow(
                                                item: item,
                                                onTap: () => openChapterExam(
                                                  item.track.level,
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
          if (_showJumpToActive && offsets.activeOffset != null)
            Positioned(
              right: AppSpacing.md,
              bottom: 92 + MediaQuery.paddingOf(context).bottom,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: context.tokens.brand,
                  foregroundColor: context.tokens.onBrand,
                  elevation: 3,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  _scrollToOffset(offsets.activeOffset!);
                },
                icon: const Icon(Icons.my_location_rounded, size: 17),
                label: const Text('Ma position'),
              ),
            ),
        ],
      ),
    );
  }

  void _showLessonQuickPreviewSheet(
    BuildContext context, {
    required _LessonCircleItem item,
    required VoidCallback onOpenLesson,
    required VoidCallback onOpenQuiz,
  }) {
    final lesson = item.lesson;
    final tokens = context.tokens;
    final stepNum = (item.indexInChapter + 1).toString().padLeft(2, '0');
    final isDone = lesson.status == LessonProgressStatus.COMPLETED;
    final isInProgress = lesson.status == LessonProgressStatus.IN_PROGRESS;
    final progressPct = (lesson.scrollOffsetRatio.clamp(0.0, 1.0) * 100).round();
    final kind = _stepNodeKindFor(item.indexInChapter, item.totalInChapter);

    final String statusLabel = isDone
        ? 'Validé'
        : isInProgress
            ? 'En cours · $progressPct %'
            : 'À commencer';
    final Color statusColor = isDone ? tokens.success : tokens.brandBright;

    final String kindLabel = switch (kind) {
      _StepNodeKind.boss => 'Boss Chapitre ${item.chapterLevel} · $stepNum/${item.totalInChapter}',
      _StepNodeKind.milestone => 'Jalon · Étape $stepNum/${item.totalInChapter}',
      _StepNodeKind.standard => 'Chapitre ${item.chapterLevel} · Étape $stepNum/${item.totalInChapter}',
    };

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            0,
            AppSpacing.lg,
            AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  TagPill(label: kindLabel, color: tokens.brandBright),
                  const Spacer(),
                  TagPill(label: statusLabel, color: statusColor),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(lesson.title, style: ctx.text.titleLarge),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Durée estimée : ${lesson.estimatedMinutes} min · Java & Spring Boot',
                style: ctx.text.bodySmall?.copyWith(color: tokens.textMuted),
              ),
              if (isInProgress) ...[
                const SizedBox(height: AppSpacing.md),
                ProgressBar(
                  value: lesson.scrollOffsetRatio.clamp(0.0, 1.0),
                  color: tokens.brand,
                  height: 6,
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: isDone
                    ? 'Relire la leçon'
                    : isInProgress
                        ? 'Continuer la leçon'
                        : 'Lire la leçon',
                icon: Icons.menu_book_rounded,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  onOpenLesson();
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  side: BorderSide(color: tokens.border),
                  foregroundColor: tokens.textPrimary,
                ),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  onOpenQuiz();
                },
                icon: const Icon(Icons.quiz_outlined, size: 18),
                label: const Text('Lancer directement le Quiz'),
              ),
            ],
          ),
        ),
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
    bool awaitingDailyUnlock = false,
  }) {
    HapticFeedback.selectionClick();
    final msg = isChapterLocked && chapterLevel > 1
        ? 'Chapitre $chapterLevel verrouillé. Terminez d’abord le chapitre ${chapterLevel - 1}.'
        : awaitingDailyUnlock
            ? 'Objectif du jour déjà atteint ! La prochaine leçon se débloquera à 00:00.'
            : 'Cours verrouillé. Validez le cours précédent pour débloquer celui-ci.';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }
}

class _ChapterQuickNavDelegate extends SliverPersistentHeaderDelegate {
  final List<Track> tracks;
  final void Function(int level) onSelectLevel;

  _ChapterQuickNavDelegate({
    required this.tracks,
    required this.onSelectLevel,
  });

  @override
  double get minExtent => 58;

  @override
  double get maxExtent => 58;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final tokens = context.tokens;
    return Container(
      height: 58,
      decoration: BoxDecoration(
        color: tokens.background,
        border: Border(bottom: BorderSide(color: tokens.border)),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: 10,
        ),
        itemCount: tracks.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final track = tracks[index];
          final isLocked = track.lessons.isNotEmpty &&
              track.lessons
                  .every((l) => l.status == LessonProgressStatus.LOCKED);
          final isDone = track.totalLessons > 0 &&
              track.completedLessons >= track.totalLessons;

          final Color bgColor = isDone
              ? tokens.success.withValues(alpha: 0.12)
              : isLocked
                  ? tokens.surfaceAlt
                  : tokens.brandSoft;
          final Color borderColor = isDone
              ? tokens.success.withValues(alpha: 0.4)
              : isLocked
                  ? tokens.border
                  : tokens.brand;
          final Color textColor = isDone
              ? tokens.success
              : isLocked
                  ? tokens.textMuted
                  : tokens.brandBright;

          return Material(
            color: bgColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              side: BorderSide(color: borderColor),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              onTap: () => onSelectLevel(track.level),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isLocked) ...[
                      Icon(Icons.lock_rounded, size: 13, color: textColor),
                      const SizedBox(width: 4),
                    ] else if (isDone) ...[
                      Icon(
                        Icons.check_circle_rounded,
                        size: 13,
                        color: textColor,
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      'Ch. ${track.level}',
                      style: context.text.labelMedium?.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _ChapterQuickNavDelegate oldDelegate) =>
      oldDelegate.tracks != tracks;
}

class _GlobalCurriculumBanner extends StatelessWidget {
  final int completedLessons;
  final int totalLessons;
  final Track? activeTrack;
  final DailyLessonSummary? activeLesson;
  final VoidCallback? onResume;

  const _GlobalCurriculumBanner({
    required this.completedLessons,
    required this.totalLessons,
    this.activeTrack,
    this.activeLesson,
    this.onResume,
  });

  static const _months = [
    'janv.',
    'févr.',
    'mars',
    'avr.',
    'mai',
    'juin',
    'juil.',
    'août',
    'sept.',
    'oct.',
    'nov.',
    'déc.',
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final ratio = totalLessons > 0 ? completedLessons / totalLessons : 0.0;
    final percent = (ratio * 100).round();

    String? etaLabel;
    if (activeTrack != null &&
        activeTrack!.totalLessons > activeTrack!.completedLessons) {
      final remaining =
          activeTrack!.totalLessons - activeTrack!.completedLessons;
      final eta = DateTime.now().add(Duration(days: remaining));
      etaLabel =
          'Encore $remaining cours dans Ch. ${activeTrack!.level} · Fin estimée le ${eta.day} ${_months[eta.month - 1]}';
    }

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
          if (etaLabel != null) ...[
            const SizedBox(height: 8),
            Text(
              etaLabel,
              style: context.text.labelSmall?.copyWith(
                color: tokens.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Bannière rectangulaire d'un chapitre (débloqué, validé ou cadenassé), repliable.
class _ChapterRectangleBanner extends StatelessWidget {
  final Track track;
  final bool isLocked;
  final bool isDone;
  final bool isCollapsed;
  final VoidCallback onToggleCollapse;
  final VoidCallback onLockedTap;

  const _ChapterRectangleBanner({
    required this.track,
    required this.isLocked,
    required this.isDone,
    required this.isCollapsed,
    required this.onToggleCollapse,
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
        onTap: isLocked ? onLockedTap : onToggleCollapse,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md + 4,
            vertical: AppSpacing.md + 4,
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
                  const SizedBox(width: 6),
                  InkResponse(
                    onTap: onToggleCollapse,
                    radius: 18,
                    child: Icon(
                      isCollapsed
                          ? Icons.expand_more_rounded
                          : Icons.expand_less_rounded,
                      size: 20,
                      color: isLocked ? tokens.textMuted : fgColor,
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

/// Ligne de cours circulaire sur chemin sinueux fluide, avec Jalons, Boss et Anneau de progression.
class _LessonCircleRow extends StatelessWidget {
  final _LessonCircleItem item;
  final VoidCallback onTapUnlocked;
  final VoidCallback onLockedTap;

  const _LessonCircleRow({
    required this.item,
    required this.onTapUnlocked,
    required this.onLockedTap,
  });

  static double xRatioFor(int index) => 0.50 + 0.16 * math.sin(index * 1.05);

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final lesson = item.lesson;
    final isLocked = lesson.status == LessonProgressStatus.LOCKED;
    final isDone = lesson.status == LessonProgressStatus.COMPLETED;
    final isInProgress = lesson.status == LessonProgressStatus.IN_PROGRESS;
    final isActive =
        isInProgress || lesson.status == LessonProgressStatus.AVAILABLE;
    final kind = _stepNodeKindFor(item.indexInChapter, item.totalInChapter);

    final double rowHeight = isActive ? 162.0 : 138.0;
    final double baseSize = switch (kind) {
      _StepNodeKind.boss => 64.0,
      _StepNodeKind.milestone => 60.0,
      _StepNodeKind.standard => 54.0,
    };
    final double circleSize = isActive ? math.max(baseSize, 66.0) : baseSize;
    final double circleCenterY = isActive ? 68.0 : 54.0;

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

          final IconData unlockedIcon = switch (kind) {
            _StepNodeKind.boss => Icons.emoji_events_rounded,
            _StepNodeKind.milestone => Icons.flag_rounded,
            _StepNodeKind.standard =>
              isDone ? Icons.check_rounded : Icons.play_arrow_rounded,
          };

          final (
            IconData icon,
            Color circleBg,
            Color borderColor,
            Color iconColor,
          ) = isDone
              ? (
                  kind == _StepNodeKind.standard
                      ? Icons.check_rounded
                      : unlockedIcon,
                  tokens.success,
                  tokens.success,
                  Colors.white,
                )
              : isActive
                  ? (
                      unlockedIcon,
                      tokens.brand,
                      tokens.brandBright,
                      tokens.onBrand,
                    )
                  : (
                      Icons.lock_rounded,
                      tokens.surfaceAlt,
                      kind == _StepNodeKind.boss
                          ? tokens.brand.withValues(alpha: 0.45)
                          : tokens.border,
                      tokens.textMuted,
                    );

          final String stepNum =
              (item.indexInChapter + 1).toString().padLeft(2, '0');
          final String captionTitle = isLocked
              ? switch (kind) {
                  _StepNodeKind.boss => 'Boss Chapitre ${item.chapterLevel}',
                  _StepNodeKind.milestone => 'Jalon $stepNum',
                  _StepNodeKind.standard => 'Étape $stepNum',
                }
              : lesson.title;
          final String captionSub = isLocked
              ? 'Verrouillé'
              : isDone
                  ? 'Validé · ${lesson.estimatedMinutes} min'
                  : isInProgress
                      ? '${(lesson.scrollOffsetRatio.clamp(0.0, 1.0) * 100).round()}% · ${lesson.estimatedMinutes} min'
                      : '${lesson.estimatedMinutes} min';

          final String? topBadgeText = isActive
              ? (isInProgress ? 'REPRENDRE' : 'COMMENCER')
              : kind == _StepNodeKind.boss
                  ? 'BOSS CH. ${item.chapterLevel}'
                  : kind == _StepNodeKind.milestone
                      ? 'JALON $stepNum'
                      : null;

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
              if (topBadgeText != null)
                Positioned(
                  left: (currX - 66).clamp(0.0, math.max(0.0, width - 132)),
                  top: 2,
                  width: 132,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isActive ? tokens.brandSoft : tokens.surface,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(
                          color: isActive ? tokens.brand : tokens.border,
                        ),
                      ),
                      child: Text(
                        topBadgeText,
                        style: context.text.labelSmall?.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                          color: isActive
                              ? tokens.brandBright
                              : tokens.textMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              if (isInProgress)
                Positioned(
                  left: currX - (circleSize + 12) / 2,
                  top: circleCenterY - (circleSize + 12) / 2,
                  width: circleSize + 12,
                  height: circleSize + 12,
                  child: CustomPaint(
                    painter: _ActiveProgressRingPainter(
                      progress: lesson.scrollOffsetRatio.clamp(0.05, 1.0),
                      trackColor: tokens.brandSoft,
                      activeColor: tokens.brandBright,
                    ),
                  ),
                ),
              Positioned(
                left: currX - circleSize / 2,
                top: circleCenterY - circleSize / 2,
                child: Semantics(
                  button: true,
                  enabled: !isLocked,
                  label:
                      'Cours $stepNum : ${lesson.title}, ${isLocked ? "verrouillé" : (isDone ? "terminé" : (isInProgress ? "en cours" : "disponible"))}',
                  child: GestureDetector(
                    onTap: isLocked ? onLockedTap : onTapUnlocked,
                  child: Container(
                    width: circleSize,
                    height: circleSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: circleBg,
                      border: Border.all(
                        color: isActive ? tokens.surface : borderColor,
                        width: isActive
                            ? 3.0
                            : (kind == _StepNodeKind.boss ? 2.4 : 1.8),
                      ),
                      boxShadow: [
                        if (isActive && !isInProgress)
                          BoxShadow(
                            color: tokens.brand.withValues(alpha: 0.28),
                            blurRadius: 0,
                            spreadRadius: 3,
                          ),
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isLocked
                                ? 0.03
                                : tokens.cardShadowAlpha.clamp(0.04, 0.12),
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
              ),
              Positioned(
                left: labelLeft,
                top: circleCenterY + circleSize / 2 + 10,
                width: labelWidth,
                child: GestureDetector(
                  onTap: isLocked ? onLockedTap : onTapUnlocked,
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
                      const SizedBox(height: 3),
                      Text(
                        captionSub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: context.text.labelSmall?.copyWith(
                          fontSize: 11,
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

class _ActiveProgressRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color activeColor;

  const _ActiveProgressRingPainter({
    required this.progress,
    required this.trackColor,
    required this.activeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - 4) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5,
    );

    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _ActiveProgressRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.activeColor != activeColor;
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

class _ChapterExamRow extends StatelessWidget {
  final _ChapterExamItem item;
  final VoidCallback onTap;

  const _ChapterExamRow({
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final exam = item.exam;
    final isLocked = exam.status == ChapterExamStatus.LOCKED;
    final isCooldown = exam.status == ChapterExamStatus.COOLDOWN;
    final isPassed = exam.status == ChapterExamStatus.PASSED;

    final Color accent = isPassed
        ? tokens.success
        : isCooldown
            ? tokens.warning
            : isLocked
                ? tokens.textMuted
                : tokens.brandBright;

    final String subtitle = isPassed
        ? 'Validé (${exam.lastScorePercent ?? 70} %) · Chapitre suivant débloqué'
        : isCooldown
            ? 'Échoué (${exam.lastScorePercent ?? 0} %) · Reprise demain à 00h00'
            : isLocked
                ? 'Terminez les ${item.track.totalLessons} leçons pour débloquer (${item.track.completedLessons}/${item.track.totalLessons})'
                : 'Disponible maintenant · ${exam.questionCount} questions (≥ ${exam.requiredScorePercent} %)';

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.lg),
      child: SurfaceCard(
        onTap: onTap,
        borderColor: isLocked ? tokens.border : accent,
        color: isLocked ? tokens.surfaceElevated : null,
        child: Row(
          children: [
            IconTile(
              icon: isPassed
                  ? Icons.verified_rounded
                  : isCooldown
                      ? Icons.hourglass_top_rounded
                      : isLocked
                          ? Icons.lock_rounded
                          : Icons.workspace_premium_rounded,
              color: accent,
              size: 42,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Examen final du Chapitre ${item.track.level} (${exam.questionCount} Q)',
                    style: context.text.titleSmall?.copyWith(
                      color: isLocked ? tokens.textMuted : tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: context.text.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(
              isLocked ? Icons.lock_outline_rounded : Icons.chevron_right_rounded,
              color: accent,
            ),
          ],
        ),
      ),
    );
  }
}


class _SpringBootFastTrackCard extends StatelessWidget {
  final VoidCallback onTap;

  const _SpringBootFastTrackCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return SurfaceCard(
      onTap: onTap,
      borderColor: tokens.brand,
      child: Row(
        children: [
          IconTile(
            icon: Icons.rocket_launch_rounded,
            color: tokens.brandBright,
            size: 42,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Vous maîtrisez déjà Java ? Débloquez Spring Boot',
                  style: context.text.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  'Test global (20 Q · ≥ 70 %) → accès direct Chapitre 3 + badge Passeport Spring Boot',
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Icon(
            Icons.chevron_right_rounded,
            color: tokens.brand,
          ),
        ],
      ),
    );
  }
}
