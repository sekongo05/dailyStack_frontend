import 'package:dailystack/features/practice/models/practice_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Streak & FlameTier models', () {
    test('parseStreakStatus handles EMBER and REST_DAY', () {
      expect(parseStreakStatus('EMBER'), StreakStatus.EMBER);
      expect(parseStreakStatus('REST_DAY'), StreakStatus.REST_DAY);
      expect(parseStreakStatus('FROZEN'), StreakStatus.FROZEN);
      expect(
        parseStreakStatus(null, fallbackStreakDays: 4),
        StreakStatus.ACTIVE_TODAY,
      );
      expect(parseStreakStatus(null), StreakStatus.EXTINGUISHED);
    });

    test('parseFlameTier maps thresholds and labels cleanly', () {
      expect(parseFlameTier('FORGE'), FlameTier.FORGE);
      expect(parseFlameTier(null, fallbackStreakDays: 0), FlameTier.NONE);
      expect(parseFlameTier(null, fallbackStreakDays: 3), FlameTier.SPARK);
      expect(parseFlameTier(null, fallbackStreakDays: 10), FlameTier.STEADY);
      expect(parseFlameTier(null, fallbackStreakDays: 30), FlameTier.FORGE);
      expect(parseFlameTier(null, fallbackStreakDays: 60), FlameTier.MASTER);
      expect(flameTierLabel(FlameTier.FORGE), 'Flamme de Forge');
    });

    test('ProgressSummary parses resilience fields with safe defaults', () {
      final summary = ProgressSummary.fromJson({
        'totalLessonsCompleted': 12,
        'totalNotionsMastered': 4,
        'notionsToConsolidate': 2,
        'backendCompletionPercent': 20.0,
        'devopsCompletionPercent': 0.0,
        'exercisesSuccessRate': 85.0,
        'streakDays': 0,
        'streakStatus': 'EMBER',
        'flameTier': 'STEADY',
        'bestStreakDays': 14,
        'streakShields': 0,
        'shieldShards': 2,
        'shieldShardsTarget': 3,
        'rescueStreakDays': 14,
        'rescueLessonCompleted': true,
        'rescueQuizPassed': false,
        'restDayOfWeek': 'SUNDAY',
        'dueReviewsCount': 1,
      });

      expect(summary.streakStatus, StreakStatus.EMBER);
      expect(summary.flameTier, FlameTier.STEADY);
      expect(summary.bestStreakDays, 14);
      expect(summary.shieldShards, 2);
      expect(summary.rescueStreakDays, 14);
      expect(summary.rescueLessonCompleted, isTrue);
      expect(summary.rescueQuizPassed, isFalse);
      expect(summary.restDayOfWeek, 'SUNDAY');
    });
  });
}
