import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../providers/app_providers.dart';
import '../theme/app_theme.dart';
import '../widgets/state_views.dart';
import '../widgets/ui.dart';
import '../../features/auth/screens/forgot_password_screen.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/auth/screens/profile_screen.dart';
import '../../features/auth/screens/register_screen.dart';
import '../../features/auth/screens/splash_screen.dart';
import '../../features/home/screens/guide_screen.dart';
import '../../features/home/screens/home_screen.dart';
import '../../features/learning/screens/chapter_exam_screen.dart';
import '../../features/learning/screens/lesson_detail_screen.dart';
import '../../features/learning/screens/spring_boot_placement_screen.dart';
import '../../features/learning/screens/tracks_screen.dart';
import '../../features/practice/screens/exercises_screen.dart';
import '../../features/practice/screens/leaderboard_screen.dart';
import '../../features/practice/screens/progress_screen.dart';
import '../../features/watch/screens/news_detail_screen.dart';
import '../../features/notifications/screens/notifications_screen.dart';

class AppRouter {
  AppRouter._();

  static final router = GoRouter(
    initialLocation: '/splash',
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/lessons/:id',
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '');
          if (id == null) {
            return _InvalidRouteScreen(onBack: () => context.go('/home'));
          }
          return LessonDetailScreen(lessonId: id);
        },
      ),
      GoRoute(
        path: '/lessons/:id/exercises',
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '');
          if (id == null) {
            return _InvalidRouteScreen(onBack: () => context.go('/home'));
          }
          return ExercisesScreen(lessonId: id);
        },
      ),
      GoRoute(
        path: '/exams/chapter/:level',
        builder: (context, state) {
          final level = int.tryParse(state.pathParameters['level'] ?? '');
          if (level == null || level < 1 || level > 5) {
            return _InvalidRouteScreen(onBack: () => context.go('/tracks'));
          }
          return ChapterExamScreen(chapterLevel: level);
        },
      ),
      GoRoute(
        path: '/exams/spring-boot-placement',
        builder: (context, state) => const SpringBootPlacementScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/leaderboard',
        builder: (context, state) => const LeaderboardScreen(),
      ),
      GoRoute(
        path: '/guide',
        builder: (context, state) => const GuideScreen(),
      ),
      GoRoute(
        path: '/watch/:id',
        builder: (context, state) {
          final id = int.tryParse(state.pathParameters['id'] ?? '');
          if (id == null) {
            return _InvalidRouteScreen(onBack: () => context.go('/watch'));
          }
          return NewsDetailScreen(newsId: id);
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _MainShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/learning',
                builder: (context, state) => const TracksScreen(),
              ),
            ],
          ),
          // V2 : Veille technologique masquée en V1 (Java & Spring Boot uniquement)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/progress',
                builder: (context, state) => const ProgressScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
}

class _MainShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const _MainShell({required this.navigationShell});

  static const _destinations = [
    (icon: LucideIcons.house, selectedIcon: LucideIcons.house, label: 'Accueil'),
    (icon: LucideIcons.bookOpen, selectedIcon: LucideIcons.bookOpen, label: 'Apprendre'),
    (icon: LucideIcons.trendingUp, selectedIcon: LucideIcons.trendingUp, label: 'Progrès'),
    (icon: LucideIcons.user, selectedIcon: LucideIcons.user, label: 'Profil'),
  ];

  void _onSelect(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncState = ref.watch(offlineSyncProvider);
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    final content = SafeArea(
      bottom: false,
      child: Column(
        children: [
          if (!syncState.isOnline || syncState.pendingCount > 0)
            OfflineBanner(
              pendingSync: syncState.pendingCount > 0,
              pendingCount: syncState.pendingCount,
              isOnline: syncState.isOnline,
              isSyncing: syncState.isSyncing,
              onSyncNow: () => ref.read(offlineSyncProvider.notifier).syncNow(),
            ),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: navigationShell,
              ),
            ),
          ),
        ],
      ),
    );

    if (isWide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: _onSelect,
              labelType: NavigationRailLabelType.all,
              backgroundColor: context.colors.surface,
              indicatorColor: AppColors.brand.withValues(alpha: 0.18),
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Column(
                  children: [
                    const AppLogo(size: 40),
                    const SizedBox(height: 6),
                    Text('DailyStack', style: context.text.labelSmall),
                  ],
                ),
              ),
              destinations: [
                for (final d in _destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon, color: AppColors.brandBright),
                    label: Text(d.label),
                  ),
              ],
            ),
            VerticalDivider(width: 1, thickness: 1, color: context.palette.border),
            Expanded(child: content),
          ],
        ),
      );
    }

    return Scaffold(
      extendBody: true,
      body: content,
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Container(
            height: 66,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: context.tokens.dockBackground,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: context.tokens.dockBorder,
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(
                    alpha: context.tokens.cardShadowAlpha.clamp(0.04, 0.14),
                  ),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                for (int i = 0; i < _destinations.length; i++)
                  Expanded(
                    child: _ObsidianDockItem(
                      icon: _destinations[i].icon,
                      label: _destinations[i].label,
                      selected: navigationShell.currentIndex == i,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _onSelect(i);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ObsidianDockItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ObsidianDockItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          decoration: BoxDecoration(
            color: selected
                ? tokens.brand.withValues(alpha: 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 21,
                color: selected ? tokens.brandBright : tokens.textMuted,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.text.labelSmall?.copyWith(
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? tokens.brandBright : tokens.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InvalidRouteScreen extends StatelessWidget {
  final VoidCallback onBack;
  const _InvalidRouteScreen({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Page introuvable')),
      body: AppEmptyView(
        title: 'Identifiant invalide',
        subtitle: 'La ressource demandée est introuvable.',
        icon: Icons.link_off_rounded,
        onAction: onBack,
        actionLabel: 'Retour',
      ),
    );
  }
}
