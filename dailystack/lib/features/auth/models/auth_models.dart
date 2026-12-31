import '../../practice/models/practice_models.dart';

enum ThemePreference { LIGHT, DARK, SYSTEM }

enum TextSizePreference { SMALL, MEDIUM, LARGE }

enum LearningFocus { ALL, JAVA, SPRING_BOOT, DEVOPS }

class UserPreferences {
  final ThemePreference theme;
  final TextSizePreference textSize;
  final LearningFocus preferredFocus;
  final int currentLevel;
  final String dailyReminderTime;
  final String timezone;
  final String? timezoneChangeAvailableOn;
  final bool notifyDailyLesson;
  final bool notifyImportantNews;

  UserPreferences({
    required this.theme,
    required this.textSize,
    this.preferredFocus = LearningFocus.ALL,
    this.currentLevel = 1,
    required this.dailyReminderTime,
    this.timezone = 'UTC',
    this.timezoneChangeAvailableOn,
    required this.notifyDailyLesson,
    required this.notifyImportantNews,
  });

  factory UserPreferences.fromJson(Map<String, dynamic> json) {
    return UserPreferences(
      theme: ThemePreference.values.firstWhere(
        (e) => e.name == json['theme'],
        orElse: () => ThemePreference.SYSTEM,
      ),
      textSize: TextSizePreference.values.firstWhere(
        (e) => e.name == json['textSize'],
        orElse: () => TextSizePreference.MEDIUM,
      ),
      preferredFocus: LearningFocus.values.firstWhere(
        (e) => e.name == json['preferredFocus'],
        orElse: () => LearningFocus.ALL,
      ),
      currentLevel: json['currentLevel'] as int? ?? 1,
      dailyReminderTime: json['dailyReminderTime'] as String? ?? '10:00:00',
      timezone: json['timezone'] as String? ?? 'UTC',
      timezoneChangeAvailableOn: json['timezoneChangeAvailableOn'] as String?,
      notifyDailyLesson: json['notifyDailyLesson'] as bool? ?? true,
      notifyImportantNews: json['notifyImportantNews'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'theme': theme.name,
        'textSize': textSize.name,
        'preferredFocus': preferredFocus.name,
        'currentLevel': currentLevel,
        'dailyReminderTime': dailyReminderTime,
        'timezone': timezone,
        if (timezoneChangeAvailableOn != null)
          'timezoneChangeAvailableOn': timezoneChangeAvailableOn,
        'notifyDailyLesson': notifyDailyLesson,
        'notifyImportantNews': notifyImportantNews,
      };
}

class UserBadge {
  final String code;
  final String title;
  final String subtitle;
  final String iconKey;
  final int? chapterLevel;
  final bool unlocked;
  final String? awardedAt;

  const UserBadge({
    required this.code,
    required this.title,
    required this.subtitle,
    required this.iconKey,
    this.chapterLevel,
    required this.unlocked,
    this.awardedAt,
  });

  factory UserBadge.fromJson(Map<String, dynamic> json) {
    return UserBadge(
      code: json['code'] as String? ?? '',
      title: json['title'] as String? ?? '',
      subtitle: json['subtitle'] as String? ?? '',
      iconKey: json['iconKey'] as String? ?? 'award',
      chapterLevel: (json['chapterLevel'] as num?)?.toInt(),
      unlocked: json['unlocked'] as bool? ?? false,
      awardedAt: json['awardedAt'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'code': code,
        'title': title,
        'subtitle': subtitle,
        'iconKey': iconKey,
        if (chapterLevel != null) 'chapterLevel': chapterLevel,
        'unlocked': unlocked,
        if (awardedAt != null) 'awardedAt': awardedAt,
      };
}

class UserProfile {
  final int id;
  final String email;
  final String username;
  final String role;
  final int currentLevel;
  final int streakDays;
  final int bestStreakDays;
  final FlameTier flameTier;
  final int totalBeans;
  final double beansMultiplier;
  final String? lastActiveDate;
  final UserPreferences? preferences;
  final List<UserBadge> badges;

  UserProfile({
    required this.id,
    required this.email,
    required this.username,
    required this.role,
    required this.currentLevel,
    required this.streakDays,
    this.bestStreakDays = 0,
    this.flameTier = FlameTier.NONE,
    this.totalBeans = 0,
    this.beansMultiplier = 1.0,
    this.lastActiveDate,
    this.preferences,
    this.badges = const [],
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final prefs = json['preferences'] != null
        ? UserPreferences.fromJson(json['preferences'] as Map<String, dynamic>)
        : null;
    return UserProfile(
      id: json['id'] as int,
      email: json['email'] as String,
      username: json['username'] as String,
      role: json['role'] as String,
      currentLevel: json['currentLevel'] as int? ?? 1,
      streakDays: json['streakDays'] as int? ?? 0,
      bestStreakDays:
          json['bestStreakDays'] as int? ?? (json['streakDays'] as int? ?? 0),
      flameTier: parseFlameTier(
        json['flameTier'] as String?,
        fallbackStreakDays: json['streakDays'] as int? ?? 0,
      ),
      totalBeans: (json['totalBeans'] as num?)?.toInt() ?? 0,
      beansMultiplier: (json['beansMultiplier'] as num?)?.toDouble() ?? 1.0,
      lastActiveDate: json['lastActiveDate'] as String?,
      preferences: prefs,
      badges: (json['badges'] as List<dynamic>? ?? [])
          .map((e) => UserBadge.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'email': email,
        'username': username,
        'role': role,
        'currentLevel': currentLevel,
        'streakDays': streakDays,
        'bestStreakDays': bestStreakDays,
        'flameTier': flameTier.name,
        'totalBeans': totalBeans,
        'beansMultiplier': beansMultiplier,
        if (lastActiveDate != null) 'lastActiveDate': lastActiveDate,
        if (preferences != null) 'preferences': preferences!.toJson(),
        if (badges.isNotEmpty) 'badges': badges.map((b) => b.toJson()).toList(),
      };
}

class AuthResponse {
  final String accessToken;
  final String refreshToken;
  final int expiresIn;
  final UserProfile user;

  AuthResponse({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
    required this.user,
  });

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    return AuthResponse(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
      expiresIn: json['expiresIn'] as int? ?? 86400000,
      user: UserProfile.fromJson(json['user'] as Map<String, dynamic>),
    );
  }
}
