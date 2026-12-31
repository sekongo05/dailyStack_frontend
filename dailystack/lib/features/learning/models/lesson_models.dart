import '../../auth/models/auth_models.dart';
import '../../practice/models/practice_models.dart';
import '../../watch/models/news_models.dart';

enum LessonProgressStatus { LOCKED, AVAILABLE, IN_PROGRESS, COMPLETED }

enum ChapterExamStatus { LOCKED, AVAILABLE, COOLDOWN, PASSED }

enum PlacementTestStatus { AVAILABLE, COOLDOWN, PASSED, ALREADY_UNLOCKED }

enum SectionType {
  TITLE,
  INTRODUCTION,
  OBJECTIVES,
  EXPLANATION,
  EXAMPLES,
  ILLUSTRATIONS,
  PRO_SCENARIO,
  SUMMARY
}

class LessonSection {
  final int id;
  final SectionType sectionType;
  final String title;
  final String contentMarkdown;
  final int orderIndex;

  LessonSection({
    required this.id,
    required this.sectionType,
    required this.title,
    required this.contentMarkdown,
    required this.orderIndex,
  });

  factory LessonSection.fromJson(Map<String, dynamic> json) {
    return LessonSection(
      id: json['id'] as int,
      sectionType: SectionType.values.firstWhere(
        (e) => e.name == json['sectionType'],
        orElse: () => SectionType.EXPLANATION,
      ),
      title: json['title'] as String,
      contentMarkdown: json['contentMarkdown'] as String,
      orderIndex: json['orderIndex'] as int,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'sectionType': sectionType.name,
        'title': title,
        'contentMarkdown': contentMarkdown,
        'orderIndex': orderIndex,
      };
}

class UserProgress {
  final LessonProgressStatus status;
  final int lastReadSectionIndex;
  final double scrollOffsetRatio;
  final String? startedAt;
  final String? completedAt;
  final bool rereadRequired;

  UserProgress({
    required this.status,
    required this.lastReadSectionIndex,
    required this.scrollOffsetRatio,
    this.startedAt,
    this.completedAt,
    this.rereadRequired = false,
  });

  factory UserProgress.fromJson(Map<String, dynamic> json) {
    return UserProgress(
      status: LessonProgressStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => LessonProgressStatus.AVAILABLE,
      ),
      lastReadSectionIndex: json['lastReadSectionIndex'] as int? ?? 0,
      scrollOffsetRatio: (json['scrollOffsetRatio'] as num?)?.toDouble() ?? 0.0,
      startedAt: json['startedAt'] as String?,
      completedAt: json['completedAt'] as String?,
      rereadRequired: json['rereadRequired'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'status': status.name,
        'lastReadSectionIndex': lastReadSectionIndex,
        'scrollOffsetRatio': scrollOffsetRatio,
        if (startedAt != null) 'startedAt': startedAt,
        if (completedAt != null) 'completedAt': completedAt,
        'rereadRequired': rereadRequired,
      };
}

class LessonQuizFinalizeResult {
  final bool passed;
  final int correctCount;
  final int totalCount;
  final int scorePercent;
  final int requiredPercent;
  final bool rereadRequired;
  final LessonProgressStatus lessonStatus;
  final int totalBeans;
  final double beansMultiplier;

  LessonQuizFinalizeResult({
    required this.passed,
    required this.correctCount,
    required this.totalCount,
    required this.scorePercent,
    this.requiredPercent = 70,
    required this.rereadRequired,
    required this.lessonStatus,
    this.totalBeans = 0,
    this.beansMultiplier = 1.0,
  });

