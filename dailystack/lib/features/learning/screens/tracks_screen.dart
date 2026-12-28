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

class TracksScreen extends ConsumerWidget {
  const TracksScreen({super.key});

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

    return Scaffold(
      body: Column(
        children: [
          const ScreenHeader(
            title: 'Apprendre',
            subtitle: 'Parcours Java & Spring Boot en 5 modules',
          ),
          Expanded(
            child: tracksState.isLoading && tracksState.tracks.isEmpty
                ? const AppLoadingView(message: 'Chargement des modules...')
                : tracksState.error != null && tracksState.tracks.isEmpty
                    ? AppErrorView(
                        message: tracksState.error!,
                        onRetry: notifier.loadTracks,
                      )
                    : backendTracks.isEmpty
                        ? AppEmptyView(
                            title: 'Aucun module disponible',
                            subtitle:
                                'Impossible de charger les modules pour le moment.',
                            icon: Icons.auto_stories_outlined,
                            onAction: notifier.loadTracks,
                            actionLabel: 'Actualiser',
                          )
                        : RefreshIndicator(
                            onRefresh: notifier.loadTracks,
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.md,
                                AppSpacing.xs,
                                AppSpacing.md,
                                108,
                              ),
                              children: [
                                if (totalLessons > 0) ...[
                                  _GlobalCurriculumBanner(
                                    completedLessons: completedLessons,
                                    totalLessons: totalLessons,
                                  ),
                                  const SizedBox(height: AppSpacing.lg),
                                ],
                                _ModulesGameMap(
                                  tracks: backendTracks,
                                  onModuleTap: (track) =>
                                      _openModuleSheet(context, track, notifier),
                                ),
                              ],
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  void _openModuleSheet(
    BuildContext context,
    Track track,
    TracksNotifier notifier,
  ) {
    final isLocked = track.lessons.isNotEmpty &&
        track.lessons.every((l) => l.status == LessonProgressStatus.LOCKED);

    HapticFeedback.selectionClick();
    if (isLocked) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Terminez le module ${track.level - 1} pour débloquer « ${track.title} ».',
            ),
          ),
        );
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.tokens.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => _ModuleLessonsSheet(
        track: track,
        onLessonTap: (lessonId) async {
          Navigator.of(sheetCtx).pop();
          await context.push('/lessons/$lessonId');
          await notifier.loadTracks();
        },
      ),
    );
  }
}

class _GlobalCurriculumBanner extends StatelessWidget {
  final int completedLessons;
  final int totalLessons;

