enum MasteryLevel { DISCOVERY, IN_PROGRESS, MASTERED }

enum ExerciseType {
  MCQ,
  OPEN_QUESTION,
  REFLECTION,
  CASE_STUDY,
  CODE_SNIPPET,
  SHORT_CHALLENGE,
  FILL_BLANK,
  BUG_LINE,
  TRUE_FALSE
}

class ExerciseOption {
  final int id;
  final String text;
  final int orderIndex;

  ExerciseOption({
    required this.id,
    required this.text,
    required this.orderIndex,
  });

  factory ExerciseOption.fromJson(Map<String, dynamic> json) {
    return ExerciseOption(
      id: json['id'] as int,
      text: json['text'] as String,
      orderIndex: json['orderIndex'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'orderIndex': orderIndex,
      };
}

class Exercise {
  final int id;
  final int lessonId;
  final int? conceptId;
  final String? conceptName;
  final ExerciseType type;
  final String question;
  final String? codeSnippet;
  final int points;
  final bool inlineCheck;
  final List<ExerciseOption> options;

  Exercise({
    required this.id,
    required this.lessonId,
    this.conceptId,
    this.conceptName,
    required this.type,
    required this.question,
    this.codeSnippet,
    required this.points,
    this.inlineCheck = false,
    required this.options,
  });

  factory Exercise.fromJson(Map<String, dynamic> json) {
    final rawType = json['type']?.toString().toUpperCase();
    return Exercise(
      id: json['id'] as int,
      lessonId: json['lessonId'] as int,
      conceptId: json['conceptId'] as int?,
      conceptName: json['conceptName'] as String?,
      type: ExerciseType.values.firstWhere(
        (e) => e.name == rawType,
        orElse: () => ExerciseType.MCQ,
      ),
      question: json['question'] as String,
      codeSnippet: json['codeSnippet'] as String?,
      points: json['points'] as int? ?? 10,
      inlineCheck: json['inlineCheck'] as bool? ?? false,
      options: (json['options'] as List<dynamic>? ?? [])
          .map((e) => ExerciseOption.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'lessonId': lessonId,
        if (conceptId != null) 'conceptId': conceptId,
        if (conceptName != null) 'conceptName': conceptName,
        'type': type.name,
        'question': question,
        if (codeSnippet != null) 'codeSnippet': codeSnippet,
        'points': points,
        'inlineCheck': inlineCheck,
        'options': options.map((o) => o.toJson()).toList(),
      };
}

class EvaluationResult {
  final int exerciseId;
  final int? correctOptionId;
  final List<int>? correctOrderedOptionIds;
  final bool correct;
  final int scoreEarned;
  final String explanation;
  final String? optionFeedback;
  final MasteryLevel conceptMasteryLevel;
  final double conceptScoreRatio;
  final String? nextReviewDate;
  final int? reviewIntervalDays;
  final LivesStatus? livesStatus;
  final bool lifeLost;
  final bool lifeRecovered;

  EvaluationResult({
    required this.exerciseId,
    this.correctOptionId,
    this.correctOrderedOptionIds,
    required this.correct,
    required this.scoreEarned,
    required this.explanation,
    this.optionFeedback,
    required this.conceptMasteryLevel,
    required this.conceptScoreRatio,
    this.nextReviewDate,
    this.reviewIntervalDays,
    this.livesStatus,
    this.lifeLost = false,
    this.lifeRecovered = false,
  });

  factory EvaluationResult.fromJson(Map<String, dynamic> json) {
    return EvaluationResult(
      exerciseId: json['exerciseId'] as int,
      correctOptionId: json['correctOptionId'] as int?,
      correctOrderedOptionIds:
          (json['correctOrderedOptionIds'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList(),
      correct: json['correct'] as bool? ?? false,
      scoreEarned: json['scoreEarned'] as int? ?? 0,
      explanation: json['explanation'] as String? ?? '',
      optionFeedback: json['optionFeedback'] as String?,
      conceptMasteryLevel: MasteryLevel.values.firstWhere(
        (e) => e.name == json['conceptMasteryLevel'],
        orElse: () => MasteryLevel.DISCOVERY,
      ),
      conceptScoreRatio: (json['conceptScoreRatio'] as num?)?.toDouble() ?? 0.0,
      nextReviewDate: json['nextReviewDate'] as String?,
      reviewIntervalDays: (json['reviewIntervalDays'] as num?)?.toInt(),
      livesStatus: json['livesStatus'] != null
          ? LivesStatus.fromJson(json['livesStatus'] as Map<String, dynamic>)
          : null,
      lifeLost: json['lifeLost'] as bool? ?? false,
      lifeRecovered: json['lifeRecovered'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'exerciseId': exerciseId,
        if (correctOptionId != null) 'correctOptionId': correctOptionId,
        if (correctOrderedOptionIds != null)
          'correctOrderedOptionIds': correctOrderedOptionIds,
        'correct': correct,
        'scoreEarned': scoreEarned,
        'explanation': explanation,
        if (optionFeedback != null) 'optionFeedback': optionFeedback,
        'conceptMasteryLevel': conceptMasteryLevel.name,
        'conceptScoreRatio': conceptScoreRatio,
        if (nextReviewDate != null) 'nextReviewDate': nextReviewDate,
        if (reviewIntervalDays != null)
          'reviewIntervalDays': reviewIntervalDays,
        if (livesStatus != null) 'livesStatus': livesStatus!.toJson(),
        'lifeLost': lifeLost,
        'lifeRecovered': lifeRecovered,
      };
}

class LivesStatus {
  final int currentLives;
  final int maxLives;
  final int regenIntervalMinutes;
  final int secondsUntilNextLife;
  final int secondsUntilFull;
  final int dailyRecoveriesUsed;
  final int dailyRecoveriesMax;

  const LivesStatus({
    this.currentLives = 5,
    this.maxLives = 5,
    this.regenIntervalMinutes = 144,
    this.secondsUntilNextLife = 0,
    this.secondsUntilFull = 0,
    this.dailyRecoveriesUsed = 0,
    this.dailyRecoveriesMax = 2,
  });

  factory LivesStatus.fromJson(Map<String, dynamic> json) {
    return LivesStatus(
      currentLives: (json['currentLives'] as num?)?.toInt() ?? 5,
      maxLives: (json['maxLives'] as num?)?.toInt() ?? 5,
      regenIntervalMinutes: (json['regenIntervalMinutes'] as num?)?.toInt() ?? 144,
      secondsUntilNextLife: (json['secondsUntilNextLife'] as num?)?.toInt() ?? 0,
      secondsUntilFull: (json['secondsUntilFull'] as num?)?.toInt() ?? 0,
      dailyRecoveriesUsed: (json['dailyRecoveriesUsed'] as num?)?.toInt() ?? 0,
      dailyRecoveriesMax: (json['dailyRecoveriesMax'] as num?)?.toInt() ?? 2,
    );
  }

  Map<String, dynamic> toJson() => {
        'currentLives': currentLives,
        'maxLives': maxLives,
        'regenIntervalMinutes': regenIntervalMinutes,
        'secondsUntilNextLife': secondsUntilNextLife,
        'secondsUntilFull': secondsUntilFull,
        'dailyRecoveriesUsed': dailyRecoveriesUsed,
        'dailyRecoveriesMax': dailyRecoveriesMax,
      };

  bool get isFull => currentLives >= maxLives;
  bool get isEmpty => currentLives <= 0;
  bool get canRecoverToday => dailyRecoveriesUsed < dailyRecoveriesMax;

  String get formattedNextLife {
    if (isFull || secondsUntilNextLife <= 0) return 'Plein';
    final hours = secondsUntilNextLife ~/ 3600;
    final minutes = (secondsUntilNextLife % 3600) ~/ 60;
    if (hours > 0) return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    return '${minutes.clamp(1, 59)} min';
  }
}

class ConceptMasterySummary {
  final int conceptId;
  final int? lessonId;
  final String conceptName;
  final String domainCode;
  final MasteryLevel masteryLevel;
  final double scoreRatio;
  final int evaluationsCount;
  final String? nextReviewDate;

  ConceptMasterySummary({
    required this.conceptId,
    this.lessonId,
    required this.conceptName,
    required this.domainCode,
    required this.masteryLevel,
    required this.scoreRatio,
    required this.evaluationsCount,
    this.nextReviewDate,
  });

  factory ConceptMasterySummary.fromJson(Map<String, dynamic> json) {
    return ConceptMasterySummary(
      conceptId: json['conceptId'] as int,
      lessonId: json['lessonId'] as int?,
      conceptName: json['conceptName'] as String,
      domainCode: json['domainCode'] as String,
      masteryLevel: MasteryLevel.values.firstWhere(
        (e) => e.name == json['masteryLevel'],
        orElse: () => MasteryLevel.DISCOVERY,
      ),
      scoreRatio: (json['scoreRatio'] as num?)?.toDouble() ?? 0.0,
      evaluationsCount: json['evaluationsCount'] as int? ?? 0,
      nextReviewDate: json['nextReviewDate'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'conceptId': conceptId,
        if (lessonId != null) 'lessonId': lessonId,
        'conceptName': conceptName,
        'domainCode': domainCode,
        'masteryLevel': masteryLevel.name,
        'scoreRatio': scoreRatio,
        'evaluationsCount': evaluationsCount,
        if (nextReviewDate != null) 'nextReviewDate': nextReviewDate,
      };
}

class ActivityDay {
  final String date;
  final int lessonsCompleted;
  final int exercisesCompleted;
  final String? primaryDomain;
  final int intensity;

  const ActivityDay({
    required this.date,
    this.lessonsCompleted = 0,
    this.exercisesCompleted = 0,
    this.primaryDomain,
    this.intensity = 0,
  });

  factory ActivityDay.fromJson(Map<String, dynamic> json) {
    return ActivityDay(
      date: json['date'] as String? ?? '',
      lessonsCompleted: (json['lessonsCompleted'] as num?)?.toInt() ?? 0,
      exercisesCompleted: (json['exercisesCompleted'] as num?)?.toInt() ?? 0,
      primaryDomain: json['primaryDomain'] as String?,
      intensity: ((json['intensity'] as num?)?.toInt() ?? 0).clamp(0, 4),
    );
  }

  Map<String, dynamic> toJson() => {
        'date': date,
        'lessonsCompleted': lessonsCompleted,
        'exercisesCompleted': exercisesCompleted,
        if (primaryDomain != null) 'primaryDomain': primaryDomain,
        'intensity': intensity,
      };
}

enum StreakStatus {
  ACTIVE_TODAY,
  PENDING_TODAY,
  FROZEN,
  EMBER,
  REST_DAY,
  EXTINGUISHED
}

StreakStatus parseStreakStatus(String? raw, {int fallbackStreakDays = 0}) {
  return switch (raw?.toUpperCase()) {
    'ACTIVE_TODAY' => StreakStatus.ACTIVE_TODAY,
    'PENDING_TODAY' => StreakStatus.PENDING_TODAY,
    'FROZEN' => StreakStatus.FROZEN,
    'EMBER' => StreakStatus.EMBER,
    'REST_DAY' => StreakStatus.REST_DAY,
    'EXTINGUISHED' => StreakStatus.EXTINGUISHED,
    _ => fallbackStreakDays > 0
        ? StreakStatus.ACTIVE_TODAY
        : StreakStatus.EXTINGUISHED,
  };
}

enum FlameTier { NONE, SPARK, STEADY, FORGE, MASTER }

FlameTier parseFlameTier(String? raw, {int fallbackStreakDays = 0}) {
  return switch (raw?.toUpperCase()) {
    'NONE' => FlameTier.NONE,
    'SPARK' => FlameTier.SPARK,
    'STEADY' => FlameTier.STEADY,
    'FORGE' => FlameTier.FORGE,
    'MASTER' => FlameTier.MASTER,
    _ => fallbackStreakDays <= 0
        ? FlameTier.NONE
        : fallbackStreakDays < 7
            ? FlameTier.SPARK
            : fallbackStreakDays < 21
                ? FlameTier.STEADY
                : fallbackStreakDays < 50
                    ? FlameTier.FORGE
                    : FlameTier.MASTER,
  };
}

String flameTierLabel(FlameTier tier) {
  return switch (tier) {
    FlameTier.NONE => 'Éteinte',
    FlameTier.SPARK => 'Étincelle',
    FlameTier.STEADY => 'Flamme Stable',
    FlameTier.FORGE => 'Flamme de Forge',
    FlameTier.MASTER => 'Flamme Maître',
  };
}

class ProgressSummary {
  final int totalLessonsCompleted;
  final int totalNotionsMastered;
  final int notionsToConsolidate;
  final double backendCompletionPercent;
  final double devopsCompletionPercent;
  final double exercisesSuccessRate;
  final int streakDays;
  final StreakStatus streakStatus;
  final FlameTier flameTier;
  final int bestStreakDays;
  final int streakShields;
  final int shieldShards;
  final int shieldShardsTarget;
  final int rescueStreakDays;
  final bool rescueLessonCompleted;
  final bool rescueQuizPassed;
  final String? restDayOfWeek;
  final bool shieldUsedRecently;
  final int dueReviewsCount;
  final List<ConceptMasterySummary> notions;
  final List<ActivityDay> activityCalendar;

  ProgressSummary({
    required this.totalLessonsCompleted,
    required this.totalNotionsMastered,
    required this.notionsToConsolidate,
    required this.backendCompletionPercent,
    required this.devopsCompletionPercent,
    required this.exercisesSuccessRate,
    required this.streakDays,
    this.streakStatus = StreakStatus.EXTINGUISHED,
    this.flameTier = FlameTier.NONE,
    this.bestStreakDays = 0,
    this.streakShields = 1,
    this.shieldShards = 0,
    this.shieldShardsTarget = 3,
    this.rescueStreakDays = 0,
    this.rescueLessonCompleted = false,
    this.rescueQuizPassed = false,
    this.restDayOfWeek,
    this.shieldUsedRecently = false,
    required this.dueReviewsCount,
    required this.notions,
    this.activityCalendar = const [],
  });

  factory ProgressSummary.fromJson(Map<String, dynamic> json) {
    return ProgressSummary(
      totalLessonsCompleted: json['totalLessonsCompleted'] as int? ?? 0,
      totalNotionsMastered: json['totalNotionsMastered'] as int? ?? 0,
      notionsToConsolidate: json['notionsToConsolidate'] as int? ?? 0,
      backendCompletionPercent:
          (json['backendCompletionPercent'] as num?)?.toDouble() ?? 0.0,
      devopsCompletionPercent:
          (json['devopsCompletionPercent'] as num?)?.toDouble() ?? 0.0,
      exercisesSuccessRate:
          (json['exercisesSuccessRate'] as num?)?.toDouble() ?? 0.0,
      streakDays: json['streakDays'] as int? ?? 0,
      streakStatus: parseStreakStatus(
        json['streakStatus'] as String?,
        fallbackStreakDays: json['streakDays'] as int? ?? 0,
      ),
      flameTier: parseFlameTier(
        json['flameTier'] as String?,
        fallbackStreakDays: json['streakDays'] as int? ?? 0,
      ),
      bestStreakDays: (json['bestStreakDays'] as num?)?.toInt() ??
          (json['streakDays'] as int? ?? 0),
      streakShields: json['streakShields'] as int? ?? 1,
      shieldShards: (json['shieldShards'] as num?)?.toInt() ?? 0,
      shieldShardsTarget: (json['shieldShardsTarget'] as num?)?.toInt() ?? 3,
      rescueStreakDays: (json['rescueStreakDays'] as num?)?.toInt() ?? 0,
      rescueLessonCompleted: json['rescueLessonCompleted'] as bool? ?? false,
      rescueQuizPassed: json['rescueQuizPassed'] as bool? ?? false,
      restDayOfWeek: json['restDayOfWeek'] as String?,
      shieldUsedRecently: json['shieldUsedRecently'] as bool? ?? false,
      dueReviewsCount: json['dueReviewsCount'] as int? ?? 0,
      notions: (json['notions'] as List<dynamic>? ?? [])
          .map((e) => ConceptMasterySummary.fromJson(e as Map<String, dynamic>))
          .toList(),
      activityCalendar: (json['activityCalendar'] as List<dynamic>? ?? [])
          .map((e) => ActivityDay.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'totalLessonsCompleted': totalLessonsCompleted,
        'totalNotionsMastered': totalNotionsMastered,
        'notionsToConsolidate': notionsToConsolidate,
        'backendCompletionPercent': backendCompletionPercent,
        'devopsCompletionPercent': devopsCompletionPercent,
        'exercisesSuccessRate': exercisesSuccessRate,
        'streakDays': streakDays,
        'streakStatus': streakStatus.name,
        'flameTier': flameTier.name,
        'bestStreakDays': bestStreakDays,
        'streakShields': streakShields,
        'shieldShards': shieldShards,
        'shieldShardsTarget': shieldShardsTarget,
        'rescueStreakDays': rescueStreakDays,
        'rescueLessonCompleted': rescueLessonCompleted,
        'rescueQuizPassed': rescueQuizPassed,
        if (restDayOfWeek != null) 'restDayOfWeek': restDayOfWeek,
        'shieldUsedRecently': shieldUsedRecently,
        'dueReviewsCount': dueReviewsCount,
        'notions': notions.map((n) => n.toJson()).toList(),
        'activityCalendar': activityCalendar.map((a) => a.toJson()).toList(),
      };
}

class LeaderboardEntry {
  final int rank;
  final String username;
  final int currentLevel;
  final int streakDays;
  final int xpPoints;
  final int completedLessons;
  final bool isCurrentUser;

  const LeaderboardEntry({
    required this.rank,
    required this.username,
    required this.currentLevel,
    required this.streakDays,
    required this.xpPoints,
    required this.completedLessons,
    this.isCurrentUser = false,
  });

  factory LeaderboardEntry.fromJson(Map<String, dynamic> json) {
    return LeaderboardEntry(
      rank: (json['rank'] as num?)?.toInt() ?? 0,
      username: json['username'] as String? ?? 'Développeur',
      currentLevel: (json['currentLevel'] as num?)?.toInt() ?? 1,
      streakDays: (json['streakDays'] as num?)?.toInt() ?? 0,
      xpPoints: (json['xpPoints'] as num?)?.toInt() ?? 0,
      completedLessons: (json['completedLessons'] as num?)?.toInt() ?? 0,
      isCurrentUser: json['isCurrentUser'] as bool? ?? false,
    );
  }
}

class LeaderboardData {
  final String period;
  final int totalParticipants;
  final LeaderboardEntry? currentUserEntry;
  final List<LeaderboardEntry> entries;

  const LeaderboardData({
    required this.period,
    required this.totalParticipants,
    this.currentUserEntry,
    required this.entries,
  });

  factory LeaderboardData.fromJson(Map<String, dynamic> json) {
    return LeaderboardData(
      period: json['period'] as String? ?? 'WEEKLY',
      totalParticipants: (json['totalParticipants'] as num?)?.toInt() ?? 0,
      currentUserEntry: json['currentUserEntry'] != null
          ? LeaderboardEntry.fromJson(
              json['currentUserEntry'] as Map<String, dynamic>,
            )
          : null,
      entries: (json['entries'] as List<dynamic>? ?? [])
          .map((e) => LeaderboardEntry.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