  factory LessonQuizFinalizeResult.fromJson(Map<String, dynamic> json) {
    return LessonQuizFinalizeResult(
      passed: json['passed'] as bool? ?? false,
      correctCount: (json['correctCount'] as num?)?.toInt() ?? 0,
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
      scorePercent: (json['scorePercent'] as num?)?.toInt() ?? 0,
      requiredPercent: (json['requiredPercent'] as num?)?.toInt() ?? 70,
      rereadRequired: json['rereadRequired'] as bool? ?? false,
      lessonStatus: LessonProgressStatus.values.firstWhere(
        (e) => e.name == json['lessonStatus'],
        orElse: () => LessonProgressStatus.IN_PROGRESS,
      ),
      totalBeans: (json['totalBeans'] as num?)?.toInt() ?? 0,
      beansMultiplier: (json['beansMultiplier'] as num?)?.toDouble() ?? 1.0,
    );
  }
}

class DailyLessonSummary {
  final int id;
  final String domainCode;
  final String? curriculumCode;
  final int level;
  final String title;
  final int estimatedMinutes;
  final int sequenceDay;
  final bool revisionDay;
  final LessonProgressStatus status;
  final int lastReadSectionIndex;
  final double scrollOffsetRatio;
  final String? domainName;
  final String? colorHex;

  DailyLessonSummary({
    required this.id,
    required this.domainCode,
    this.curriculumCode,
    this.level = 1,
    required this.title,
    required this.estimatedMinutes,
    required this.sequenceDay,
    required this.revisionDay,
    required this.status,
    required this.lastReadSectionIndex,
    required this.scrollOffsetRatio,
    this.domainName,
    this.colorHex,
  });

  static String levelLabel(int lvl) => switch (lvl) {
        1 => 'Niv. 1 · Amateur',
        2 => 'Niv. 2 · Débutant',
        3 => 'Niv. 3 · Junior',
        4 => 'Niv. 4 · Senior',
        5 => 'Niv. 5 · Expert',
        _ => 'Niv. $lvl',
      };

  factory DailyLessonSummary.fromJson(Map<String, dynamic> json) {
    return DailyLessonSummary(
      id: json['id'] as int,
      domainCode: json['domainCode'] as String,
      curriculumCode: json['curriculumCode'] as String?,
      level: json['level'] as int? ?? 1,
      title: json['title'] as String,
      estimatedMinutes: json['estimatedMinutes'] as int? ?? 5,
      sequenceDay: json['sequenceDay'] as int? ?? 1,
      revisionDay: json['revisionDay'] as bool? ?? false,
      status: LessonProgressStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => LessonProgressStatus.AVAILABLE,
      ),
      lastReadSectionIndex: json['lastReadSectionIndex'] as int? ?? 0,
      scrollOffsetRatio: (json['scrollOffsetRatio'] as num?)?.toDouble() ?? 0.0,
      domainName: json['domainName'] as String?,
      colorHex: json['colorHex'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'domainCode': domainCode,
        if (curriculumCode != null) 'curriculumCode': curriculumCode,
        'level': level,
        'title': title,
        'estimatedMinutes': estimatedMinutes,
        'sequenceDay': sequenceDay,
        'revisionDay': revisionDay,
        'status': status.name,
        'lastReadSectionIndex': lastReadSectionIndex,
        'scrollOffsetRatio': scrollOffsetRatio,
        if (domainName != null) 'domainName': domainName,
        if (colorHex != null) 'colorHex': colorHex,
      };
}

class LessonDetail {
  final int id;
  final int trackId;
  final String trackTitle;
  final int level;
  final String? curriculumCode;
  final String domainCode;
  final String title;
  final String? prerequisites;
  final String? keywords;
  final int estimatedMinutes;
  final int sequenceDay;
  final bool revisionDay;
  final UserProgress? userProgress;
  final List<LessonSection> sections;

  LessonDetail({
    required this.id,
    required this.trackId,
    required this.trackTitle,
    this.level = 1,
    this.curriculumCode,
    required this.domainCode,
    required this.title,
    this.prerequisites,
    this.keywords,
    required this.estimatedMinutes,
    required this.sequenceDay,
    required this.revisionDay,
    this.userProgress,
    required this.sections,
  });

