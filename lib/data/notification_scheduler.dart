import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../copy.dart';
import 'reminders.dart';

/// [ReminderScheduler] backed by flutter_local_notifications. The plugin is
/// set up on first use, which is at launch once [onOpenPrayer] is called.
/// Without the plugin (tests) that setup fails quietly.
///
/// The plugin can't repeat notifications on Windows or schedule any on Linux
/// or web.
/// Windows instead gets one-off notifications for the next [_windowsDays]
/// days, renewed by [Reminders.reschedule] at launch. Linux and web show
/// each reminder from a timer, so only while the app (or tab) is open.
class LocalNotificationScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;
  Timer? _ticker;

  // ponytail: reminders stop if the app isn't opened for four weeks; schedule
  // further ahead if that turns out to matter.
  static const _windowsDays = 28;
  void Function(String prayerId)? _open;

  /// The reminder's "Sokafy" button. The Apple Watch shows it on reminders
  /// forwarded from the iPhone and opens the prayer in the watch app.
  static const _darwinCategory = 'reminder';
  static const _openAction = 'open';

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'daily_reminders',
      Copy.remindersChannel,
      importance: Importance.high,
    ),
    iOS: DarwinNotificationDetails(categoryIdentifier: _darwinCategory),
    macOS: DarwinNotificationDetails(categoryIdentifier: _darwinCategory),
  );

  static final _darwinSettings = DarwinInitializationSettings(
    requestAlertPermission: false,
    requestBadgePermission: false,
    requestSoundPermission: false,
    notificationCategories: [
      DarwinNotificationCategory(
        _darwinCategory,
        actions: [
          DarwinNotificationAction.plain(
            _openAction,
            Copy.openReminder,
            options: {DarwinNotificationActionOption.foreground},
          ),
        ],
      ),
    ],
  );

  Future<void> _init() => _ready ??= () async {
    // Web only shows reminders from a timer, so it needs no time zones.
    if (!kIsWeb) {
      tz_data.initializeTimeZones();
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(
        zone.identifier == 'UTC' ? tz.UTC : tz.getLocation(zone.identifier),
      );
    }
    await _plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: _darwinSettings,
        macOS: _darwinSettings,
        linux: const LinuxInitializationSettings(
          defaultActionName: Copy.openReminder,
        ),
        web: const WebInitializationSettings(),
        windows: const WindowsInitializationSettings(
          appName: 'Vavaka',
          appUserModelId: 'Darijavan.Vavaka',
          guid: 'a5d8eb2e-c2ad-4d28-aa7a-980061a1a967',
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
    await _init();
    // defaultTargetPlatform is the browser's OS on web, so check web first.
    if (kIsWeb) {
      // e.g. iOS Safari outside a home-screen app: no Notification API.
      if (!WebFlutterLocalNotificationsPlugin.isSupported) return false;
      return await _plugin
              .resolvePlatformSpecificImplementation<
                WebFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    }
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
      // Neither asks before showing notifications.
      TargetPlatform.windows || TargetPlatform.linux => true,
      _ => false,
    };
  }

  @override
  Future<void> schedule(List<Reminder> reminders) async {
    await _init();
    if (kIsWeb) return _tickWhileOpen(reminders);
    switch (defaultTargetPlatform) {
      case TargetPlatform.linux:
        _tickWhileOpen(reminders);
      case TargetPlatform.windows:
        await _scheduleOnWindows(reminders);
      case _:
        await _scheduleRepeating(reminders);
    }
  }

  Future<void> _scheduleRepeating(List<Reminder> reminders) async {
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

  /// One notification per occurrence; ids are index * [_windowsDays] + day.
  Future<void> _scheduleOnWindows(List<Reminder> reminders) async {
    // Also clears shown ones; the plugin can only clear both together.
    await _plugin.cancelAll();
    final now = tz.TZDateTime.now(tz.local);
    for (final (index, reminder) in reminders.indexed) {
      if (!reminder.enabled) continue;
      for (var day = 0; day < _windowsDays; day++) {
        final at = tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day + day,
          reminder.hour,
          reminder.minute,
        );
        if (!at.isAfter(now) || !reminder.ringsOn(at.weekday)) continue;
        await _plugin.zonedSchedule(
          id: index * _windowsDays + day,
          title: _title(reminder),
          body: _body(reminder),
          payload: reminder.prayer?.id,
          scheduledDate: at,
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    }
  }

  /// Checks every 20 seconds, so no minute is missed while awake. A hidden
  /// browser tab runs timers only about once a minute, so each tick covers
  /// every minute since the last one, up to [_catchUp] back: after the
  /// computer sleeps, old reminders don't all ring at once.
  void _tickWhileOpen(List<Reminder> reminders) {
    _ticker?.cancel();
    if (!reminders.any((r) => r.enabled)) return;
    var last = _minuteOf(DateTime.now());
    _ticker = Timer.periodic(const Duration(seconds: 20), (_) {
      final now = _minuteOf(DateTime.now());
      for (final minute in minutesToCheck(last, now)) {
        for (final (index, reminder) in reminders.indexed) {
          if (reminder.enabled &&
              reminder.hour == minute.hour &&
              reminder.minute == minute.minute &&
              reminder.ringsOn(minute.weekday)) {
            _plugin
                .show(
                  id: index,
                  title: _title(reminder),
                  body: _body(reminder),
                  notificationDetails: _details,
                  payload: reminder.prayer?.id,
                )
                .catchError((Object e) => debugPrint('Reminder failed: $e'));
          }
        }
      }
      if (now.isAfter(last)) last = now;
    });
  }

  static const _catchUp = Duration(minutes: 5);

  static DateTime _minuteOf(DateTime t) =>
      DateTime(t.year, t.month, t.day, t.hour, t.minute);

  /// Minutes after [last] up to [now], both whole minutes; at most the
  /// last [_catchUp] of them.
  @visibleForTesting
  static List<DateTime> minutesToCheck(DateTime last, DateTime now) {
    final from = now.subtract(_catchUp);
    var minute = (last.isBefore(from) ? from : last).add(
      const Duration(minutes: 1),
    );
    return [
      for (
        ;
        !minute.isAfter(now);
        minute = minute.add(const Duration(minutes: 1))
      )
        minute,
    ];
  }

  static String _title(Reminder reminder) =>
      reminder.label.isEmpty ? Copy.reminderTitle : reminder.label;
  static String _body(Reminder reminder) =>
      reminder.prayer?.title ?? Copy.reminderBody;

  Future<void> _schedule({
    required int id,
    required Reminder reminder,
    required tz.TZDateTime at,
    required DateTimeComponents repeat,
  }) => _plugin.zonedSchedule(
    id: id,
    title: _title(reminder),
    body: _body(reminder),
    payload: reminder.prayer?.id,
    scheduledDate: at,
    notificationDetails: _details,
    // Inexact delivery avoids the exact-alarm permission on Android 14+.
    androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    matchDateTimeComponents: repeat,
  );
}
