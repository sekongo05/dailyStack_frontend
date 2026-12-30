import 'package:dailystack/features/practice/models/practice_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Streak, FlameTier & Beans models', () {
    test('parseStreakStatus handles strict states', () {
      expect(parseStreakStatus('ACTIVE_TODAY'), StreakStatus.ACTIVE_TODAY);
      expect(parseStreakStatus('PENDING_TODAY'), StreakStatus.PENDING_TODAY);
      expect(parseStreakStatus('EXTINGUISHED'), StreakStatus.EXTINGUISHED);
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

    test('ProgressSummary parses Beans, multiplier and bestStreakDays', () {
      final summary = ProgressSummary.fromJson({
        'totalLessonsCompleted': 12,
        'totalNotionsMastered': 4,
        'notionsToConsolidate': 2,
        'backendCompletionPercent': 20.0,
        'devopsCompletionPercent': 0.0,
        'exercisesSuccessRate': 85.0,
        'streakDays': 10,
        'streakStatus': 'PENDING_TODAY',
        'flameTier': 'STEADY',
        'bestStreakDays': 14,
        'totalBeans': 350,
        'beansMultiplier': 1.5,
      });

      expect(summary.streakStatus, StreakStatus.PENDING_TODAY);
      expect(summary.flameTier, FlameTier.STEADY);
      expect(summary.bestStreakDays, 14);
      expect(summary.totalBeans, 350);
      expect(summary.beansMultiplier, 1.5);
    });
  });
}