  factory LessonDetail.fromJson(Map<String, dynamic> json) {
    return LessonDetail(
      id: json['id'] as int,
      trackId: json['trackId'] as int,
      trackTitle: json['trackTitle'] as String,
      level: json['level'] as int? ?? 1,
      curriculumCode: json['curriculumCode'] as String?,
      domainCode: json['domainCode'] as String,
      title: json['title'] as String,
      prerequisites: json['prerequisites'] as String?,
      keywords: json['keywords'] as String?,
      estimatedMinutes: json['estimatedMinutes'] as int? ?? 5,
      sequenceDay: json['sequenceDay'] as int? ?? 1,
      revisionDay: json['revisionDay'] as bool? ?? false,
      userProgress: json['userProgress'] != null
          ? UserProgress.fromJson(json['userProgress'] as Map<String, dynamic>)
          : null,
      sections: (json['sections'] as List<dynamic>? ?? [])
          .map((e) => LessonSection.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'trackId': trackId,
        'trackTitle': trackTitle,
        'level': level,
        if (curriculumCode != null) 'curriculumCode': curriculumCode,
        'domainCode': domainCode,
        'title': title,
        if (prerequisites != null) 'prerequisites': prerequisites,
        if (keywords != null) 'keywords': keywords,
        'estimatedMinutes': estimatedMinutes,
        'sequenceDay': sequenceDay,
        'revisionDay': revisionDay,
        if (userProgress != null) 'userProgress': userProgress!.toJson(),
        'sections': sections.map((s) => s.toJson()).toList(),
      };
}

class ChapterExamSummary {
  final int chapterLevel;
  final ChapterExamStatus status;
  final int requiredScorePercent;
  final int questionCount;
  final int? lastScorePercent;
  final String? nextRetryDate;
  final String? passedAt;

  ChapterExamSummary({
    required this.chapterLevel,
    required this.status,
    this.requiredScorePercent = 70,
    this.questionCount = 15,
    this.lastScorePercent,
    this.nextRetryDate,
    this.passedAt,
  });

  factory ChapterExamSummary.fromJson(Map<String, dynamic> json) {
    return ChapterExamSummary(
      chapterLevel: (json['chapterLevel'] as num?)?.toInt() ?? 1,
      status: ChapterExamStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => ChapterExamStatus.LOCKED,
      ),
      requiredScorePercent:
          (json['requiredScorePercent'] as num?)?.toInt() ?? 70,
      questionCount: (json['questionCount'] as num?)?.toInt() ?? 15,
      lastScorePercent: (json['lastScorePercent'] as num?)?.toInt(),
      nextRetryDate: json['nextRetryDate'] as String?,
      passedAt: json['passedAt'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'chapterLevel': chapterLevel,
        'status': status.name,
        'requiredScorePercent': requiredScorePercent,
        'questionCount': questionCount,
        if (lastScorePercent != null) 'lastScorePercent': lastScorePercent,
        if (nextRetryDate != null) 'nextRetryDate': nextRetryDate,
        if (passedAt != null) 'passedAt': passedAt,
      };
}

class FailedLessonRef {
  final int lessonId;
  final String title;
  final String? curriculumCode;

  FailedLessonRef({
    required this.lessonId,
    required this.title,
    this.curriculumCode,
  });

  factory FailedLessonRef.fromJson(Map<String, dynamic> json) {
    return FailedLessonRef(
      lessonId: (json['lessonId'] as num).toInt(),
      title: json['title'] as String? ?? '',
      curriculumCode: json['curriculumCode'] as String?,
    );
  }
}

class ChapterExamStatusDetail {
  final int chapterLevel;
  final String chapterTitle;
  final ChapterExamStatus status;
  final int requiredScorePercent;
  final int questionCount;
  final int completedLessons;
  final int totalLessons;
  final int? lastScorePercent;
  final String? nextRetryDate;
  final String? passedAt;
  final List<FailedLessonRef> failedLessons;
  final UserBadge? badge;

  ChapterExamStatusDetail({
    required this.chapterLevel,
    required this.chapterTitle,
    required this.status,
    required this.requiredScorePercent,
    required this.questionCount,
    required this.completedLessons,
    required this.totalLessons,
    this.lastScorePercent,
    this.nextRetryDate,
    this.passedAt,
    this.failedLessons = const [],
    this.badge,
  });

  factory ChapterExamStatusDetail.fromJson(Map<String, dynamic> json) {
    return ChapterExamStatusDetail(
      chapterLevel: (json['chapterLevel'] as num?)?.toInt() ?? 1,
      chapterTitle: json['chapterTitle'] as String? ?? '',
      status: ChapterExamStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => ChapterExamStatus.LOCKED,
      ),
      requiredScorePercent:
          (json['requiredScorePercent'] as num?)?.toInt() ?? 70,
      questionCount: (json['questionCount'] as num?)?.toInt() ?? 15,
      completedLessons: (json['completedLessons'] as num?)?.toInt() ?? 0,
      totalLessons: (json['totalLessons'] as num?)?.toInt() ?? 0,
      lastScorePercent: (json['lastScorePercent'] as num?)?.toInt(),
      nextRetryDate: json['nextRetryDate'] as String?,
      passedAt: json['passedAt'] as String?,
      failedLessons: (json['failedLessons'] as List<dynamic>? ?? [])
          .map((e) => FailedLessonRef.fromJson(e as Map<String, dynamic>))
          .toList(),
      badge: json['badge'] != null
          ? UserBadge.fromJson(json['badge'] as Map<String, dynamic>)
          : null,
    );
  }
}

class ChapterExamStartData {
  final int attemptId;
  final int chapterLevel;
  final String chapterTitle;
  final int totalQuestions;
  final int requiredScorePercent;
  final List<Exercise> questions;

  ChapterExamStartData({
    required this.attemptId,
    required this.chapterLevel,
    required this.chapterTitle,
    required this.totalQuestions,
    required this.requiredScorePercent,
    required this.questions,
  });

  factory ChapterExamStartData.fromJson(Map<String, dynamic> json) {
    return ChapterExamStartData(
      attemptId: (json['attemptId'] as num).toInt(),
      chapterLevel: (json['chapterLevel'] as num?)?.toInt() ?? 1,
      chapterTitle: json['chapterTitle'] as String? ?? '',
      totalQuestions: (json['totalQuestions'] as num?)?.toInt() ?? 15,
      requiredScorePercent:
          (json['requiredScorePercent'] as num?)?.toInt() ?? 70,
      questions: (json['questions'] as List<dynamic>? ?? [])
          .map((e) => Exercise.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class ExamQuestionResult {
  final int exerciseId;
  final String question;
  final bool correct;
  final String? explanation;
  final int? lessonId;
  final String? lessonTitle;

  ExamQuestionResult({
    required this.exerciseId,
    required this.question,
    required this.correct,
    this.explanation,
    this.lessonId,
    this.lessonTitle,
  });

  factory ExamQuestionResult.fromJson(Map<String, dynamic> json) {
    return ExamQuestionResult(
      exerciseId: (json['exerciseId'] as num).toInt(),
      question: json['question'] as String? ?? '',
      correct: json['correct'] as bool? ?? false,
      explanation: json['explanation'] as String?,
      lessonId: (json['lessonId'] as num?)?.toInt(),
      lessonTitle: json['lessonTitle'] as String?,
    );
  }
}

class ChapterExamSubmitResult {
  final int attemptId;
  final int chapterLevel;
  final bool passed;
  final int correctCount;
  final int totalCount;
  final int scorePercent;
  final int requiredPercent;
  final int? unlockedNextChapterLevel;
  final String? nextRetryDate;
  final int beansAwarded;
  final int totalBeans;
  final double beansMultiplier;
  final UserBadge? awardedBadge;
  final List<FailedLessonRef> failedLessons;
  final List<ExamQuestionResult> questionResults;

  ChapterExamSubmitResult({
    required this.attemptId,
    required this.chapterLevel,
    required this.passed,
    required this.correctCount,
    required this.totalCount,
    required this.scorePercent,
    required this.requiredPercent,
    this.unlockedNextChapterLevel,
    this.nextRetryDate,
    this.beansAwarded = 0,
    this.totalBeans = 0,
    this.beansMultiplier = 1.0,
    this.awardedBadge,
    this.failedLessons = const [],
    this.questionResults = const [],
  });

  factory ChapterExamSubmitResult.fromJson(Map<String, dynamic> json) {
    return ChapterExamSubmitResult(
      attemptId: (json['attemptId'] as num).toInt(),
      chapterLevel: (json['chapterLevel'] as num?)?.toInt() ?? 1,
      passed: json['passed'] as bool? ?? false,
      correctCount: (json['correctCount'] as num?)?.toInt() ?? 0,
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
      scorePercent: (json['scorePercent'] as num?)?.toInt() ?? 0,
      requiredPercent: (json['requiredPercent'] as num?)?.toInt() ?? 70,
      unlockedNextChapterLevel:
          (json['unlockedNextChapterLevel'] as num?)?.toInt(),
      nextRetryDate: json['nextRetryDate'] as String?,
      beansAwarded: (json['beansAwarded'] as num?)?.toInt() ?? 0,
      totalBeans: (json['totalBeans'] as num?)?.toInt() ?? 0,
      beansMultiplier: (json['beansMultiplier'] as num?)?.toDouble() ?? 1.0,
      awardedBadge: json['awardedBadge'] != null
          ? UserBadge.fromJson(json['awardedBadge'] as Map<String, dynamic>)
          : null,
      failedLessons: (json['failedLessons'] as List<dynamic>? ?? [])
          .map((e) => FailedLessonRef.fromJson(e as Map<String, dynamic>))
          .toList(),
      questionResults: (json['questionResults'] as List<dynamic>? ?? [])
          .map((e) => ExamQuestionResult.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class PlacementTestStatusDetail {
  final PlacementTestStatus status;
  final int requiredScorePercent;
  final int questionCount;
  final int cooldownDaysOnFail;
  final int? lastScorePercent;
  final String? nextRetryDate;
  final String? passedAt;
  final List<String> weakTopics;
  final UserBadge? badge;

  PlacementTestStatusDetail({
    required this.status,
    this.requiredScorePercent = 70,
    this.questionCount = 20,
    this.cooldownDaysOnFail = 3,
    this.lastScorePercent,
    this.nextRetryDate,
    this.passedAt,
    this.weakTopics = const [],
    this.badge,
  });

  factory PlacementTestStatusDetail.fromJson(Map<String, dynamic> json) {
    return PlacementTestStatusDetail(
      status: PlacementTestStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => PlacementTestStatus.AVAILABLE,
      ),
      requiredScorePercent:
          (json['requiredScorePercent'] as num?)?.toInt() ?? 70,
      questionCount: (json['questionCount'] as num?)?.toInt() ?? 20,
      cooldownDaysOnFail: (json['cooldownDaysOnFail'] as num?)?.toInt() ?? 3,
      lastScorePercent: (json['lastScorePercent'] as num?)?.toInt(),
      nextRetryDate: json['nextRetryDate'] as String?,
      passedAt: json['passedAt'] as String?,
      weakTopics: (json['weakTopics'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      badge: json['badge'] != null
          ? UserBadge.fromJson(json['badge'] as Map<String, dynamic>)
          : null,
    );
  }
}

class PlacementTestStartData {
  final int attemptId;
  final int totalQuestions;
  final int requiredScorePercent;
  final List<Exercise> questions;

  PlacementTestStartData({
    required this.attemptId,
    required this.totalQuestions,
    required this.requiredScorePercent,
    required this.questions,
  });

  factory PlacementTestStartData.fromJson(Map<String, dynamic> json) {
    return PlacementTestStartData(
      attemptId: (json['attemptId'] as num).toInt(),
      totalQuestions: (json['totalQuestions'] as num?)?.toInt() ?? 20,
      requiredScorePercent:
          (json['requiredScorePercent'] as num?)?.toInt() ?? 70,
      questions: (json['questions'] as List<dynamic>? ?? [])
          .map((e) => Exercise.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class PlacementTestSubmitResult {
  final int attemptId;
  final bool passed;
  final int correctCount;
  final int totalCount;
  final int scorePercent;
  final int requiredPercent;
  final bool unlockedSpringBoot;
  final String? nextRetryDate;
  final int beansAwarded;
  final int totalBeans;
  final double beansMultiplier;
  final UserBadge? awardedBadge;
  final List<String> weakTopics;
  final List<ExamQuestionResult> questionResults;

  PlacementTestSubmitResult({
    required this.attemptId,
    required this.passed,
    required this.correctCount,
    required this.totalCount,
    required this.scorePercent,
    required this.requiredPercent,
    required this.unlockedSpringBoot,
    this.nextRetryDate,
    this.beansAwarded = 0,
    this.totalBeans = 0,
    this.beansMultiplier = 1.0,
    this.awardedBadge,
    this.weakTopics = const [],
    this.questionResults = const [],
  });

  factory PlacementTestSubmitResult.fromJson(Map<String, dynamic> json) {
    return PlacementTestSubmitResult(
      attemptId: (json['attemptId'] as num).toInt(),
      passed: json['passed'] as bool? ?? false,
      correctCount: (json['correctCount'] as num?)?.toInt() ?? 0,
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
      scorePercent: (json['scorePercent'] as num?)?.toInt() ?? 0,
      requiredPercent: (json['requiredPercent'] as num?)?.toInt() ?? 70,
      unlockedSpringBoot: json['unlockedSpringBoot'] as bool? ?? false,
      nextRetryDate: json['nextRetryDate'] as String?,
      beansAwarded: (json['beansAwarded'] as num?)?.toInt() ?? 0,
      totalBeans: (json['totalBeans'] as num?)?.toInt() ?? 0,
      beansMultiplier: (json['beansMultiplier'] as num?)?.toDouble() ?? 1.0,
      awardedBadge: json['awardedBadge'] != null
          ? UserBadge.fromJson(json['awardedBadge'] as Map<String, dynamic>)
          : null,
      weakTopics: (json['weakTopics'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      questionResults: (json['questionResults'] as List<dynamic>? ?? [])
          .map((e) => ExamQuestionResult.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class Track {
  final int id;
  final String domainCode;
  final String title;
  final String? description;
  final int level;
  final int orderIndex;
  final int totalLessons;
  final int completedLessons;
  final ChapterExamSummary? chapterExam;
  final List<DailyLessonSummary> lessons;

  Track({
    required this.id,
    required this.domainCode,
    required this.title,
    this.description,
    required this.level,
    required this.orderIndex,
    required this.totalLessons,
    required this.completedLessons,
    this.chapterExam,
    required this.lessons,
  });

  factory Track.fromJson(Map<String, dynamic> json) {
    return Track(
      id: json['id'] as int,
      domainCode: json['domainCode'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      level: json['level'] as int? ?? 1,
      orderIndex: json['orderIndex'] as int? ?? 0,
      totalLessons: json['totalLessons'] as int? ?? 0,
      completedLessons: json['completedLessons'] as int? ?? 0,
      chapterExam: json['chapterExam'] != null
          ? ChapterExamSummary.fromJson(
              json['chapterExam'] as Map<String, dynamic>,
            )
          : null,
      lessons: (json['lessons'] as List<dynamic>? ?? [])
          .map((e) => DailyLessonSummary.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'domainCode': domainCode,
        'title': title,
        if (description != null) 'description': description,
        'level': level,
        'orderIndex': orderIndex,
        'totalLessons': totalLessons,
        'completedLessons': completedLessons,
        if (chapterExam != null) 'chapterExam': chapterExam!.toJson(),
        'lessons': lessons.map((l) => l.toJson()).toList(),
      };
}

class HomeBootstrap {
  final DailyLessonSummary todayLesson;
  final LessonDetail? todayLessonDetail;
  final DailyLessonSummary? tomorrowLessonPreview;
  final LessonDetail? tomorrowLessonDetail;
  final ProgressSummary? progressSummary;
  final List<TechNewsSummary> recentNews;
  final int unreadNotificationsCount;
  final StreakStatus streakStatus;
  final FlameTier flameTier;
  final int bestStreakDays;
  final int totalBeans;
  final double beansMultiplier;

  HomeBootstrap({
    required this.todayLesson,
    this.todayLessonDetail,
    this.tomorrowLessonPreview,
    this.tomorrowLessonDetail,
    this.progressSummary,
    this.recentNews = const [],
    this.unreadNotificationsCount = 0,
    this.streakStatus = StreakStatus.EXTINGUISHED,
    this.flameTier = FlameTier.NONE,
    this.bestStreakDays = 0,
    this.totalBeans = 0,
    this.beansMultiplier = 1.0,
  });

  factory HomeBootstrap.fromJson(Map<String, dynamic> json) {
    return HomeBootstrap(
      todayLesson: DailyLessonSummary.fromJson(
        json['todayLesson'] as Map<String, dynamic>,
      ),
      todayLessonDetail: json['todayLessonDetail'] != null
          ? LessonDetail.fromJson(
              json['todayLessonDetail'] as Map<String, dynamic>,
            )
          : null,
      tomorrowLessonPreview: json['tomorrowLessonPreview'] != null
          ? DailyLessonSummary.fromJson(
              json['tomorrowLessonPreview'] as Map<String, dynamic>,
            )
          : null,
      tomorrowLessonDetail: json['tomorrowLessonDetail'] != null
          ? LessonDetail.fromJson(
              json['tomorrowLessonDetail'] as Map<String, dynamic>,
            )
          : null,
      progressSummary: json['progressSummary'] != null
          ? ProgressSummary.fromJson(
              json['progressSummary'] as Map<String, dynamic>,
            )
          : null,
      recentNews: (json['recentNews'] as List<dynamic>? ?? [])
          .map((e) => TechNewsSummary.fromJson(e as Map<String, dynamic>))
          .toList(),
      unreadNotificationsCount:
          (json['unreadNotificationsCount'] as num?)?.toInt() ?? 0,
      streakStatus: parseStreakStatus(
        json['streakStatus'] as String?,
        fallbackStreakDays:
            (json['progressSummary'] as Map<String, dynamic>?)?['streakDays']
                    as int? ??
                0,
      ),
      flameTier: parseFlameTier(
        json['flameTier'] as String?,
        fallbackStreakDays:
            (json['progressSummary'] as Map<String, dynamic>?)?['streakDays']
                    as int? ??
                0,
      ),
      bestStreakDays: (json['bestStreakDays'] as num?)?.toInt() ?? 0,
      totalBeans: (json['totalBeans'] as num?)?.toInt() ?? 0,
      beansMultiplier: (json['beansMultiplier'] as num?)?.toDouble() ?? 1.0,
    );
  }

  Map<String, dynamic> toJson() => {
        'todayLesson': todayLesson.toJson(),
        if (todayLessonDetail != null)
          'todayLessonDetail': todayLessonDetail!.toJson(),
        if (tomorrowLessonPreview != null)
          'tomorrowLessonPreview': tomorrowLessonPreview!.toJson(),
        if (tomorrowLessonDetail != null)
          'tomorrowLessonDetail': tomorrowLessonDetail!.toJson(),
        if (progressSummary != null)
          'progressSummary': progressSummary!.toJson(),
        'recentNews': recentNews.map((n) => n.toJson()).toList(),
        'unreadNotificationsCount': unreadNotificationsCount,
        'streakStatus': streakStatus.name,
        'flameTier': flameTier.name,
        'bestStreakDays': bestStreakDays,
        'totalBeans': totalBeans,
        'beansMultiplier': beansMultiplier,
      };
}
