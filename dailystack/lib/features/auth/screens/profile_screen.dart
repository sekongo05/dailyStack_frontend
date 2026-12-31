import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/api_response.dart';
import '../../../core/notifications/web_notification_helper.dart';
import '../../../core/notifications/push_notification_manager.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/pwa_install_sheet.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui.dart';
import '../../home/screens/home_screen.dart';
import '../../learning/models/lesson_models.dart';
import '../../learning/screens/tracks_screen.dart';
import '../../practice/screens/progress_screen.dart';
import '../models/auth_models.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  UserProfile? _profile;
  ThemePreference _theme = ThemePreference.SYSTEM;
  TextSizePreference _textSize = TextSizePreference.MEDIUM;
  LearningFocus _preferredFocus = LearningFocus.ALL;
  String _reminderTime = '10:00:00';
  bool _notifyDailyLesson = true;
  bool _notifyImportantNews = true;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _hasUnsavedChanges = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final authService = ref.read(authServiceProvider);
      final profile = await authService.getMe();
      final prefs = await authService.getPreferences();
      if (!mounted) return;
      ref.read(currentUserProvider.notifier).state = profile;
      setState(() {
        _profile = profile;
        _theme = prefs.theme;
        _textSize = prefs.textSize;
        _preferredFocus = prefs.preferredFocus;
        _reminderTime = prefs.dailyReminderTime;
        _notifyDailyLesson = prefs.notifyDailyLesson;
        _notifyImportantNews = prefs.notifyImportantNews;
        _hasUnsavedChanges = false;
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

  Future<void> _savePreferences() async {
    setState(() => _isSaving = true);
    try {
      final payload = <String, dynamic>{
        'theme': _theme.name,
        'textSize': _textSize.name,
        'preferredFocus': _preferredFocus.name,
        'dailyReminderTime': _reminderTime,
        'timezone': PushNotificationManager.instance.localTimezone,
        'notifyDailyLesson': _notifyDailyLesson,
        'notifyImportantNews': _notifyImportantNews,
      };
      final updated = await ref.read(authServiceProvider).updatePreferences(payload);
      final refreshedProfile = await ref.read(authServiceProvider).getMe();
      if (!mounted) return;
      ref.read(currentUserProvider.notifier).state = refreshedProfile;
      ref.invalidate(todayLessonProvider);
      ref.read(homeBootstrapProvider.notifier).refresh();
      ref.read(tracksNotifierProvider.notifier).loadTracks();
      ref.read(progressSummaryProvider.notifier).refresh();
      setState(() {
        _profile = refreshedProfile;
        _hasUnsavedChanges = false;
      });
      applyUserPreferences(ref, updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Préférences enregistrées.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(userFriendlyError(e))),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _pickReminderTime() async {
    final parts = _reminderTime.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 10,
      minute: parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked != null) {
      final h = picked.hour.toString().padLeft(2, '0');
      final m = picked.minute.toString().padLeft(2, '0');
      setState(() {
        _reminderTime = '$h:$m:00';
        _hasUnsavedChanges = true;
      });
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        content: const Text(
          'Vos leçons et votre série restent enregistrées sur votre compte.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: context.tokens.error),
            child: const Text('Déconnexion'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref.read(authServiceProvider).logout();
    ref.read(currentUserProvider.notifier).state = null;
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;

    return Scaffold(
      body: Column(
        children: [
          const ScreenHeader(
            title: 'Profil',
            subtitle: 'Progression, préférences et rappels',
          ),
          Expanded(
            child: _isLoading
                ? const ListSkeletonView()
                : _error != null || _profile == null
                    ? AppErrorView(
                        message: _error ?? 'Profil indisponible.',
                        onRetry: _loadProfile,
                      )
                    : RefreshIndicator(
                        onRefresh: _loadProfile,
                        child: ListView(
                          padding: EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.sm,
                            AppSpacing.md,
                            _hasUnsavedChanges ? 164 : 108,
                          ),
                          children: [
                            _UserHeaderCard(profile: _profile!),
                            if (_profile!.badges.isNotEmpty) ...[
                              const SizedBox(height: AppSpacing.lg),
                              SectionHeader(
                                title: 'Badges & Certifications',
                                actionLabel:
                                    '${_profile!.badges.where((b) => b.unlocked).length}/${_profile!.badges.length}',
                              ),
                              _BadgesGrid(badges: _profile!.badges),
                            ],
                            const SizedBox(height: AppSpacing.lg),
                            const SectionHeader(title: 'Apprentissage'),
                            SurfaceCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Domaine prioritaire',
                                    style: context.text.titleSmall,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Oriente vos leçons et exercices quotidiens.',
                                    style: context.text.bodySmall,
                                  ),
                                  const SizedBox(height: AppSpacing.sm + 4),
                                  SizedBox(
                                    width: double.infinity,
                                    child: SegmentedButton<LearningFocus>(
                                      showSelectedIcon: false,
                                      segments: const [
                                        ButtonSegment(
                                          value: LearningFocus.JAVA,
                                          label: Text('Java'),
                                        ),
                                        ButtonSegment(
                                          value: LearningFocus.SPRING_BOOT,
                                          label: Text('Spring Boot'),
                                        ),
                                        ButtonSegment(
                                          value: LearningFocus.ALL,
                                          label: Text('Les deux'),
                                        ),
                                      ],
                                      selected: {_preferredFocus},
                                      onSelectionChanged: (s) => setState(() {
                                        _preferredFocus = s.first;
                                        _hasUnsavedChanges = true;
                                      }),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm + 2),
                            SurfaceCard(
                              onTap: () =>
                                  context.push('/exams/spring-boot-placement'),
                              child: Row(
                                children: [
                                  const IconTile(
                                    icon: Icons.rocket_launch_rounded,
                                    color: AppColors.backend,
                                    size: 38,
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Test de placement Spring Boot',
                                          style: context.text.titleSmall,
                                        ),
                                        Text(
                                          'Vous maîtrisez déjà Java ? Débloquez Spring Boot (≥ 70 %)',
                                          style: context.text.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: tokens.textMuted,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm + 2),
                            SurfaceCard(
                              onTap: () => context.push('/guide'),
                              child: Row(
                                children: [
                                  IconTile(
                                    icon: Icons.menu_book_rounded,
                                    color: tokens.brandBright,
                                    size: 38,
                                  ),
                                  const SizedBox(width: AppSpacing.md),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Guide d’utilisation',
                                          style: context.text.titleSmall,
                                        ),
                                        Text(
                                          '1 leçon/jour, quiz 70 %, flammes, Beans et examens',
                                          style: context.text.bodySmall,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: tokens.textMuted,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            const SectionHeader(
                              title: 'Rappels & notifications',
                            ),
                            SurfaceCard(
                              padding: EdgeInsets.zero,
                              child: Column(
                                children: [
                                  ListTile(
                                    leading: IconTile(
                                      icon: Icons.alarm_rounded,
                                      color: tokens.brandBright,
                                      size: 38,
                                    ),
                                    title: const Text('Heure du rappel'),
                                    subtitle: const Text(
                                      'Rappel quotidien de votre séance',
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        TagPill(
                                          label: _reminderTime.length >= 5
                                              ? _reminderTime.substring(0, 5)
                                              : _reminderTime,
                                          color: tokens.brandBright,
                                        ),
                                        const SizedBox(width: 4),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          color: tokens.textMuted,
                                        ),
                                      ],
                                    ),
                                    onTap: _pickReminderTime,
                                  ),
                                  const Divider(
                                    indent: AppSpacing.md,
                                    endIndent: AppSpacing.md,
                                  ),
                                  SwitchListTile(
                                    title: const Text('Leçon du jour'),
                                    subtitle: const Text(
                                      'Aucun rappel si déjà validée · Alerte 20h00 si flamme en danger',
                                    ),
                                    value: _notifyDailyLesson,
                                    onChanged: (v) => setState(() {
                                      _notifyDailyLesson = v;
                                      _hasUnsavedChanges = true;
                                    }),
                                  ),
                                  if (isWebNotificationSupported) ...[
                                    const Divider(
                                      indent: AppSpacing.md,
                                      endIndent: AppSpacing.md,
                                    ),
                                    ListTile(
                                      leading: IconTile(
                                        icon: Icons.notifications_active_outlined,
                                        color: tokens.brandBright,
                                        size: 38,
                                      ),
                                      title: const Text(
                                        'Notifications sur cet appareil',
                                      ),
                                      subtitle: Text(
                                        webNotificationPermission == 'granted'
                                            ? 'Autorisées sur cet appareil'
                                            : webNotificationPermission == 'denied'
                                                ? 'Bloquées dans les réglages du navigateur'
                                                : 'Appuyez pour autoriser les rappels',
                                      ),
                                      trailing: Icon(
                                        webNotificationPermission == 'granted'
                                            ? Icons.check_circle_rounded
                                            : Icons.chevron_right_rounded,
                                        color: webNotificationPermission == 'granted'
                                            ? tokens.success
                                            : tokens.textMuted,
                                      ),
                                      onTap: () async {
                                        final messenger =
                                            ScaffoldMessenger.of(context);
                                        final notifService = ref.read(
                                          notificationServiceProvider,
                                        );
                                        final status =
                                            await requestWebNotificationPermission();
                                        var registered = false;
                                        if (status == 'granted') {
                                          final token = await fetchWebFcmToken(
                                            promptIfNeeded: false,
                                          );
                                          if (token != null) {
                                            try {
                                              await notifService
                                                  .registerDeviceToken(
                                                token,
                                                platform: 'web',
                                              );
                                              registered = true;
                                            } catch (_) {}
                                          }
                                        }
                                        if (!mounted) return;
                                        setState(() {});
                                        final feedback = registered
                                            ? 'Notifications activées sur cet appareil !'
                                            : status == 'granted'
                                                ? 'Notifications activées !'
                                                : status == 'denied'
                                                    ? 'Notifications bloquées dans les réglages de votre navigateur.'
                                                    : 'Autorisation des notifications en attente.';
                                        messenger.showSnackBar(
                                          SnackBar(content: Text(feedback)),
                                        );
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            const SectionHeader(title: 'Affichage & application'),
                            SurfaceCard(
                              padding: EdgeInsets.zero,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.all(AppSpacing.md),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text(
                                          'Taille du texte',
                                          style: context.text.titleSmall,
                                        ),
                                        const SizedBox(height: AppSpacing.sm),
                                        SegmentedButton<TextSizePreference>(
                                          showSelectedIcon: false,
                                          segments: const [
                                            ButtonSegment(
                                              value: TextSizePreference.SMALL,
                                              label: Text('Petit'),
                                            ),
                                            ButtonSegment(
                                              value: TextSizePreference.MEDIUM,
                                              label: Text('Moyen'),
                                            ),
                                            ButtonSegment(
                                              value: TextSizePreference.LARGE,
                                              label: Text('Grand'),
                                            ),
                                          ],
                                          selected: {_textSize},
                                          onSelectionChanged: (s) {
                                            final nextSize = s.first;
                                            ref
                                                .read(
                                                  textScaleFactorProvider
                                                      .notifier,
                                                )
                                                .state = switch (nextSize) {
                                              TextSizePreference.SMALL => 0.9,
                                              TextSizePreference.MEDIUM => 1.0,
                                              TextSizePreference.LARGE => 1.15,
                                            };
                                            setState(() {
                                              _textSize = nextSize;
                                              _hasUnsavedChanges = true;
                                            });
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Divider(
                                    indent: AppSpacing.md,
                                    endIndent: AppSpacing.md,
                                  ),
                                  ListTile(
                                    leading: IconTile(
                                      icon: Icons.install_mobile_rounded,
                                      color: tokens.brandBright,
                                      size: 38,
                                    ),
                                    title: const Text(
                                      'Installer sur l’écran d’accueil',
                                    ),
                                    subtitle: const Text(
                                      'Plein écran & accès hors-ligne (iOS / Android)',
                                    ),
                                    trailing: Icon(
                                      Icons.chevron_right_rounded,
                                      color: tokens.textMuted,
                                    ),
                                    onTap: () =>
                                        showPwaInstallGuideSheet(context),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: tokens.error,
                                side: BorderSide(
                                  color: tokens.error.withValues(alpha: 0.35),
                                ),
                              ),
                              onPressed: _logout,
                              icon: const Icon(Icons.logout_rounded),
                              label: const Text('Se déconnecter'),
                            ),
                          ],
                        ),
                      ),
          ),
          if (_hasUnsavedChanges && !_isLoading && _profile != null)
            SafeArea(
              top: false,
              child: Container(
                margin: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  88,
                ),
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: tokens.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  border: Border.all(color: tokens.border),
                ),
                child: PrimaryButton(
                  label: 'Enregistrer les modifications',
                  icon: Icons.check_rounded,
                  isLoading: _isSaving,
                  onPressed: _savePreferences,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BadgesGrid extends StatelessWidget {
  final List<UserBadge> badges;

  const _BadgesGrid({required this.badges});

  IconData _iconFor(String key) {
    return switch (key) {
      'foundation' => Icons.foundation_rounded,
      'collections' => Icons.layers_rounded,
      'spring' => Icons.hub_rounded,
      'concurrency' => Icons.bolt_rounded,
      'jvm' => Icons.memory_rounded,
      'rocket' => Icons.rocket_launch_rounded,
      _ => Icons.military_tech_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossCount = constraints.maxWidth >= 520 ? 3 : 2;
        const spacing = AppSpacing.sm;
        final cardWidth =
            (constraints.maxWidth - spacing * (crossCount - 1)) / crossCount;

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: badges.map((badge) {
            final unlocked = badge.unlocked;
            final accent = unlocked ? tokens.brandBright : tokens.textMuted;
            String? dateLabel;
            if (unlocked && badge.awardedAt != null && badge.awardedAt!.length >= 10) {
              dateLabel = badge.awardedAt!.substring(0, 10);
            }
            return SizedBox(
              width: cardWidth,
              child: SurfaceCard(
                borderColor: unlocked ? tokens.brand : tokens.border,
                color: unlocked ? null : tokens.surfaceElevated,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconTile(
                          icon: unlocked ? _iconFor(badge.iconKey) : Icons.lock_outline_rounded,
                          color: accent,
                          size: 36,
                        ),
                        const Spacer(),
                        if (unlocked)
                          Icon(
                            Icons.verified_rounded,
                            size: 18,
                            color: tokens.brand,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      badge.title,
                      style: context.text.titleSmall?.copyWith(
                        color: unlocked ? tokens.textPrimary : tokens.textMuted,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dateLabel != null ? 'Obtenu le $dateLabel' : badge.subtitle,
                      style: context.text.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

class _UserHeaderCard extends StatelessWidget {
  final UserProfile profile;
  const _UserHeaderCard({required this.profile});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final initial = profile.username.isNotEmpty
        ? profile.username[0].toUpperCase()
        : 'U';
    final levelTitle = DailyLessonSummary.levelLabel(profile.currentLevel);

    return SurfaceCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: tokens.brandSoft,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(
                      color: tokens.brand.withValues(alpha: 0.45),
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initial,
                    style: context.text.headlineSmall?.copyWith(
                      color: tokens.brandBright,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.username,
                        style: context.text.titleLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        profile.email,
                        style: context.text.bodySmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                TagPill(
                  label: levelTitle,
                  color: tokens.brandBright,
                ),
              ],
            ),
          ),
          Divider(height: 1, color: tokens.border),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm + 4,
            ),
            child: Row(
              children: [
                Expanded(
                  child: _ProfileStatCell(
                    icon: Icons.workspace_premium_rounded,
                    iconColor: tokens.brandBright,
                    value: 'Niv. ${profile.currentLevel}',
                    label: 'Palier',
                  ),
                ),
                Container(width: 1, height: 28, color: tokens.border),
                Expanded(
                  child: _ProfileStatCell(
                    icon: Icons.local_fire_department_rounded,
                    iconColor: tokens.streak,
                    value: '${profile.streakDays} j',
                    label: 'Record ${profile.bestStreakDays} j',
                  ),
                ),
                Container(width: 1, height: 28, color: tokens.border),
                Expanded(
                  child: _ProfileStatCell(
                    icon: Icons.coffee_rounded,
                    iconColor: tokens.brandBright,
                    value: '${profile.totalBeans}',
                    label: profile.beansMultiplier > 1.0
                        ? 'Beans (×${profile.beansMultiplier})'
                        : 'Beans',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileStatCell extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  const _ProfileStatCell({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: iconColor),
            const SizedBox(width: 4),
            Text(
              value,
              style: context.text.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: context.text.labelSmall?.copyWith(
            color: context.tokens.textMuted,
          ),
        ),
      ],
    );
  }
}
