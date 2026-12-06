import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../copy.dart';
import 'reminders.dart';

/// [ReminderScheduler] backed by flutter_local_notifications. The plugin is
/// only touched on first use, so tests and screens that never schedule
/// anything need no platform channel.
class LocalNotificationScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;
  void Function(String prayerId)? _open;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'daily_reminders',
      Copy.remindersChannel,
      importance: Importance.high,
    ),
    iOS: DarwinNotificationDetails(),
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
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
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
    () async {
      await _init();
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _openPayload(launch!.notificationResponse?.payload);
      }
    }().catchError((Object _) {}); // No plugin (tests, desktop): no taps.
  }

  @override
  Future<bool> requestPermission() async {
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
      _ => false,
    };
  }

  @override
  Future<void> schedule(List<Reminder> reminders) async {
    await _init();
    await _plugin.cancelAllPendingNotifications();
    final now = tz.TZDateTime.now(tz.local);
    for (final (index, reminder) in reminders.indexed) {
      if (!reminder.enabled) continue;
      var next = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        reminder.hour,
        reminder.minute,
      );
      if (!next.isAfter(now)) next = next.add(const Duration(days: 1));
      await _plugin.zonedSchedule(
        id: index,
        title: reminder.label.isEmpty ? Copy.reminderTitle : reminder.label,
        body: reminder.prayer?.title ?? Copy.reminderBody,
        payload: reminder.prayer?.id,
        scheduledDate: next,
        notificationDetails: _details,
        // Inexact delivery avoids the exact-alarm permission on Android 14+.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }
}
