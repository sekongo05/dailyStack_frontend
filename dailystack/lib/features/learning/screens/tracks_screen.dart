import 'dart:convert';
import 'package:flutter/material.dart';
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

class TracksScreen extends ConsumerWidget {
  const TracksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracksState = ref.watch(tracksNotifierProvider);
    final notifier = ref.read(tracksNotifierProvider.notifier);

    final backendTracks = tracksState.tracks
        .where((t) => t.domainCode.toUpperCase() == 'BACKEND')
        .toList();
    final visibleTracks = tracksState.onlyTodo
        ? backendTracks
            .where(
              (t) => t.lessons.any(
                (l) =>
                    l.status == LessonProgressStatus.IN_PROGRESS ||
                    l.status == LessonProgressStatus.AVAILABLE,
              ),
            )
            .toList()
        : backendTracks;

    return Scaffold(
      body: Column(
        children: [
          const ScreenHeader(
            title: 'Apprendre',
            subtitle: 'Parcours progressifs Java & Spring Boot',
          ),
          _buildFilters(tracksState, notifier),
          Expanded(
            child: tracksState.isLoading && tracksState.tracks.isEmpty
                ? const AppLoadingView(message: 'Chargement des parcours...')
                : tracksState.error != null && tracksState.tracks.isEmpty
                    ? AppErrorView(
                        message: tracksState.error!,
                        onRetry: notifier.loadTracks,
                      )
                    : visibleTracks.isEmpty
                        ? AppEmptyView(
                            title: 'Aucun parcours trouvé',
                            subtitle:
                                'Essayez de modifier vos filtres de domaine ou de niveau.',
                            icon: Icons.auto_stories_outlined,
                            onAction: notifier.resetFilters,
                            actionLabel: 'Réinitialiser les filtres',
                          )
                        : RefreshIndicator(
                            onRefresh: notifier.loadTracks,
                            child: ListView.separated(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.md,
                                AppSpacing.sm,
                                AppSpacing.md,
                                AppSpacing.xl,
                              ),
                              itemCount: visibleTracks.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: AppSpacing.md),
                              itemBuilder: (context, index) => _TrackCard(
                                track: visibleTracks[index],
                                onLessonTap: (lessonId) async {
                                  await context.push('/lessons/$lessonId');
                                  await notifier.loadTracks();
                                },
                              ),
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(TracksState state, TracksNotifier notifier) {
    const levelNames = {
      1: 'Amateur',
      2: 'Débutant',
      3: 'Junior',
      4: 'Senior',
      5: 'Expert',
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          FilterChip(
            label: const Text('À faire'),
            selected: state.onlyTodo,
            onSelected: notifier.setOnlyTodo,
          ),
          const SizedBox(width: AppSpacing.xs + 2),
          FilterChip(
            label: const Text('Tous'),
            selected: state.selectedLevel == null && !state.onlyTodo,
            onSelected: (_) {
              notifier.setOnlyTodo(false);
              notifier.setFilters(level: null, updateLevel: true);
            },
          ),
          const SizedBox(width: AppSpacing.sm),
          for (var lvl = 1; lvl <= 5; lvl++) ...[
            ChoiceChip(
              label: Text('Niv. $lvl · ${levelNames[lvl]}'),
              selected: state.selectedLevel == lvl,
              onSelected: (selected) => notifier.setFilters(
                level: selected ? lvl : null,
                updateLevel: true,
              ),
            ),
            const SizedBox(width: AppSpacing.xs + 2),
          ],
        ],
      ),
    );
  }
}

class _TrackCard extends StatelessWidget {
  final Track track;
  final void Function(int lessonId) onLessonTap;

  const _TrackCard({required this.track, required this.onLessonTap});

  @override
  Widget build(BuildContext context) {
    final progress = track.totalLessons > 0
        ? track.completedLessons / track.totalLessons
        : 0.0;

    return SurfaceCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TagPill(
                label: 'Niveau ${track.level}',
                color: AppColors.brand,
                icon: Icons.workspace_premium_rounded,
              ),
              const Spacer(),
              Text(
                '${track.completedLessons}/${track.totalLessons} leçons',
                style: AppTheme.monoStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.brandBright,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(track.title, style: context.text.titleLarge),
          if (track.description != null && track.description!.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(track.description!, style: context.text.bodySmall),
          ],
          const SizedBox(height: AppSpacing.md),
          ProgressBar(value: progress, color: AppColors.brand, height: 7),
          if (track.lessons.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            for (var i = 0; i < track.lessons.length; i++)
              _RoadmapLessonNode(
                lesson: track.lessons[i],
                isFirst: i == 0,
                isLast: i == track.lessons.length - 1,
                onTap: () => onLessonTap(track.lessons[i].id),
              ),
          ],
        ],
      ),
    );
  }
}

