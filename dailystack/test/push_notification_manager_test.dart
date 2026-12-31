import 'package:dailystack/core/notifications/push_notification_manager.dart';
import 'package:dailystack/features/auth/models/auth_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('resolveStreakDangerTime calculates from reminder and stays before 24:00', () {
    expect(
      resolveStreakDangerTime(const TimeOfDay(hour: 10, minute: 0)),
      const TimeOfDay(hour: 20, minute: 0),
    );
    expect(
      resolveStreakDangerTime(const TimeOfDay(hour: 18, minute: 0)),
      const TimeOfDay(hour: 20, minute: 0),
    );
    expect(
      resolveStreakDangerTime(const TimeOfDay(hour: 20, minute: 0)),
      const TimeOfDay(hour: 22, minute: 0),
    );
    expect(
      resolveStreakDangerTime(const TimeOfDay(hour: 22, minute: 30)),
      const TimeOfDay(hour: 23, minute: 30),
    );
    expect(
      resolveStreakDangerTime(const TimeOfDay(hour: 23, minute: 40)),
      const TimeOfDay(hour: 23, minute: 50),
    );
    expect(
      resolveStreakDangerTime(const TimeOfDay(hour: 23, minute: 55)),
      const TimeOfDay(hour: 23, minute: 55),
    );
  });

  test('UserPreferences parses timezone with UTC fallback', () {
    final paris = UserPreferences.fromJson({
      'theme': 'DARK',
      'textSize': 'MEDIUM',
      'dailyReminderTime': '07:30:00',
      'timezone': 'Europe/Paris',
    });
    expect(paris.timezone, 'Europe/Paris');

    final fallback = UserPreferences.fromJson({});
    expect(fallback.timezone, 'UTC');
    expect(fallback.dailyReminderTime, '10:00:00');
  });
}
