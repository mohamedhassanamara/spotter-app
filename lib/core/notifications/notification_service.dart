import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Local notifications for the rest timer. Scheduled with the OS, so they fire with the phone locked. On Android it also shows the
/// ongoing workout notification (the iPhone uses a Live Activity instead).
class NotificationService {
  NotificationService([FlutterLocalNotificationsPlugin? plugin]) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static const int restTimerId = 1001;
  static const int streakReminderId = 1002;
  static const restDayNoteId = 1003;
  static const workoutId = 1004;

  /// Android status-bar icon (a white silhouette; the launcher icon would show as a blank square).
  static const _androidIcon = 'ic_stat_spotter';

  Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      debugPrint('Timezone setup failed, using UTC: $e');
    }
    const settings = InitializationSettings(
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestSoundPermission: false,
        requestBadgePermission: false,
      ),
      android: AndroidInitializationSettings(_androidIcon),
    );
    await _plugin.initialize(settings: settings);
    _ready = true;
  }

  Future<bool> requestPermission() async {
    await init();
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) return await ios.requestPermissions(alert: true, sound: true, badge: false) ?? false;
    // Android 13+ asks at runtime; older versions grant it on install.
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    return false;
  }

  /// Android's ongoing workout notification: what to do next, and a live clock the system draws (the rest countdown while resting,
  /// the workout time otherwise), so nothing needs updating while the screen is off. Silent, can't be swiped away mid-workout.
  Future<void> showWorkout({
    required String title,
    required String body,
    required DateTime clockFrom,
    required bool countDown,
    String? subText,
    Color? color,
  }) async {
    await init();
    await _plugin.show(
      id: workoutId,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'workout',
          'Workout in progress',
          channelDescription: 'Your current exercise, next set and rest timer while you train.',
          importance: Importance.low,
          priority: Priority.low,
          ongoing: true,
          autoCancel: false,
          onlyAlertOnce: true,
          silent: true,
          playSound: false,
          enableVibration: false,
          showWhen: true,
          when: clockFrom.millisecondsSinceEpoch,
          usesChronometer: true,
          chronometerCountDown: countDown,
          category: AndroidNotificationCategory.workout,
          visibility: NotificationVisibility.public,
          subText: subText,
          color: color,
        ),
      ),
    );
  }

  Future<void> cancelWorkout() async {
    await init();
    await _plugin.cancel(id: workoutId);
  }

  Future<void> scheduleRestDone(DateTime at, {String body = 'Rest is over. Next set!'}) async {
    await init();
    await _plugin.cancel(id: restTimerId);
    if (!at.isAfter(DateTime.now())) return;
    await _plugin.zonedSchedule(
      id: restTimerId,
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      notificationDetails: const NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          sound: 'ready.wav', // copied to Library/Sounds by the app (ios/Runner/AppDelegate.swift)
          presentBanner: true,
          interruptionLevel: InterruptionLevel.active,
        ),
        android: AndroidNotificationDetails('rest_timer', 'Rest timer', importance: Importance.high, priority: Priority.high),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: 'Rest done',
      body: body,
    );
  }

  Future<void> cancelRest() async {
    await init();
    await _plugin.cancel(id: restTimerId);
  }

  /// The streak's last-chance reminder (one at a time; rescheduled whenever the streak changes).
  Future<void> scheduleStreakReminder(DateTime at, {required String body}) async {
    await init();
    await _plugin.cancel(id: streakReminderId);
    if (!at.isAfter(DateTime.now())) return;
    await _plugin.zonedSchedule(
      id: streakReminderId,
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      notificationDetails: const NotificationDetails(
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true, presentBanner: true),
        android: AndroidNotificationDetails('streak', 'Streak reminder', importance: Importance.defaultImportance),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: 'Streak',
      body: body,
    );
  }

  Future<void> cancelStreakReminder() async {
    await init();
    await _plugin.cancel(id: streakReminderId);
  }

  /// Spotter's rest-day note (one at a time).
  Future<void> scheduleRestDayNote(DateTime at, {required String body}) async {
    await init();
    await _plugin.cancel(id: restDayNoteId);
    if (!at.isAfter(DateTime.now())) return;
    await _plugin.zonedSchedule(
      id: restDayNoteId,
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      notificationDetails: const NotificationDetails(
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: false, presentBanner: true, interruptionLevel: InterruptionLevel.passive),
        android: AndroidNotificationDetails('spotter', 'Spotter', importance: Importance.low),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: 'Spotter',
      body: body,
    );
  }

  Future<void> cancelRestDayNote() async {
    await init();
    await _plugin.cancel(id: restDayNoteId);
  }
}
