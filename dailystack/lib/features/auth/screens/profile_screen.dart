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
  String _reminderTime = '06:00:00';
  bool _notifyDailyLesson = true;
  bool _notifyReviews = true;
  bool _notifyImportantNews = true;
  String? _restDayOfWeek;
  String? _initialRestDayOfWeek;
  String? _restDayChangeAvailableOn;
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
        _notifyReviews = prefs.notifyReviews;
        _notifyImportantNews = prefs.notifyImportantNews;
        _restDayOfWeek = prefs.restDayOfWeek;
        _initialRestDayOfWeek = prefs.restDayOfWeek;
        _restDayChangeAvailableOn = prefs.restDayChangeAvailableOn;
        _hasUnsavedChanges = false;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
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
        'notifyReviews': _notifyReviews,
        'notifyImportantNews': _notifyImportantNews,
      };
      if (_restDayOfWeek != _initialRestDayOfWeek) {
        if (_restDayOfWeek == null) {
          payload['clearRestDay'] = true;
        } else {
          payload['restDayOfWeek'] = _restDayOfWeek;
        }
      }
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
        _restDayOfWeek = updated.restDayOfWeek;
        _initialRestDayOfWeek = updated.restDayOfWeek;
        _restDayChangeAvailableOn = updated.restDayChangeAvailableOn;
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
      hour: int.tryParse(parts[0]) ?? 6,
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
                ? const AppLoadingView(message: 'Chargement du profil...')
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
                                          'Leçons, quiz, série et boucliers expliqués',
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
                                  ListTile(
                                    leading: IconTile(
                                      icon: Icons.weekend_rounded,
                                      color: tokens.brandBright,
                                      size: 38,
                                    ),
                                    title: const Text('Jour de repos hebdo'),
                                    subtitle: Text(
                                      _restDayChangeAvailableOn != null
                                          ? 'Prochain changement possible le $_restDayChangeAvailableOn'
                                          : 'Préserve votre série 1 jour/semaine sans bouclier',
                                    ),
                                    trailing: DropdownButton<String?>(
                                      value: _restDayOfWeek,
                                      underline: const SizedBox.shrink(),
                                      items: const [
                                        DropdownMenuItem<String?>(
                                          value: null,
                                          child: Text('Aucun'),
                                        ),
                                        DropdownMenuItem<String?>(
                                          value: 'MONDAY',
                                          child: Text('Lundi'),
                                        ),
                                        DropdownMenuItem<String?>(
                                          value: 'TUESDAY',
                                          child: Text('Mardi'),
                                        ),
                                        DropdownMenuItem<String?>(
                                          value: 'WEDNESDAY',
                                          child: Text('Mercredi'),
                                        ),
                                        DropdownMenuItem<String?>(
                                          value: 'THURSDAY',
                                          child: Text('Jeudi'),
                                        ),
                                        DropdownMenuItem<String?>(
                                          value: 'FRIDAY',
                                          child: Text('Vendredi'),
                                        ),
                                        DropdownMenuItem<String?>(
                                          value: 'SATURDAY',
                                          child: Text('Samedi'),
                                        ),
                                        DropdownMenuItem<String?>(
                                          value: 'SUNDAY',
                                          child: Text('Dimanche'),
                                        ),
                                      ],
                                      onChanged: _restDayChangeAvailableOn != null
                                          ? null
                                          : (val) => setState(() {
                                                _restDayOfWeek = val;
                                                _hasUnsavedChanges = true;
                                              }),
                                    ),
                                  ),
                                  const Divider(
                                    indent: AppSpacing.md,
                                    endIndent: AppSpacing.md,
                                  ),
                                  SwitchListTile(
                                    title: const Text('Leçon du jour'),
                                    subtitle: const Text(
                                      'Notification quotidienne',
                                    ),
                                    value: _notifyDailyLesson,
                                    onChanged: (v) => setState(() {
                                      _notifyDailyLesson = v;
                                      _hasUnsavedChanges = true;
                                    }),
                                  ),
                                  const Divider(
                                    indent: AppSpacing.md,
                                    endIndent: AppSpacing.md,
                                  ),
                                  SwitchListTile(
                                    title: const Text('Révisions'),
                                    subtitle: const Text(
                                      'Rappel des notions à consolider',
                                    ),
                                    value: _notifyReviews,
                                    onChanged: (v) => setState(() {
                                      _notifyReviews = v;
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
                    icon: Icons.shield_rounded,
                    iconColor: tokens.brandBright,
                    value: '${profile.streakShields}',
                    label: 'Boucliers',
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
