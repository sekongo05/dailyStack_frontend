import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';

class GuideScreen extends StatelessWidget {
  const GuideScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Comment ça marche')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.xl,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Votre routine quotidienne DailyStack',
                    style: context.text.headlineSmall,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Une leçon ciblée chaque jour pour progresser durablement en Java et Spring Boot, du Niveau 1 à 5.',
                    style: context.text.bodyMedium?.copyWith(
                      color: context.palette.textMuted,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const _GuideStepCard(
                    step: '01',
                    icon: LucideIcons.calendarCheck,
                    color: AppColors.brand,
                    title: 'Une leçon débloquée par jour à 00h00',
                    body:
                        'La leçon suivante s’ouvre uniquement si la précédente est validée et qu’un nouveau jour a commencé selon votre fuseau horaire (vérifié côté serveur).',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const _GuideStepCard(
                    step: '02',
                    icon: LucideIcons.badgeCheck,
                    color: AppColors.backend,
                    title: 'Quiz rigoureux : 70 % minimum',
                    body:
                        'Chaque leçon se conclut par un test de 7 questions. En dessous de 70 %, les tentatives sont illimitées après relecture obligatoire de la leçon.',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const _GuideStepCard(
                    step: '03',
                    icon: LucideIcons.award,
                    color: AppColors.brandBright,
                    title: 'Examens de chapitre, Badges & +50 Beans',
                    body:
                        'Validez l’examen final de chaque chapitre (≥ 70 %) pour débloquer le suivant, gagner un badge sur votre profil et +50 Beans. En cas d’échec, révisez les leçons ratées et repassez le lendemain.',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const _GuideStepCard(
                    step: '04',
                    icon: LucideIcons.flame,
                    color: AppColors.streak,
                    title: 'Flammes, Beans & Accès Spring Boot',
                    body:
                        'Validez avant 23h59 pour garder votre flamme (sinon elle s’éteint, mais votre record reste affiché). Vos Beans sont multipliés par ×1.5 dès 10 flammes et ×2.0 dès 30. Rappel intelligent à 10h00 (modifiable) + alerte à 20h00. Déjà fort en Java ? Passez le Test de placement Spring Boot (≥ 70 %).',
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PrimaryButton(
                    label: 'Compris, voir ma séance du jour',
                    icon: LucideIcons.arrowRight,
                    onPressed: () => context.go('/home'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GuideStepCard extends StatelessWidget {
  final String step;
  final IconData icon;
  final Color color;
  final String title;
  final String body;

  const _GuideStepCard({
    required this.step,
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });

  @override
  Widget build(BuildContext context) {
    return SurfaceCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconTile(icon: icon, color: color, size: 42),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      step,
                      style: AppTheme.monoStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs + 2),
                    Expanded(
                      child: Text(title, style: context.text.titleSmall),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  body,
                  style: context.text.bodyMedium?.copyWith(
                    color: context.palette.textMuted,
                    height: 1.5,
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
