import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../copy.dart';
import 'reminders.dart';

/// [ReminderScheduler] backed by flutter_local_notifications. The plugin is
/// set up on first use, which is at launch once [onOpenPrayer] is called.
/// Without the plugin (tests) that setup fails quietly. The plugin can't
/// repeat scheduled notifications on Windows or schedule any on Linux, so
/// there reminders never ask for permission and nothing is scheduled.
class LocalNotificationScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  static bool get _supported => const {
    TargetPlatform.android,
    TargetPlatform.iOS,
    TargetPlatform.macOS,
  }.contains(defaultTargetPlatform);
  Future<void>? _ready;
  void Function(String prayerId)? _open;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'daily_reminders',
      Copy.remindersChannel,
      importance: Importance.high,
    ),
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
  );

  static const _darwinSettings = DarwinInitializationSettings(
    requestAlertPermission: false,
    requestBadgePermission: false,
    requestSoundPermission: false,
  );

  Future<void> _init() => _ready ??= () async {
    tz_data.initializeTimeZones();
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(
      zone.identifier == 'UTC' ? tz.UTC : tz.getLocation(zone.identifier),
    );
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: _darwinSettings,
        macOS: _darwinSettings,
      ),
      onDidReceiveNotificationResponse: (response) =>
          _openPayload(response.payload),
    );
  }();

  void _openPayload(String? prayerId) {
    if (prayerId != null && prayerId.isNotEmpty) _open?.call(prayerId);
  }

  @override
  void onOpenPrayer(void Function(String prayerId) open) {
    _open = open;
    if (!_supported) return;
    () async {
      // After the first frame: setup parses the whole timezone database.
      await Future<void>.microtask(() {});
      try {
        await _init();
        final launch = await _plugin.getNotificationAppLaunchDetails();
        if (launch?.didNotificationLaunchApp ?? false) {
          _openPayload(launch!.notificationResponse?.payload);
        }
      } catch (error) {
        debugPrint('Notification setup failed: $error');
      }
    }();
  }

  @override
  Future<bool> requestPermission() async {
    if (!_supported) return false;
    await _init();
    return switch (defaultTargetPlatform) {
      TargetPlatform.android =>
        await _plugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.requestNotificationsPermission() ??
            false,
      TargetPlatform.iOS =>
        await _plugin
                .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, sound: true) ??
            false,
      TargetPlatform.macOS =>
        await _plugin
                .resolvePlatformSpecificImplementation<
                  MacOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, sound: true) ??
            false,
      _ => false,
    };
  }

  @override
  Future<void> schedule(List<Reminder> reminders) async {
    if (!_supported) return;
    await _init();
    await _plugin.cancelAllPendingNotifications();
    final now = tz.TZDateTime.now(tz.local);
    for (final (index, reminder) in reminders.indexed) {
      if (!reminder.enabled) continue;
      tz.TZDateTime on(int dayOffset) => tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day + dayOffset,
        reminder.hour,
        reminder.minute,
      );
      final daily = reminder.days == Reminder.everyDay;
      // Daily: one repeating notification. Otherwise one per weekday, each
      // repeating weekly; ids stay unique as index * 8 + weekday.
      for (final weekday in daily ? [0] : reminder.weekdays) {
        var offset = 0;
        while (!on(offset).isAfter(now) ||
            (weekday != 0 && on(offset).weekday != weekday)) {
          offset++;
        }
        await _schedule(
          id: index * 8 + weekday,
          reminder: reminder,
          at: on(offset),
          repeat: daily
              ? DateTimeComponents.time
              : DateTimeComponents.dayOfWeekAndTime,
        );
      }
    }
  }

  Future<void> _schedule({
    required int id,
    required Reminder reminder,
    required tz.TZDateTime at,
    required DateTimeComponents repeat,
  }) => _plugin.zonedSchedule(
    id: id,
    title: reminder.label.isEmpty ? Copy.reminderTitle : reminder.label,
    body: reminder.prayer?.title ?? Copy.reminderBody,
    payload: reminder.prayer?.id,
    scheduledDate: at,
    notificationDetails: _details,
    // Inexact delivery avoids the exact-alarm permission on Android 14+.
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    matchDateTimeComponents: repeat,
  );
}
