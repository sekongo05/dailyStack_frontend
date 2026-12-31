import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/network/api_response.dart';
import '../../../core/notifications/web_notification_helper.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/storage/local_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/domain_badge.dart';
import '../../../core/widgets/pwa_install_sheet.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui.dart';
import '../../learning/models/lesson_models.dart';
import '../../learning/services/lesson_service.dart';
import '../../notifications/screens/notifications_screen.dart';
import '../../notifications/widgets/notification_opt_in_card.dart';
import '../../practice/models/practice_models.dart';
import '../../watch/models/news_models.dart';

class HomeBootstrapState {
  final HomeBootstrap? bootstrap;
  final DailyLessonSummary? fallbackLesson;
  final bool isInitialLoading;
  final bool isRefreshing;
  final String? error;

  const HomeBootstrapState({
    this.bootstrap,
    this.fallbackLesson,
    this.isInitialLoading = true,
    this.isRefreshing = false,
    this.error,
  });

  DailyLessonSummary? get activeLesson =>
      bootstrap?.todayLesson ?? fallbackLesson;

  HomeBootstrapState copyWith({
    HomeBootstrap? bootstrap,
    DailyLessonSummary? fallbackLesson,
    bool? isInitialLoading,
    bool? isRefreshing,
    String? error,
    bool clearError = false,
  }) {
    return HomeBootstrapState(
      bootstrap: bootstrap ?? this.bootstrap,
      fallbackLesson: fallbackLesson ?? this.fallbackLesson,
      isInitialLoading: isInitialLoading ?? this.isInitialLoading,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class HomeBootstrapNotifier extends StateNotifier<HomeBootstrapState> {
  static const _bootstrapCacheKey = 'homeBootstrap_v1';
  static const _legacyTodayKey = 'todayLesson';
  static const _progressCacheKey = 'progressSummary_v1';

  final LessonService _lessonService;
  final LocalDatabase _localDb;

  HomeBootstrapNotifier({
    required this._lessonService,
    required this._localDb,
  }) : super(const HomeBootstrapState()) {
    _loadStaleWhileRevalidate();
  }

  Future<void> _loadStaleWhileRevalidate() async {
    try {
      final rawBootstrap = await _localDb.getMetadata(_bootstrapCacheKey);
      if (rawBootstrap != null && rawBootstrap.isNotEmpty) {
        final cachedBootstrap = HomeBootstrap.fromJson(
          jsonDecode(rawBootstrap) as Map<String, dynamic>,
        );
        if (mounted) {
          state = state.copyWith(
            bootstrap: cachedBootstrap,
            fallbackLesson: cachedBootstrap.todayLesson,
            isInitialLoading: false,
            isRefreshing: true,
            clearError: true,
          );
        }
      } else {
        final rawToday = await _localDb.getMetadata(_legacyTodayKey);
        if (rawToday != null && rawToday.isNotEmpty) {
          final cachedLesson = DailyLessonSummary.fromJson(
            jsonDecode(rawToday) as Map<String, dynamic>,
          );
          if (mounted) {
            state = state.copyWith(
              fallbackLesson: cachedLesson,
              isInitialLoading: false,
              isRefreshing: true,
              clearError: true,
            );
          }
        }
      }
    } catch (_) {
      // Cache absent ou obsolète : on poursuit sur le réseau.
    }

    await refresh();
  }

  Future<void> refresh() async {
    final hasCachedContent = state.activeLesson != null;
    if (mounted) {
      state = state.copyWith(
        isInitialLoading: !hasCachedContent,
        isRefreshing: hasCachedContent,
        clearError: true,
      );
    }

    try {
      final fresh = await _lessonService.getHomeBootstrap();
      await _persistBootstrap(fresh);
      if (!mounted) return;
      state = state.copyWith(
        bootstrap: fresh,
        fallbackLesson: fresh.todayLesson,
        isInitialLoading: false,
        isRefreshing: false,
        clearError: true,
      );
    } catch (_) {
      if (state.activeLesson != null) {
        if (mounted) {
          state = state.copyWith(
            isInitialLoading: false,
            isRefreshing: false,
          );
        }
        return;
      }

      // Repli vers l'endpoint unitaire si /home/bootstrap est momentanément indisponible.
      try {
        final today = await _lessonService.getTodayLesson();
        await _localDb.setMetadata(
          _legacyTodayKey,
          jsonEncode(today.toJson()),
        );
        if (!mounted) return;
        state = state.copyWith(
          fallbackLesson: today,
          isInitialLoading: false,
          isRefreshing: false,
          clearError: true,
        );
      } catch (fallbackErr) {
        if (!mounted) return;
        state = state.copyWith(
          isInitialLoading: false,
          isRefreshing: false,
          error: userFriendlyError(fallbackErr),
        );
      }
    }
  }

  Future<void> _persistBootstrap(HomeBootstrap bootstrap) async {
    try {
      await _localDb.setMetadata(
        _bootstrapCacheKey,
        jsonEncode(bootstrap.toJson()),
      );
      await _localDb.setMetadata(
        _legacyTodayKey,
        jsonEncode(bootstrap.todayLesson.toJson()),
      );
      if (bootstrap.progressSummary != null) {
        await _localDb.setMetadata(
          _progressCacheKey,
          jsonEncode(bootstrap.progressSummary!.toJson()),
        );
      }
      final lessonsToPrefetch = <LessonDetail>[
        if (bootstrap.todayLessonDetail != null) bootstrap.todayLessonDetail!,
        if (bootstrap.tomorrowLessonDetail != null)
          bootstrap.tomorrowLessonDetail!,
      ];
      if (lessonsToPrefetch.isNotEmpty) {
        await _localDb.cacheLessons(lessonsToPrefetch);
      }
      if (bootstrap.recentNews.isNotEmpty) {
        final existingNews = await _localDb.getCachedNews();
        if (existingNews.isEmpty) {
          await _localDb.cacheNews(bootstrap.recentNews);
        }
      }
    } catch (_) {}
  }
}

final homeBootstrapProvider =
    StateNotifierProvider<HomeBootstrapNotifier, HomeBootstrapState>(
  (ref) => HomeBootstrapNotifier(
    lessonService: ref.watch(lessonServiceProvider),
    localDb: ref.watch(localDatabaseProvider),
  ),
);

/// Conservé pour compatibilité avec les écrans invalidant `todayLessonProvider`.
final todayLessonProvider =
    FutureProvider.autoDispose<DailyLessonSummary>((ref) async {
  final state = ref.watch(homeBootstrapProvider);
  if (state.activeLesson != null) return state.activeLesson!;
  return ref.watch(lessonServiceProvider).getTodayLesson();
});

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refreshAll(WidgetRef ref) async {
    await ref.read(homeBootstrapProvider.notifier).refresh();
    ref.invalidate(notificationsListProvider);
    _syncWebPushTokenIfGranted(ref);
  }

  Future<void> _syncWebPushTokenIfGranted(WidgetRef ref) async {
    if (!isWebNotificationSupported || webNotificationPermission != 'granted') {
      return;
    }
    try {
      final token = await fetchWebFcmToken(promptIfNeeded: false);
      if (token != null) {
        await ref
            .read(notificationServiceProvider)
            .registerDeviceToken(token, platform: 'web');
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeState = ref.watch(homeBootstrapProvider);
    final lesson = homeState.activeLesson;

    if (homeState.isInitialLoading && lesson == null) {
      return const Scaffold(body: HomeSkeletonView());
    }

    if (lesson == null) {
      return Scaffold(
        body: AppErrorView(
          message: homeState.error ?? 'Impossible de charger votre accueil.',
          onRetry: () => _refreshAll(ref),
        ),
      );
    }

    final bootstrap = homeState.bootstrap;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => _refreshAll(ref),
        child: ListView(
          padding: const EdgeInsets.only(bottom: AppSpacing.xl),
          children: [
            _Greeting(
              bootstrap: bootstrap,
              isRefreshing: homeState.isRefreshing,
              onNotificationsTap: () async {
                await context.push('/notifications');
                await _refreshAll(ref);
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppSpacing.sm),
                  _TodayLessonHero(
                    lesson: lesson,
                    onOpen: () async {
                      await context.push('/lessons/${lesson.id}');
                      await _refreshAll(ref);
                    },
                    onOpenExercises: () async {
                      await context.push('/lessons/${lesson.id}/exercises');
                      await _refreshAll(ref);
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _LevelMissionBanner(summary: bootstrap?.progressSummary),
                  const SizedBox(height: AppSpacing.sm),
                  _HomeQuickActions(
                    onOpenLearning: () => context.go('/learning'),
                    onOpenPlacement: () =>
                        context.push('/exams/spring-boot-placement'),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const NotificationOptInCard(),
                  const PwaInstallBanner(),
                  const SizedBox(height: AppSpacing.lg),
                  // V2 : Veille technologique masquée en V1 Java & Spring Boot
                  if (const bool.fromEnvironment('ENABLE_TECH_WATCH', defaultValue: false))
                    _NewsPreview(news: bootstrap?.recentNews ?? const []),
                  const SizedBox(height: 92),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Greeting extends ConsumerWidget {
  final HomeBootstrap? bootstrap;
  final bool isRefreshing;
  final VoidCallback onNotificationsTap;

  const _Greeting({
    required this.bootstrap,
    required this.isRefreshing,
    required this.onNotificationsTap,
  });

  static const _days = [
    'lundi',
    'mardi',
    'mercredi',
    'jeudi',
    'vendredi',
    'samedi',
    'dimanche',
  ];
  static const _months = [
    'janvier',
    'février',
    'mars',
    'avril',
    'mai',
    'juin',
    'juillet',
    'août',
    'septembre',
    'octobre',
    'novembre',
    'décembre',
  ];

  String _todayLabel() {
    final now = DateTime.now();
    final day = _days[now.weekday - 1];
    return '${day[0].toUpperCase()}${day.substring(1)} ${now.day} ${_months[now.month - 1]}';
  }

  void _showBeansSheet(
    BuildContext context, {
    required int totalBeans,
    required double multiplier,
    required int streakDays,
  }) {
    showModalBottomSheet<void>(
      context: context,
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
                  const IconTile(
                    icon: Icons.coffee_rounded,
                    color: AppColors.brand,
                    size: 46,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$totalBeans Beans',
                          style: ctx.text.titleLarge,
                        ),
                        Text(
                          multiplier > 1.0
                              ? 'Multiplicateur actif : ×$multiplier ($streakDays j)'
                              : 'Multiplicateur actuel : ×1.0',
                          style: ctx.text.bodySmall?.copyWith(
                            color: AppColors.brand,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Validez vos quiz et examens de chapitre pour accumuler des Beans. '
                'Plus votre série de flammes est longue, plus vos gains sont multipliés :\n'
                '• 10 flammes d\'affilée : ×1.5 Beans\n'
                '• 30 flammes d\'affilée : ×2.0 Beans',
                style: ctx.text.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: 'Compris',
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showStreakStatusSheet(
    BuildContext context, {
    required int days,
    required int bestStreakDays,
    required StreakStatus status,
    required FlameTier flameTier,
  }) {
    final (icon, color, title, body) = switch (status) {
      StreakStatus.ACTIVE_TODAY => (
          Icons.local_fire_department_rounded,
          AppColors.streak,
          'Flamme allumée ($days j)',
          'Bravo ! Vous avez validé votre séance du jour avant 23h59 et entretenu votre flamme.',
        ),
      StreakStatus.PENDING_TODAY => (
          Icons.local_fire_department_outlined,
          AppColors.warning,
          'Flamme en attente ($days j)',
          'Terminez la leçon du jour et son test avant 23h59 pour allumer votre flamme !',
        ),
      StreakStatus.EXTINGUISHED => (
          Icons.local_fire_department_outlined,
          context.palette.textMuted,
          'Flamme éteinte',
          'Terminez la leçon du jour et son test avant 23h59 pour rallumer votre flamme à 1 !',
        ),
    };

    final tierName = flameTierLabel(flameTier);
    final nextGoal = switch (flameTier) {
      FlameTier.NONE => 'Prochain stade : Étincelle (1 jour)',
      FlameTier.SPARK => 'Prochain stade : Flamme Stable (7 jours)',
      FlameTier.STEADY => 'Prochain stade : Flamme de Forge (21 jours)',
      FlameTier.FORGE => 'Prochain stade : Flamme Maître (50 jours)',
      FlameTier.MASTER => 'Stade maximal atteint : Flamme Maître',
    };

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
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
                  IconTile(icon: icon, color: color, size: 46),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: ctx.text.titleLarge),
                        Text(
                          'Stade : $tierName · Record : $bestStreakDays j',
                          style: ctx.text.bodySmall?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Text(body, style: ctx.text.bodyMedium),
              const SizedBox(height: AppSpacing.sm + 4),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: ctx.tokens.surfaceAlt,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: ctx.tokens.border),
                ),
                child: Text(
                  nextGoal,
                  style: ctx.text.labelMedium?.copyWith(
                    color: ctx.tokens.textMuted,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: 'Compris',
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final unreadFromList = ref
        .watch(notificationsListProvider)
        .valueOrNull
        ?.where((n) => !n.read)
        .length;
    final unread = unreadFromList ?? bootstrap?.unreadNotificationsCount ?? 0;
    final streakDays =
        bootstrap?.progressSummary?.streakDays ?? user?.streakDays ?? 0;
    final streakStatus = bootstrap?.streakStatus ??
        bootstrap?.progressSummary?.streakStatus ??
        (streakDays > 0
            ? StreakStatus.ACTIVE_TODAY
            : StreakStatus.EXTINGUISHED);
    final flameTier = bootstrap?.flameTier ??
        bootstrap?.progressSummary?.flameTier ??
        user?.flameTier ??
        parseFlameTier(null, fallbackStreakDays: streakDays);
    final bestStreakDays = bootstrap?.bestStreakDays ??
        bootstrap?.progressSummary?.bestStreakDays ??
        user?.bestStreakDays ??
        streakDays;
    final totalBeans = bootstrap?.totalBeans ??
        bootstrap?.progressSummary?.totalBeans ??
        user?.totalBeans ??
        0;
    final beansMultiplier = bootstrap?.beansMultiplier ??
        bootstrap?.progressSummary?.beansMultiplier ??
        user?.beansMultiplier ??
        1.0;
    final name = user?.username;
    final initial = (name != null && name.isNotEmpty)
        ? name[0].toUpperCase()
        : 'D';
    final showAvatar = MediaQuery.sizeOf(context).width >= 360;
    final levelBadge = user != null
        ? 'Niveau ${user.currentLevel} · ${DailyLessonSummary.levelLabel(user.currentLevel)}'
        : null;

    final isCompactHeader = MediaQuery.sizeOf(context).width < 520;
    final streakChip = _StreakChip(
      days: streakDays,
      status: streakStatus,
      flameTier: flameTier,
      onTap: () => _showStreakStatusSheet(
        context,
        days: streakDays,
        bestStreakDays: bestStreakDays,
        status: streakStatus,
        flameTier: flameTier,
      ),
    );
    final beansChip = _BeansChip(
      totalBeans: totalBeans,
      multiplier: beansMultiplier,
      onTap: () => _showBeansSheet(
        context,
        totalBeans: totalBeans,
        multiplier: beansMultiplier,
        streakDays: streakDays,
      ),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm + 4,
        AppSpacing.xs,
        0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (showAvatar) ...[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.brand,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initial,
                    style: context.text.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm + 4),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          _todayLabel(),
                          style: context.text.bodySmall,
                        ),
                        if (isRefreshing) const _SyncingPill(),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      name != null ? 'Bonjour, $name' : 'Bonjour',
                      style: context.text.headlineMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (levelBadge != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        levelBadge,
                        style: context.text.labelSmall?.copyWith(
                          color: AppColors.brand,
                          fontWeight: FontWeight.w700,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              if (!isCompactHeader) ...[
                streakChip,
                const SizedBox(width: 6),
                beansChip,
              ],
              IconButton(
                tooltip: 'Comment ça marche',
                onPressed: () => context.push('/guide'),
                icon: const Icon(LucideIcons.circleHelp, size: 21),
              ),
              IconButton(
                tooltip: 'Notifications',
                onPressed: onNotificationsTap,
                icon: Badge(
                  isLabelVisible: unread > 0,
                  label: Text('$unread'),
                  child: const Icon(LucideIcons.bell, size: 22),
                ),
              ),
            ],
          ),
          if (isCompactHeader) ...[
            const SizedBox(height: AppSpacing.sm),
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  streakChip,
                  beansChip,
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SyncingPill extends StatelessWidget {
  const _SyncingPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.brand.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 10,
            height: 10,
            child: CircularProgressIndicator(
              strokeWidth: 1.8,
              color: AppColors.brand,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            'Synchronisation…',
            style: context.text.labelSmall?.copyWith(
              fontSize: 11,
              color: AppColors.brand,
            ),
          ),
        ],
      ),
    );
  }
}

class _StreakChip extends StatelessWidget {
  final int days;
  final StreakStatus status;
  final FlameTier flameTier;
  final VoidCallback onTap;

  const _StreakChip({
    required this.days,
    required this.status,
    required this.flameTier,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = switch (flameTier) {
      FlameTier.FORGE || FlameTier.MASTER => AppColors.brand,
      _ => AppColors.streak,
    };
    final (icon, color, bgAlpha, semantic) = switch (status) {
      StreakStatus.ACTIVE_TODAY => (
          Icons.local_fire_department_rounded,
          activeColor,
          0.14,
          'Flamme allumée : $days jours',
        ),
      StreakStatus.PENDING_TODAY => (
          Icons.local_fire_department_outlined,
          context.warningFg,
          0.12,
          'Flamme en attente : $days jours',
        ),
      StreakStatus.EXTINGUISHED => (
          Icons.local_fire_department_outlined,
          context.palette.textMuted,
          0.10,
          'Flamme éteinte : 0 jour',
        ),
    };

    return Semantics(
      button: true,
      label: semantic,
      child: Material(
        color: color.withValues(alpha: bgAlpha),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 4),
                Text(
                  '$days',
                  style: context.text.labelLarge?.copyWith(color: color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BeansChip extends StatelessWidget {
  final int totalBeans;
  final double multiplier;
  final VoidCallback onTap;

  const _BeansChip({
    required this.totalBeans,
    required this.multiplier,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = multiplier > 1.0
        ? '$totalBeans · ×$multiplier'
        : '$totalBeans';
    return Semantics(
      button: true,
      label: '$totalBeans Beans',
      child: Material(
        color: AppColors.brand.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.coffee_rounded,
                  color: AppColors.brand,
                  size: 17,
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  style:
                      context.text.labelLarge?.copyWith(color: AppColors.brand),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TodayLessonHero extends StatelessWidget {
  final DailyLessonSummary lesson;
  final VoidCallback onOpen;
  final VoidCallback onOpenExercises;

  const _TodayLessonHero({
    required this.lesson,
    required this.onOpen,
    required this.onOpenExercises,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final isInProgress = lesson.status == LessonProgressStatus.IN_PROGRESS;
    final isCompleted = lesson.status == LessonProgressStatus.COMPLETED;
    final progressPercent =
        (lesson.scrollOffsetRatio.clamp(0.0, 1.0) * 100).round();

    final (ctaLabel, ctaIcon) = isInProgress
        ? ('Continuer ($progressPercent%)', LucideIcons.play)
        : ('Commencer', LucideIcons.arrowRight);
    final statusLabel = isCompleted
        ? 'Terminée aujourd\'hui'
        : isInProgress
            ? 'En cours'
            : lesson.revisionDay
                ? 'Révision du jour'
                : 'Leçon du jour';
    final subtitleMeta =
        '${DailyLessonSummary.levelLabel(lesson.level)} · Quiz ≥ 70 % pour valider';
    final isCompact = MediaQuery.sizeOf(context).width < 400;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        color: tokens.brand,
        border: Border.all(
          color: tokens.brandDark.withValues(alpha: 0.25),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.all(
          isCompact ? AppSpacing.md : AppSpacing.lg - 4,
        ),
        child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _HeroPill(
                            icon: isCompleted
                                ? Icons.check_circle_rounded
                                : DomainBadge.iconFor(lesson.domainCode),
                            label: statusLabel,
                          ),
                          _HeroPill(
                            icon: Icons.schedule_rounded,
                            label: '${lesson.estimatedMinutes} min',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      subtitleMeta,
                      style: context.text.labelMedium?.copyWith(
                        color: tokens.onBrand.withValues(alpha: 0.85),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      lesson.title,
                      style: context.text.headlineSmall?.copyWith(
                        color: tokens.onBrand,
                      ),
                    ),
                    if (isCompleted) ...[
                      const SizedBox(height: AppSpacing.sm + 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.onBrand.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.schedule_rounded,
                              size: 15,
                              color: tokens.onBrand,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Prochaine leçon débloquée demain à 00h00',
                                style: context.text.labelSmall?.copyWith(
                                  color: tokens.onBrand,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (isInProgress) ...[
                      const SizedBox(height: AppSpacing.md),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: LinearProgressIndicator(
                          value: lesson.scrollOffsetRatio.clamp(0.0, 1.0),
                          minHeight: 6,
                          color: tokens.onBrand,
                          backgroundColor:
                              tokens.onBrand.withValues(alpha: 0.25),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                if (isCompleted)
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: tokens.onBrand,
                            foregroundColor: tokens.brand,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                            ),
                          ),
                          onPressed: onOpenExercises,
                          icon: const Icon(Icons.quiz_rounded, size: 18),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Défis QCM', maxLines: 1),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        flex: 2,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: tokens.onBrand,
                            side: BorderSide(
                              color: tokens.onBrand.withValues(alpha: 0.45),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                            ),
                          ),
                          onPressed: onOpen,
                          icon: const Icon(Icons.replay_rounded, size: 18),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Relire', maxLines: 1),
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: tokens.onBrand,
                        foregroundColor: tokens.brand,
                        elevation: 0,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      onPressed: onOpen,
                      icon: Icon(ctaIcon, size: 18),
                      label: Text(ctaLabel),
                    ),
                  ),
              ],
            ),
          ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  final IconData icon;
  final String label;
  const _HeroPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: context.text.labelSmall?.copyWith(color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _LevelMissionBanner extends StatelessWidget {
  final ProgressSummary? summary;
  const _LevelMissionBanner({required this.summary});

  @override
  Widget build(BuildContext context) {
    if (summary == null) return const SizedBox.shrink();

    final percent = summary!.backendCompletionPercent.clamp(0.0, 100.0);
    final completed = summary!.totalLessonsCompleted;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs),
      child: SurfaceCard(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 4,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  LucideIcons.layers,
                  size: 15,
                  color: AppColors.brandBright,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Parcours Java & Spring Boot · $completed leçon${completed > 1 ? 's' : ''} terminée${completed > 1 ? 's' : ''}',
                    style: context.text.labelSmall?.copyWith(
                      color: context.colors.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${percent.round()}%',
                  style: AppTheme.monoStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.brandBright,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ProgressBar(
              value: percent / 100,
              color: AppColors.brand,
              height: 6,
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeQuickActions extends StatelessWidget {
  final VoidCallback onOpenLearning;
  final VoidCallback onOpenPlacement;

  const _HomeQuickActions({
    required this.onOpenLearning,
    required this.onOpenPlacement,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Row(
      children: [
        Expanded(
          child: SurfaceCard(
            onTap: onOpenLearning,
            padding: const EdgeInsets.all(AppSpacing.sm + 4),
            child: Row(
              children: [
                IconTile(
                  icon: LucideIcons.bookOpen,
                  color: tokens.brand,
                  size: 36,
                ),
                const SizedBox(width: AppSpacing.sm + 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Parcours',
                        style: context.text.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Chapitres & examens',
                        style: context.text.bodySmall?.copyWith(fontSize: 11.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: SurfaceCard(
            onTap: onOpenPlacement,
            padding: const EdgeInsets.all(AppSpacing.sm + 4),
            child: Row(
              children: [
                IconTile(
                  icon: LucideIcons.rocket,
                  color: AppColors.backend,
                  size: 36,
                ),
                const SizedBox(width: AppSpacing.sm + 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Spring Boot',
                        style: context.text.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Test de placement',
                        style: context.text.bodySmall?.copyWith(fontSize: 11.5),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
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

class _NewsPreview extends StatelessWidget {
  final List<TechNewsSummary> news;
  const _NewsPreview({required this.news});

  @override
  Widget build(BuildContext context) {
    if (news.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'À la une en tech',
          actionLabel: 'Tout voir',
          onAction: () => context.go('/watch'),
        ),
        SurfaceCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < news.length; i++) ...[
                if (i > 0)
                  const Divider(
                    indent: AppSpacing.md,
                    endIndent: AppSpacing.md,
                  ),
                _NewsRow(item: news[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _NewsRow extends StatelessWidget {
  final TechNewsSummary item;
  const _NewsRow({required this.item});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => context.push('/watch/${item.id}'),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpacing.xs + 2,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TagPill(
                        label: item.targetTechnology.toUpperCase(),
                        color: AppColors.brand,
                      ),
                      if (item.relatedCurriculumCode != null &&
                          item.relatedCurriculumCode!.isNotEmpty)
                        TagPill(
                          label: 'Cours ${item.relatedCurriculumCode}',
                          color: AppColors.backend,
                          icon: Icons.school_rounded,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.title,
                    style: context.text.titleSmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(
              Icons.chevron_right_rounded,
              color: context.palette.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