  const _GlobalCurriculumBanner({
    required this.completedLessons,
    required this.totalLessons,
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
                      '$completedLessons sur $totalLessons leçons validées',
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              TagPill(
                label: '$percent%',
                color: tokens.brandBright,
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

/// Carte de jeu affichant tous les modules en ronds reliés par un chemin continu.
class _ModulesGameMap extends StatelessWidget {
  final List<Track> tracks;
  final void Function(Track track) onModuleTap;

  const _ModulesGameMap({
    required this.tracks,
    required this.onModuleTap,
  });

  static const double _rowHeight = 166.0;
  static const double _topPad = 20.0;

  static double _xRatioFor(int index) {
    return 0.50 + 0.17 * math.sin(index * 1.15);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final totalHeight = _topPad + tracks.length * _rowHeight;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final centers = <Offset>[
          for (var i = 0; i < tracks.length; i++)
            Offset(
              width * _xRatioFor(i),
              _topPad + i * _rowHeight + 48.0,
            ),
        ];

        return SizedBox(
          width: width,
          height: totalHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _ModulesPathPainter(
                    centers: centers,
                    tracks: tracks,
                    tokens: tokens,
                  ),
                ),
              ),
              for (var i = 0; i < tracks.length; i++)
                _buildModuleNode(
                  context,
                  track: tracks[i],
                  center: centers[i],
                  maxWidth: width,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildModuleNode(
    BuildContext context, {
    required Track track,
    required Offset center,
    required double maxWidth,
  }) {
    final tokens = context.tokens;
    final isLocked = track.lessons.isNotEmpty &&
        track.lessons.every((l) => l.status == LessonProgressStatus.LOCKED);
    final isDone =
        track.totalLessons > 0 && track.completedLessons >= track.totalLessons;
    final isActive = !isLocked && !isDone;
    final ratio = track.totalLessons > 0
        ? track.completedLessons / track.totalLessons
        : 0.0;

    final double outerSize = isActive ? 96.0 : 84.0;
    final double innerSize = isActive ? 78.0 : 68.0;
    final double labelWidth = math.min(200.0, maxWidth - 16.0);
    final double labelLeft = (center.dx - labelWidth / 2)
        .clamp(0.0, math.max(0.0, maxWidth - labelWidth));

    final Color ringColor = isDone
        ? tokens.success
        : isActive
            ? tokens.brandBright
            : tokens.border;

    final Color circleBg = isDone
        ? tokens.success
        : isActive
            ? tokens.brandSoft
            : tokens.surfaceAlt;

    return Stack(
      children: [
        // Rond du module avec anneau de progression
        Positioned(
          left: center.dx - outerSize / 2,
          top: center.dy - outerSize / 2,
          child: GestureDetector(
            onTap: () => onModuleTap(track),
            child: SizedBox(
              width: outerSize,
              height: outerSize,
              child: CustomPaint(
                painter: _ModuleRingPainter(
                  progress: isDone ? 1.0 : ratio,
                  trackColor: tokens.border,
                  progressColor: ringColor,
                  strokeWidth: isActive ? 4.5 : 3.5,
                ),
                child: Center(
                  child: Container(
                    width: innerSize,
                    height: innerSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: circleBg,
                      border: Border.all(
                        color: isLocked
                            ? tokens.border
                            : ringColor.withValues(alpha: 0.65),
                        width: isActive ? 2.0 : 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.32),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Center(
                      child: isLocked
                          ? Icon(
                              Icons.lock_rounded,
                              size: 28,
                              color: tokens.textMuted,
                            )
                          : isDone
                              ? const Icon(
                                  Icons.check_rounded,
                                  size: 32,
                                  color: Colors.white,
                                )
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${track.level}',
                                      style: context.text.headlineSmall?.copyWith(
                                        color: tokens.brandBright,
                                        height: 1.0,
                                      ),
                                    ),
                                    Text(
                                      '${track.completedLessons}/${track.totalLessons}',
                                      style: AppTheme.monoStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: tokens.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        // Titre & statut sous le rond
        Positioned(
          left: labelLeft,
          top: center.dy + outerSize / 2 + 6,
          width: labelWidth,
          child: GestureDetector(
            onTap: () => onModuleTap(track),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: context.text.titleSmall?.copyWith(
                    color: isLocked ? tokens.textMuted : tokens.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isLocked
                      ? 'Niveau ${track.level} · Verrouillé'
                      : isDone
                          ? 'Niveau ${track.level} · Validé'
                          : 'Niveau ${track.level} · En cours',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: context.text.labelSmall?.copyWith(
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
  }
}

class _ModuleRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color progressColor;
  final double strokeWidth;

  const _ModuleRingPainter({
    required this.progress,
    required this.trackColor,
    required this.progressColor,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress.clamp(0.0, 1.0),
        false,
        Paint()
          ..color = progressColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ModuleRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.progressColor != progressColor;
}

class _ModulesPathPainter extends CustomPainter {
  final List<Offset> centers;
  final List<Track> tracks;
  final AppThemeTokens tokens;

  const _ModulesPathPainter({
    required this.centers,
    required this.tracks,
    required this.tokens,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (centers.length < 2) return;

    for (var i = 0; i < centers.length - 1; i++) {
      final p0 = centers[i];
      final p1 = centers[i + 1];
      final midY = (p0.dy + p1.dy) / 2;

      final path = Path()
        ..moveTo(p0.dx, p0.dy)
        ..cubicTo(p0.dx, midY, p1.dx, midY, p1.dx, p1.dy);

      final nextLocked = tracks[i + 1].lessons.isNotEmpty &&
          tracks[i + 1]
              .lessons
              .every((l) => l.status == LessonProgressStatus.LOCKED);
      final currentDone = tracks[i].totalLessons > 0 &&
          tracks[i].completedLessons >= tracks[i].totalLessons;

      if (!nextLocked) {
        canvas.drawPath(
          path,
          Paint()
            ..color = currentDone
                ? tokens.success.withValues(alpha: 0.75)
                : tokens.brand.withValues(alpha: 0.80)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.0
            ..strokeCap = StrokeCap.round,
        );
      } else {
        final dashPaint = Paint()
          ..color = tokens.border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round;
        for (final metric in path.computeMetrics()) {
          const dashLen = 7.0;
          const gapLen = 8.0;
          double d = 0.0;
          while (d < metric.length) {
            final end = math.min(d + dashLen, metric.length);
            canvas.drawPath(metric.extractPath(d, end), dashPaint);
            d += dashLen + gapLen;
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ModulesPathPainter oldDelegate) =>
      oldDelegate.centers != centers ||
      oldDelegate.tracks != tracks ||
      oldDelegate.tokens != tokens;
}

class _ModuleLessonsSheet extends StatelessWidget {
  final Track track;
  final void Function(int lessonId) onLessonTap;

  const _ModuleLessonsSheet({
    required this.track,
    required this.onLessonTap,
  });

  DailyLessonSummary? _nextLesson() {
    for (final l in track.lessons) {
      if (l.status == LessonProgressStatus.IN_PROGRESS) return l;
    }
    for (final l in track.lessons) {
      if (l.status == LessonProgressStatus.AVAILABLE) return l;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final progress = track.totalLessons > 0
        ? track.completedLessons / track.totalLessons
        : 0.0;
    final nextLesson = _nextLesson();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (ctx, scrollController) => Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: tokens.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    TagPill(
                      label: 'Module ${track.level}',
                      color: tokens.brandBright,
                    ),
                    const Spacer(),
                    Text(
                      '${track.completedLessons}/${track.totalLessons} leçons',
                      style: AppTheme.monoStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: tokens.brandBright,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs + 2),
                Text(track.title, style: context.text.titleLarge),
                if (track.description != null &&
                    track.description!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(track.description!, style: context.text.bodySmall),
                ],
                const SizedBox(height: AppSpacing.sm + 2),
                ProgressBar(value: progress, color: tokens.brand, height: 6),
                if (nextLesson != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  PrimaryButton(
                    label: 'Continuer : ${nextLesson.title}',
                    icon: Icons.play_arrow_rounded,
                    onPressed: () => onLessonTap(nextLesson.id),
                  ),
                ],
              ],
            ),
          ),
          Divider(height: 1, color: tokens.border),
          Expanded(
            child: ListView.separated(
              controller: scrollController,
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount: track.lessons.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) {
                final lesson = track.lessons[index];
                final isDone = lesson.status == LessonProgressStatus.COMPLETED;
                final isActive =
                    lesson.status == LessonProgressStatus.IN_PROGRESS ||
                        lesson.status == LessonProgressStatus.AVAILABLE;
                final isLocked = lesson.status == LessonProgressStatus.LOCKED;

                final (IconData icon, Color color, String label) = isDone
                    ? (Icons.check_rounded, tokens.success, 'Validée')
                    : isActive
                        ? (Icons.play_arrow_rounded, tokens.brandBright, 'À suivre')
                        : (Icons.lock_rounded, tokens.textMuted, 'Verrouillée');

                return SurfaceCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.sm + 4,
                  ),
                  color: isActive ? tokens.brandSoft : tokens.surfaceAlt,
                  borderColor: isActive
                      ? tokens.brand.withValues(alpha: 0.5)
                      : tokens.border,
                  onTap: () {
                    if (isLocked) {
                      HapticFeedback.selectionClick();
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Terminez la leçon précédente pour débloquer ce cours.',
                            ),
                          ),
                        );
                      return;
                    }
                    onLessonTap(lesson.id);
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color.withValues(alpha: 0.16),
                        ),
                        child: Icon(icon, size: 18, color: color),
                      ),
                      const SizedBox(width: AppSpacing.sm + 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${(index + 1).toString().padLeft(2, '0')} · ${lesson.title}',
                              style: context.text.titleSmall?.copyWith(
                                color: isLocked
                                    ? tokens.textMuted
                                    : tokens.textPrimary,
                              ),
                            ),
                            Text(
                              '$label · ${lesson.estimatedMinutes} min',
                              style: context.text.bodySmall?.copyWith(
                                color: isActive ? tokens.brandBright : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!isLocked)
                        Icon(
                          Icons.chevron_right_rounded,
                          color: tokens.textMuted,
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
