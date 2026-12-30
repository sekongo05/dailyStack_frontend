import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/api_response.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/domain_badge.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/ui.dart';
import '../models/practice_models.dart';
import '../widgets/mastery_badge.dart';

class ReviewsScreen extends ConsumerStatefulWidget {
  const ReviewsScreen({super.key});

  @override
  ConsumerState<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends ConsumerState<ReviewsScreen> {
  late Future<List<ConceptMasterySummary>> _reviewsFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _reviewsFuture = ref.read(practiceServiceProvider).getDueReviews();
  }

  void _refresh() => setState(_load);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notions à réviser')),
      body: FutureBuilder<List<ConceptMasterySummary>>(
        future: _reviewsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const ListSkeletonView();
          }
          if (snapshot.hasError) {
            return AppErrorView(
              message: userFriendlyError(snapshot.error),
              onRetry: _refresh,
            );
          }

          final reviews = snapshot.data ?? [];
          if (reviews.isEmpty) {
            return AppEmptyView(
              title: 'Aucune révision prévue aujourd\'hui',
              subtitle:
                  'Vos notions sont à jour. Continuez votre parcours d\'apprentissage !',
              icon: Icons.verified_outlined,
              onAction: () => context.go('/learning'),
              actionLabel: 'Voir les parcours',
            );
          }

          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount: reviews.length,
              separatorBuilder: (_, _) =>
                  const SizedBox(height: AppSpacing.sm + 2),
              itemBuilder: (context, index) {
                final notion = reviews[index];
                final percent = (notion.scoreRatio * 100).round();
                final (_, color, _) = MasteryBadge.styleFor(notion.masteryLevel);
                final lessonId = notion.lessonId;

                return SurfaceCard(
                  onTap: lessonId != null
                      ? () async {
                          await context.push(
                            '/lessons/$lessonId/exercises?recovery=true',
                          );
                          _refresh();
                        }
                      : null,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          ProgressRing(
                            value: notion.scoreRatio,
                            size: 52,
                            color: color,
                            stroke: 5,
                            center: Text(
                              '$percent%',
                              style: context.text.labelSmall
                                  ?.copyWith(color: color),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: AppSpacing.xs + 2,
                                  runSpacing: AppSpacing.xs,
                                  children: [
                                    DomainBadge(domainCode: notion.domainCode),
                                    MasteryBadge(level: notion.masteryLevel),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.sm),
                                Text(
                                  notion.conceptName,
                                  style: context.text.titleMedium,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${notion.evaluationsCount} évaluation(s)'
                                  '${notion.nextReviewDate != null ? ' · Échéance ${notion.nextReviewDate}' : ''}',
                                  style: context.text.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (lessonId != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.tonalIcon(
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.sm,
                                  ),
                                ),
                                onPressed: () async {
                                  await context
                                      .push('/lessons/$lessonId/exercises');
                                  _refresh();
                                },
                                icon: const Icon(Icons.quiz_rounded, size: 18),
                                label: const FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('Lancer le QCM', maxLines: 1),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                ),
                              ),
                              onPressed: () async {
                                await context.push('/lessons/$lessonId');
                                _refresh();
                              },
                              icon: const Icon(
                                Icons.menu_book_outlined,
                                size: 18,
                              ),
                              label: const Text('Cours'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
