import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../features/auth/models/auth_models.dart';
import '../../features/notifications/services/notification_service.dart';
import '../router/app_router.dart';
import 'web_notification_helper.dart';

const String kReminderChannelId = 'dailystack_reminders';
const String kReminderChannelName = 'Rappels quotidiens & Flammes';
const int kDailyLessonNotifId = 1001;
const int kStreakDangerNotifId = 1002;

/// Calcule l'heure d'alerte "Flamme en danger" : 20:00 par défaut,
/// ou 22:00 / +10 min si l'utilisateur a configuré son rappel principal >= 19:30.
TimeOfDay resolveStreakDangerTime(TimeOfDay dailyReminderTime) {
  final reminderMinutes = dailyReminderTime.hour * 60 + dailyReminderTime.minute;
  if (reminderMinutes < 19 * 60 + 30) {
    return const TimeOfDay(hour: 20, minute: 0);
  }
  const int maxAllowed = 23 * 60 + 30;
  if (reminderMinutes >= maxAllowed) {
    final lateMinutes =
        (reminderMinutes + 10) < (23 * 60 + 55) ? (reminderMinutes + 10) : (23 * 60 + 55);
    return TimeOfDay(hour: lateMinutes ~/ 60, minute: lateMinutes % 60);
  }
  final shifted =
      (reminderMinutes + 60) > (22 * 60) ? (reminderMinutes + 60) : (22 * 60);
  final clamped = shifted < maxAllowed ? shifted : maxAllowed;
  return TimeOfDay(hour: clamped ~/ 60, minute: clamped % 60);
}

TimeOfDay parseReminderTime(String raw) {
  final parts = raw.split(':');
  final hour = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 10 : 10;
  final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
  return TimeOfDay(hour: hour.clamp(0, 23), minute: minute.clamp(0, 59));
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}
}

class PushNotificationManager {
  PushNotificationManager._();

  static final PushNotificationManager instance = PushNotificationManager._();

  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _firebaseReady = false;
  bool _listenersAttached = false;
  String _localTimezone = 'UTC';

  bool get isSupported => kIsWeb ? isWebNotificationSupported : true;
  String get localTimezone => _localTimezone;

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    if (kIsWeb) return;

