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
            _GameRopePath(
              lessons: track.lessons,
              onLessonTap: onLessonTap,
            ),
          ],
        ],
      ),
    );
  }
}

class _GameRopePath extends StatelessWidget {
  final List<DailyLessonSummary> lessons;
  final void Function(int lessonId) onLessonTap;

  const _GameRopePath({
    required this.lessons,
    required this.onLessonTap,
  });

  static const double _rowHeight = 96.0;
  static const double _topPad = 28.0;

  /// Position horizontale normalisée (0..1) en courbe en S façon carte de jeu.
  static double _xRatioFor(int index) {
    const pattern = [0.16, 0.34, 0.84, 0.66];
    return pattern[index % pattern.length];
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final totalHeight = _topPad + lessons.length * _rowHeight;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final centers = <Offset>[
          for (var i = 0; i < lessons.length; i++)
            Offset(
              width * _xRatioFor(i),
              _topPad + i * _rowHeight + _rowHeight * 0.35,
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
                  painter: _RopePainter(
                    centers: centers,
                    lessons: lessons,
                    tokens: tokens,
                  ),
                ),
              ),
              for (var i = 0; i < lessons.length; i++)
                _buildPositionedNode(
                  context,
                  index: i,
                  center: centers[i],
                  maxWidth: width,
                  lesson: lessons[i],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPositionedNode(
    BuildContext context, {
    required int index,
    required Offset center,
    required double maxWidth,
    required DailyLessonSummary lesson,
  }) {
    final tokens = context.tokens;
    final isLocked = lesson.status == LessonProgressStatus.LOCKED;
    final isDone = lesson.status == LessonProgressStatus.COMPLETED;
    final isActive = lesson.status == LessonProgressStatus.IN_PROGRESS ||
        lesson.status == LessonProgressStatus.AVAILABLE;

    final double nodeSize = isActive ? 54.0 : 46.0;
    final bool labelOnRight = _xRatioFor(index) < 0.50;

    final (IconData icon, Color nodeBg, Color nodeBorder, Color iconColor, String statusLabel) =
        switch (lesson.status) {
      LessonProgressStatus.COMPLETED => (
          Icons.check_rounded,
          tokens.success,
          tokens.success,
          Colors.white,
          'Validée',
        ),
      LessonProgressStatus.IN_PROGRESS => (
          Icons.play_arrow_rounded,
          tokens.brand,
          tokens.brandBright,
          tokens.onBrand,
          'En cours',
        ),
      LessonProgressStatus.AVAILABLE => (
          Icons.bolt_rounded,
          tokens.brand,
          tokens.brandBright,
          tokens.onBrand,
          'À suivre',
        ),
      LessonProgressStatus.LOCKED => (
          Icons.lock_rounded,
          tokens.surfaceAlt,
          tokens.border,
          tokens.textMuted,
          'Verrouillée',
        ),
    };

    void handleTap() {
      HapticFeedback.selectionClick();
      if (isLocked) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Terminez les leçons du niveau précédent pour débloquer ce palier.',
              ),
            ),
          );
        return;
      }
      onLessonTap(lesson.id);
    }

    final labelLeft = labelOnRight ? center.dx + nodeSize / 2 + 12 : 0.0;
    final labelRight =
        labelOnRight ? 0.0 : (maxWidth - center.dx) + nodeSize / 2 + 12;

    return Stack(
      children: [
        // Carte d'intitulé reliée au nœud
        Positioned(
          left: labelLeft,
          right: labelRight,
          top: center.dy - 34,
          child: Material(
            color: isActive
                ? tokens.brandSoft
                : tokens.surfaceAlt.withValues(alpha: isLocked ? 0.55 : 0.90),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              side: BorderSide(
                color: isActive
                    ? tokens.brand.withValues(alpha: 0.70)
                    : tokens.border,
                width: isActive ? 1.4 : 1.0,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: handleTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm + 4,
                  vertical: AppSpacing.sm + 2,
                ),
                child: Column(
                  crossAxisAlignment: labelOnRight
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      lesson.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: labelOnRight ? TextAlign.start : TextAlign.end,
                      style: context.text.titleSmall?.copyWith(
                        fontSize: 13,
                        color: isLocked ? tokens.textMuted : tokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isLocked) ...[
                          Icon(
                            Icons.lock_rounded,
                            size: 11,
                            color: tokens.textMuted,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Flexible(
                          child: Text(
                            '$statusLabel · ${lesson.estimatedMinutes} min',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.labelSmall?.copyWith(
                              color: isActive
                                  ? tokens.brandBright
                                  : isDone
                                      ? tokens.success
                                      : tokens.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // Médaillon de la corde
        Positioned(
          left: center.dx - nodeSize / 2,
          top: center.dy - nodeSize / 2,
          child: GestureDetector(
            onTap: handleTap,
            child: Container(
              width: nodeSize,
              height: nodeSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: nodeBg,
                border: Border.all(
                  color: nodeBorder,
                  width: isActive ? 2.5 : 1.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                icon,
                size: isActive ? 24 : 20,
                color: iconColor,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Dessine une corde tressée courbe reliant chaque étape du parcours.
class _RopePainter extends CustomPainter {
  final List<Offset> centers;
  final List<DailyLessonSummary> lessons;
  final AppThemeTokens tokens;

  const _RopePainter({
    required this.centers,
    required this.lessons,
    required this.tokens,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (centers.length < 2) return;

    for (var i = 0; i < centers.length - 1; i++) {
      final p0 = centers[i];
      final p1 = centers[i + 1];
      final midY = (p0.dy + p1.dy) / 2;

      final segmentPath = Path()
        ..moveTo(p0.dx, p0.dy)
        ..cubicTo(p0.dx, midY, p1.dx, midY, p1.dx, p1.dy);

      final currentDone = lessons[i].status == LessonProgressStatus.COMPLETED;
      final nextUnlocked =
          lessons[i + 1].status != LessonProgressStatus.LOCKED;

      final Color ropeColor;
      if (currentDone && nextUnlocked) {
        ropeColor = tokens.success;
      } else if (nextUnlocked) {
        ropeColor = tokens.brand;
      } else {
        ropeColor = tokens.border;
      }

      // Ombre sous la corde
      canvas.drawPath(
        segmentPath.shift(const Offset(0, 2)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 9.0
          ..strokeCap = StrokeCap.round,
      );

      // Corps principal de la corde
      canvas.drawPath(
        segmentPath,
        Paint()
          ..color = ropeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6.5
          ..strokeCap = StrokeCap.round,
      );

      // Stries de cordage tressé le long de la courbe
      final notchPaint = Paint()
        ..color = Colors.black.withValues(alpha: nextUnlocked ? 0.28 : 0.40)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round;

      for (final metric in segmentPath.computeMetrics()) {
        const step = 11.0;
        for (double d = 8.0; d < metric.length - 8.0; d += step) {
          final tangent = metric.getTangentForOffset(d);
          if (tangent == null) continue;
          final angle = tangent.angle + math.pi / 3;
          final dx = math.cos(angle) * 3.0;
          final dy = math.sin(angle) * 3.0;
          canvas.drawLine(
            tangent.position - Offset(dx, dy),
            tangent.position + Offset(dx, dy),
            notchPaint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _RopePainter oldDelegate) =>
      oldDelegate.centers != centers ||
      oldDelegate.lessons != lessons ||
      oldDelegate.tokens != tokens;
}
