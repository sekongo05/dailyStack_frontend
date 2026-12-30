import 'package:dailystack/features/auth/models/auth_models.dart';
import 'package:dailystack/features/learning/models/lesson_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Phase 3 Chapter Exam & Badge models', () {
    test('UserProfile parses badges list cleanly', () {
      final profile = UserProfile.fromJson({
        'id': 1,
        'email': 'dev@dailystak.com',
        'username': 'Dev',
        'role': 'ROLE_USER',
        'currentLevel': 2,
        'streakDays': 10,
        'bestStreakDays': 10,
        'flameTier': 'TORCH',
        'totalBeans': 175,
        'beansMultiplier': 1.5,
        'badges': [
          {
            'code': 'CHAPTER_1_JAVA_BUILDER',
            'title': 'Bâtisseur Java',
            'subtitle': 'Examen du Chapitre 1 validé (≥ 70 %)',
            'iconKey': 'foundation',
            'chapterLevel': 1,
            'unlocked': true,
            'awardedAt': '2026-12-30T23:45:00',
          },
          {
            'code': 'CHAPTER_2_COLLECTIONS_MASTER',
            'title': 'Maître des Collections & Exceptions',
            'subtitle': 'Examen du Chapitre 2 validé (≥ 70 %)',
            'iconKey': 'collections',
            'chapterLevel': 2,
            'unlocked': false,
          },
        ],
      });

      expect(profile.badges.length, 2);
      expect(profile.badges.first.unlocked, true);
      expect(profile.badges.first.title, 'Bâtisseur Java');
      expect(profile.badges.last.unlocked, false);
    });

    test('Track parses chapterExam summary and ChapterExamSubmitResult parses reward', () {
      final track = Track.fromJson({
        'id': 1,
        'domainCode': 'BACKEND',
        'title': 'Chapitre 1',
        'level': 1,
        'orderIndex': 1,
        'totalLessons': 30,
        'completedLessons': 30,
        'chapterExam': {
          'chapterLevel': 1,
          'status': 'AVAILABLE',
          'requiredScorePercent': 70,
          'questionCount': 15,
        },
        'lessons': [],
      });

      expect(track.chapterExam, isNotNull);
      expect(track.chapterExam!.status, ChapterExamStatus.AVAILABLE);
      expect(track.chapterExam!.questionCount, 15);

      final result = ChapterExamSubmitResult.fromJson({
        'attemptId': 9,
        'chapterLevel': 1,
        'passed': true,
        'correctCount': 12,
        'totalCount': 15,
        'scorePercent': 80,
        'requiredPercent': 70,
        'unlockedNextChapterLevel': 2,
        'beansAwarded': 75,
        'totalBeans': 250,
        'beansMultiplier': 1.5,
        'awardedBadge': {
          'code': 'CHAPTER_1_JAVA_BUILDER',
          'title': 'Bâtisseur Java',
          'subtitle': 'Examen du Chapitre 1 validé (≥ 70 %)',
          'iconKey': 'foundation',
          'chapterLevel': 1,
          'unlocked': true,
        },
      });

      expect(result.passed, true);
      expect(result.unlockedNextChapterLevel, 2);
      expect(result.beansAwarded, 75);
      expect(result.awardedBadge?.code, 'CHAPTER_1_JAVA_BUILDER');
    });

    test('PlacementTestStatusDetail and PlacementTestSubmitResult parse cleanly', () {
      final status = PlacementTestStatusDetail.fromJson({
        'status': 'COOLDOWN',
        'requiredScorePercent': 70,
        'questionCount': 20,
        'cooldownDaysOnFail': 3,
        'lastScorePercent': 55,
        'nextRetryDate': '2027-01-02',
        'weakTopics': ['Classes enveloppes et autoboxing', 'Les annotations Java'],
      });

      expect(status.status, PlacementTestStatus.COOLDOWN);
      expect(status.cooldownDaysOnFail, 3);
      expect(status.weakTopics.length, 2);

      final submit = PlacementTestSubmitResult.fromJson({
        'attemptId': 3,
        'passed': true,
        'correctCount': 16,
        'totalCount': 20,
        'scorePercent': 80,
        'requiredPercent': 70,
        'unlockedSpringBoot': true,
        'beansAwarded': 50,
        'totalBeans': 50,
        'beansMultiplier': 1.0,
        'awardedBadge': {
          'code': 'SPRING_BOOT_FAST_TRACK',
          'title': 'Passeport Spring Boot',
          'subtitle': 'Accès direct Spring Boot débloqué par le Test Global Java (≥ 70 %)',
          'iconKey': 'rocket',
          'unlocked': true,
        },
      });

      expect(submit.passed, true);
      expect(submit.unlockedSpringBoot, true);
      expect(submit.awardedBadge?.title, 'Passeport Spring Boot');
    });
  });
}