    tz_data.initializeTimeZones();
    try {
      final tzName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(tzName));
      _localTimezone = tzName;
    } catch (_) {
      _localTimezone = 'UTC';
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
      macOS: darwinInit,
    );

    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (response) {
        final route = response.payload;
        if (route != null && route.isNotEmpty) {
          AppRouter.router.go(route);
        }
      },
    );

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(
      const AndroidNotificationChannel(
        kReminderChannelId,
        kReminderChannelName,
        description:
            'Rappels de leçon quotidienne et alertes flamme en danger',
        importance: Importance.high,
      ),
    );

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _firebaseReady = Firebase.apps.isNotEmpty;
      if (_firebaseReady) {
        FirebaseMessaging.onBackgroundMessage(
          firebaseMessagingBackgroundHandler,
        );
      }
    } catch (e) {
      _firebaseReady = false;
      debugPrint('Firebase mobile non initialisé (config manquante ?) : $e');
    }
  }

  Future<String> getPermissionStatus() async {
    if (kIsWeb) {
      return webNotificationPermission;
    }
    await initialize();
    if (_firebaseReady) {
      final settings =
          await FirebaseMessaging.instance.getNotificationSettings();
      return switch (settings.authorizationStatus) {
        AuthorizationStatus.authorized ||
        AuthorizationStatus.provisional =>
          'granted',
        AuthorizationStatus.denied => 'denied',
        AuthorizationStatus.notDetermined => 'default',
      };
    }
    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    final enabled = await androidPlugin?.areNotificationsEnabled();
    if (enabled == true) return 'granted';
    return 'default';
  }

  Future<bool> requestPermissionAndRegister(
    NotificationService notificationService,
  ) async {
    await initialize();
    if (kIsWeb) {
      final status = await requestWebNotificationPermission();
      if (status != 'granted') return false;
      final token = await fetchWebFcmToken(promptIfNeeded: false);
      if (token != null && token.isNotEmpty) {
        await notificationService.registerDeviceToken(token, platform: 'web');
        return true;
      }
      return true;
    }

    var granted = false;
    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin != null) {
      granted = (await androidPlugin.requestNotificationsPermission()) ?? false;
    }
    final iosPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
    if (iosPlugin != null) {
      granted = (await iosPlugin.requestPermissions(
                alert: true,
                badge: true,
                sound: true,
              )) ??
          granted;
    }

    if (_firebaseReady) {
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      granted = granted ||
          settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;

      if (granted) {
        await _registerCurrentMobileToken(notificationService);
        attachListeners(notificationService);
      }
    }
    return granted;
  }

  Future<void> syncIfAlreadyGranted(
    NotificationService notificationService,
  ) async {
    await initialize();
    final status = await getPermissionStatus();
    if (status != 'granted') return;

    if (kIsWeb) {
      final token = await fetchWebFcmToken(promptIfNeeded: false);
      if (token != null && token.isNotEmpty) {
        await notificationService.registerDeviceToken(token, platform: 'web');
      }
      return;
    }

    if (_firebaseReady) {
      await _registerCurrentMobileToken(notificationService);
      attachListeners(notificationService);
    }
  }

  Future<void> _registerCurrentMobileToken(
    NotificationService notificationService,
  ) async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null && token.isNotEmpty) {
        final platform =
            defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
        await notificationService.registerDeviceToken(
          token,
          platform: platform,
        );
      }
    } catch (e) {
      debugPrint('Impossible de récupérer/enregistrer le token FCM mobile : $e');
    }
  }

  void attachListeners(NotificationService notificationService) {
    if (kIsWeb || !_firebaseReady || _listenersAttached) return;
    _listenersAttached = true;

    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      if (newToken.isEmpty) return;
      final platform =
          defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
      try {
        await notificationService.registerDeviceToken(
          newToken,
          platform: platform,
        );
      } catch (_) {}
    });

    FirebaseMessaging.onMessage.listen((message) {
      final title = message.notification?.title ?? 'DailyStack';
      final body = message.notification?.body ?? '';
      final route = message.data['targetRoute'] as String? ?? '/home';
      _localNotifications.show(
        message.hashCode,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            kReminderChannelId,
            kReminderChannelName,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        payload: route,
      );
    });

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      _handleOpenedMessage(message, notificationService);
    });

    FirebaseMessaging.instance.getInitialMessage().then((message) {
      if (message != null) {
        _handleOpenedMessage(message, notificationService);
      }
    });
  }

  Future<void> _handleOpenedMessage(
    RemoteMessage message,
    NotificationService notificationService,
  ) async {
    final rawId = message.data['notificationId'] as String?;
    final notifId = rawId != null ? int.tryParse(rawId) : null;
    if (notifId != null) {
      try {
        await notificationService.markAsRead(notifId);
      } catch (_) {}
    }
    final route = message.data['targetRoute'] as String?;
    if (route != null && route.isNotEmpty) {
      AppRouter.router.go(route);
    }
  }

  Future<void> syncLocalReminders(
    UserPreferences prefs, {
    int streakDays = 0,
    bool todayCompleted = false,
  }) async {
    if (kIsWeb) return;
    await initialize();

    if (!prefs.notifyDailyLesson) {
      await _localNotifications.cancel(kDailyLessonNotifId);
      await _localNotifications.cancel(kStreakDangerNotifId);
      return;
    }

    final reminderTime = parseReminderTime(prefs.dailyReminderTime);
    await _scheduleDailyLocalNotification(
      id: kDailyLessonNotifId,
      time: reminderTime,
      title: 'Votre leçon DailyStack du jour est prête',
      body: 'Accordez quelques minutes à votre progression technique.',
      payload: '/home',
      skipToday: todayCompleted,
    );

    if (streakDays > 0) {
      final streakTime = resolveStreakDangerTime(reminderTime);
      await _scheduleDailyLocalNotification(
        id: kStreakDangerNotifId,
        time: streakTime,
        title: 'Flamme en danger ($streakDays j) !',
        body:
            'Terminez votre leçon et vos QCM avant minuit pour préserver votre série.',
        payload: '/home',
        skipToday: todayCompleted,
      );
    } else {
      await _localNotifications.cancel(kStreakDangerNotifId);
    }
  }

  Future<void> _scheduleDailyLocalNotification({
    required int id,
    required TimeOfDay time,
    required String title,
    required String body,
    required String payload,
    required bool skipToday,
  }) async {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (skipToday || !scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    try {
      await _localNotifications.zonedSchedule(
        id,
        title,
        body,
        scheduled,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            kReminderChannelId,
            kReminderChannelName,
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: payload,
      );
    } catch (e) {
      debugPrint('Planification notification locale #$id ignorée : $e');
    }
  }
}
