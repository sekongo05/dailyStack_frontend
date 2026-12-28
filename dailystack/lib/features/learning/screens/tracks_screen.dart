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

    final totalLessons =
        backendTracks.fold<int>(0, (sum, t) => sum + t.totalLessons);
    final completedLessons =
        backendTracks.fold<int>(0, (sum, t) => sum + t.completedLessons);

    return Scaffold(
      body: Column(
        children: [
          const ScreenHeader(
            title: 'Apprendre',
            subtitle: 'Cursus Java & Spring Boot en 5 paliers',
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
                                'Essayez de modifier vos filtres de niveau.',
                            icon: Icons.auto_stories_outlined,
                            onAction: notifier.resetFilters,
                            actionLabel: 'Réinitialiser les filtres',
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
                                if (totalLessons > 0 &&
                                    tracksState.selectedLevel == null) ...[
                                  _GlobalCurriculumBanner(
                                    completedLessons: completedLessons,
                                    totalLessons: totalLessons,
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                ],
                                for (var i = 0; i < visibleTracks.length; i++) ...[
                                  _TrackCard(
                                    key: ValueKey(
                                      'track_${visibleTracks[i].id}_${tracksState.selectedLevel}',
                                    ),
                                    track: visibleTracks[i],
                                    forceExpanded:
                                        tracksState.selectedLevel != null,
                                    onLessonTap: (lessonId) async {
                                      await context.push('/lessons/$lessonId');
                                      await notifier.loadTracks();
                                    },
                                  ),
                                  if (i < visibleTracks.length - 1)
                                    const SizedBox(height: AppSpacing.sm + 4),
                                ],
                              ],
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
            label: const Text('Tous'),
            selected: state.selectedLevel == null && !state.onlyTodo,
            onSelected: (_) {
              notifier.setOnlyTodo(false);
              notifier.setFilters(level: null, updateLevel: true);
            },
          ),
          const SizedBox(width: AppSpacing.xs + 2),
          FilterChip(
            label: const Text('À faire'),
            selected: state.onlyTodo,
            onSelected: notifier.setOnlyTodo,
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
                      'Progression du cursus',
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

class _TrackCard extends StatefulWidget {
  final Track track;
  final bool forceExpanded;
  final void Function(int lessonId) onLessonTap;

  const _TrackCard({
    super.key,
    required this.track,
    this.forceExpanded = false,
    required this.onLessonTap,
  });

  @override
  State<_TrackCard> createState() => _TrackCardState();
}

class _TrackCardState extends State<_TrackCard> {
  late bool _isExpanded;

  bool get _isTrackLocked =>
      widget.track.lessons.isNotEmpty &&
      widget.track.lessons
          .every((l) => l.status == LessonProgressStatus.LOCKED);

  bool get _isTrackDone =>
      widget.track.totalLessons > 0 &&
      widget.track.completedLessons >= widget.track.totalLessons;

  @override
  void initState() {
    super.initState();
    // Ouvre automatiquement le palier actif (ou si filtré explicitement) ;
    // replie les paliers déjà terminés ou verrouillés pour garder l'arborescence lisible.
    _isExpanded = widget.forceExpanded || (!_isTrackLocked && !_isTrackDone);
  }

  DailyLessonSummary? _nextLesson() {
    for (final l in widget.track.lessons) {
      if (l.status == LessonProgressStatus.IN_PROGRESS) return l;
    }
    for (final l in widget.track.lessons) {
      if (l.status == LessonProgressStatus.AVAILABLE) return l;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final tokens = context.tokens;
    final isLocked = _isTrackLocked;
    final isDone = _isTrackDone;
    final progress = track.totalLessons > 0
        ? track.completedLessons / track.totalLessons
        : 0.0;
    final nextLesson = !isLocked ? _nextLesson() : null;

    final (IconData stateIcon, Color stateColor, String stateLabel) = isLocked
        ? (Icons.lock_rounded, tokens.textMuted, 'Verrouillé')
        : isDone
            ? (Icons.check_circle_rounded, tokens.success, 'Terminé')
            : (Icons.play_circle_filled_rounded, tokens.brandBright, 'En cours');

    return SurfaceCard(
      padding: EdgeInsets.zero,
      borderColor: (!isLocked && !isDone)
          ? tokens.brand.withValues(alpha: 0.45)
          : tokens.border,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      IconTile(
                        icon: stateIcon,
                        color: stateColor,
                        size: 38,
                      ),
                      const SizedBox(width: AppSpacing.sm + 4),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  'Niveau ${track.level}',
                                  style: context.text.labelMedium?.copyWith(
                                    color: stateColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '· $stateLabel',
                                  style: context.text.labelSmall?.copyWith(
                                    color: tokens.textMuted,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              track.title,
                              style: context.text.titleMedium?.copyWith(
                                color: isLocked
                                    ? tokens.textMuted
                                    : tokens.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${track.completedLessons}/${track.totalLessons}',
                            style: AppTheme.monoStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: stateColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Icon(
                            _isExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 20,
                            color: tokens.textMuted,
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (isLocked && track.level > 1) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Terminez le niveau ${track.level - 1} pour débloquer ces ${track.totalLessons} leçons.',
                      style: context.text.bodySmall,
                    ),
                  ] else ...[
                    if (track.description != null &&
                        track.description!.isNotEmpty &&
                        _isExpanded) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(track.description!, style: context.text.bodySmall),
                    ],
                    const SizedBox(height: AppSpacing.sm + 4),
                    ProgressBar(
                      value: progress,
                      color: isDone ? tokens.success : tokens.brand,
                      height: 6,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_isExpanded && track.lessons.isNotEmpty) ...[
            Divider(height: 1, color: tokens.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (nextLesson != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm + 4,
                        vertical: AppSpacing.sm + 2,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.brandSoft,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(
                          color: tokens.brand.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.play_arrow_rounded,
                            size: 20,
                            color: tokens.brandBright,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Prochaine leçon',
                                  style: context.text.labelSmall?.copyWith(
                                    color: tokens.brandBright,
                                  ),
                                ),
                                Text(
                                  nextLesson.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.titleSmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 36),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              backgroundColor: tokens.brand,
                              foregroundColor: tokens.onBrand,
                            ),
                            onPressed: () => widget.onLessonTap(nextLesson.id),
                            child: const Text('Ouvrir'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  _GameRopePath(
                    lessons: track.lessons,
                    onLessonTap: widget.onLessonTap,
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

class _GameRopePath extends StatelessWidget {
  final List<DailyLessonSummary> lessons;
  final void Function(int lessonId) onLessonTap;

  const _GameRopePath({
    required this.lessons,
    required this.onLessonTap,
  });

  static const double _rowHeight = 124.0;
  static const double _topPad = 24.0;

  /// Courbe sinusoïdale douce centrée (style Duolingo épuré).
  static double _xRatioFor(int index) {
    return 0.50 + 0.18 * math.sin(index * 1.05);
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
              _topPad + i * _rowHeight + 32.0,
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

    final double nodeSize = isActive ? 60.0 : 52.0;
    final double labelWidth = math.min(220.0, maxWidth - 24.0);
    final double labelLeft = (center.dx - labelWidth / 2)
        .clamp(0.0, math.max(0.0, maxWidth - labelWidth));

    final (IconData icon, Color nodeBg, Color nodeBorder, Color iconColor) =
        switch (lesson.status) {
      LessonProgressStatus.COMPLETED => (
          Icons.check_rounded,
          tokens.success,
          tokens.success,
          Colors.white,
        ),
      LessonProgressStatus.IN_PROGRESS => (
          Icons.play_arrow_rounded,
          tokens.brand,
          tokens.brandBright,
          tokens.onBrand,
        ),
      LessonProgressStatus.AVAILABLE => (
          Icons.bolt_rounded,
          tokens.brand,
          tokens.brandBright,
          tokens.onBrand,
        ),
      LessonProgressStatus.LOCKED => (
          Icons.lock_rounded,
          tokens.surfaceAlt,
          tokens.border,
          tokens.textMuted,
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

    return Stack(
      children: [
        // Médaillon cliquable sur la courbe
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
                  width: isActive ? 2.5 : 1.6,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.32),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                icon,
                size: isActive ? 26 : 21,
                color: iconColor,
              ),
            ),
          ),
        ),
        // Titre + durée centrés sous le médaillon
        Positioned(
          left: labelLeft,
          top: center.dy + nodeSize / 2 + 8,
          width: labelWidth,
          child: GestureDetector(
            onTap: handleTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isActive
                    ? tokens.brandSoft
                    : tokens.surface.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(
                  color: isActive
                      ? tokens.brand.withValues(alpha: 0.6)
                      : tokens.border,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    lesson.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: context.text.labelMedium?.copyWith(
                      fontSize: 12.5,
                      color: isLocked ? tokens.textMuted : tokens.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    isDone
                        ? 'Validée · ${lesson.estimatedMinutes} min'
                        : isActive
                            ? '${lesson.estimatedMinutes} min'
                            : 'Verrouillée · ${lesson.estimatedMinutes} min',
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
        ),
      ],
    );
  }
}

/// Trace une liaison courbe fluide et épurée entre chaque étape du parcours.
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

      final Color pathColor;
      if (currentDone && nextUnlocked) {
        pathColor = tokens.success.withValues(alpha: 0.75);
      } else if (nextUnlocked) {
        pathColor = tokens.brand.withValues(alpha: 0.80);
      } else {
        pathColor = tokens.border;
      }

      if (nextUnlocked) {
        canvas.drawPath(
          segmentPath,
          Paint()
            ..color = pathColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.5
            ..strokeCap = StrokeCap.round,
        );
      } else {
        // Pointillés nets pour les étapes verrouillées
        final dashPaint = Paint()
          ..color = pathColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round;

        for (final metric in segmentPath.computeMetrics()) {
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
  }

  @override
  bool shouldRepaint(covariant _RopePainter oldDelegate) =>
      oldDelegate.centers != centers ||
      oldDelegate.lessons != lessons ||
      oldDelegate.tokens != tokens;
}