class _RoadmapLessonNode extends StatelessWidget {
  final DailyLessonSummary lesson;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onTap;

  const _RoadmapLessonNode({
    required this.lesson,
    required this.isFirst,
    required this.isLast,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isLocked = lesson.status == LessonProgressStatus.LOCKED;
    final isDone = lesson.status == LessonProgressStatus.COMPLETED;
    final isActive = lesson.status == LessonProgressStatus.IN_PROGRESS ||
        lesson.status == LessonProgressStatus.AVAILABLE;

    final (icon, nodeColor, statusLabel) = switch (lesson.status) {
      LessonProgressStatus.COMPLETED => (
          Icons.check_rounded,
          AppColors.success,
          'Validée',
        ),
      LessonProgressStatus.IN_PROGRESS => (
          Icons.play_arrow_rounded,
          AppColors.brandBright,
          'En cours',
        ),
      LessonProgressStatus.AVAILABLE => (
          Icons.bolt_rounded,
          AppColors.brandBright,
          'À suivre',
        ),
      LessonProgressStatus.LOCKED => (
          Icons.lock_outline_rounded,
          context.palette.textMuted,
          'Verrouillée',
        ),
    };

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 34,
            child: Column(
              children: [
                Container(
                  width: 2,
                  height: 14,
                  color: isFirst
                      ? Colors.transparent
                      : (isDone ? AppColors.success : context.palette.border),
                ),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isActive
                        ? AppColors.brand.withValues(alpha: 0.22)
                        : isDone
                            ? AppColors.success.withValues(alpha: 0.16)
                            : context.palette.surfaceAlt,
                    border: Border.all(
                      color: isLocked ? context.palette.border : nodeColor,
                      width: isActive ? 2.0 : 1.4,
                    ),
                  ),
                  child: Icon(icon, size: 16, color: nodeColor),
                ),
                Expanded(
                  child: Container(
                    width: 2,
                    color: isLast
                        ? Colors.transparent
                        : (isDone ? AppColors.success : context.palette.border),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm + 2),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : AppSpacing.sm + 2),
              child: Material(
                color: isActive
                    ? AppColors.brand.withValues(alpha: 0.08)
                    : context.palette.surfaceAlt.withValues(
                        alpha: isLocked ? 0.45 : 0.75,
                      ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  side: BorderSide(
                    color: isActive
                        ? AppColors.brand.withValues(alpha: 0.55)
                        : context.palette.border,
                    width: isActive ? 1.4 : 1.0,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: isLocked ? null : onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm + 4,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                lesson.title,
                                style: context.text.titleSmall?.copyWith(
                                  color: isLocked
                                      ? context.palette.textMuted
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '$statusLabel · ${lesson.estimatedMinutes} min',
                                style: context.text.bodySmall?.copyWith(
                                  color: isActive ? AppColors.brandBright : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!isLocked)
                          Icon(
                            Icons.chevron_right_rounded,
                            color: isActive
                                ? AppColors.brandBright
                                : context.palette.textMuted,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
