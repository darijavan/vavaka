import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/data/notification_scheduler.dart';
import 'package:vavaka/data/reminders.dart';

class FakeScheduler implements ReminderScheduler {
  FakeScheduler({this.granted = true});

  bool granted;
  List<Reminder>? scheduled;

  @override
  Future<bool> requestPermission() async => granted;

  @override
  Future<void> schedule(List<Reminder> reminders) async =>
      scheduled = reminders;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(
    () => SharedPreferences.setMockInitialValues({
      SharedPreferencesReminderStore.preferenceKey: <String>[],
    }),
  );

  Future<Reminders> loaded(ReminderScheduler scheduler) async {
    final reminders = Reminders(SharedPreferencesReminderStore(), scheduler);
    await pumpEventQueue();
    return reminders;
  }

  test('adds reminders sorted by time, persists and schedules them', () async {
    final scheduler = FakeScheduler();
    final reminders = await loaded(scheduler);

    expect(await reminders.add(21, 0), isTrue);
    expect(await reminders.add(6, 30), isTrue);
    expect(await reminders.add(21, 0), isTrue); // same time is not duplicated

    expect(reminders.value!.map((r) => r.timeLabel), ['06:30', '21:00']);
    expect(scheduler.scheduled, reminders.value);
    expect(
      (await SharedPreferencesReminderStore().loadReminders()),
      reminders.value,
    );
  });

  test(
    'edits a legacy reminder without replacing one at another time',
    () async {
      SharedPreferences.setMockInitialValues({
        SharedPreferencesReminderStore.preferenceKey: ['07:05:0', '09:00:1'],
      });
      final scheduler = FakeScheduler();
      final reminders = await loaded(scheduler);
      final original = reminders.value!.first;
      expect(original.label, isEmpty);

      expect(
        await reminders.edit(original, hour: 9, minute: 0, label: 'Vavaka'),
        isFalse,
      );
      expect(scheduler.scheduled, isNull);
      expect(
        await reminders.edit(
          original,
          hour: 10,
          minute: 30,
          label: '  Vavaka: maraina  ',
        ),
        isTrue,
      );
      expect(reminders.value, [
        const Reminder(hour: 9, minute: 0),
        const Reminder(
          hour: 10,
          minute: 30,
          enabled: false,
          label: 'Vavaka: maraina',
        ),
      ]);
      expect(scheduler.scheduled, reminders.value);
      expect(
        await SharedPreferencesReminderStore().loadReminders(),
        reminders.value,
      );
      final edited = reminders.value!.last;
      expect(
        await reminders.edit(edited, hour: 10, minute: 30, label: '  '),
        isTrue,
      );
      expect(scheduler.scheduled!.last.label, isEmpty);
    },
  );

  test(
    'disabling and removing reschedule; refused permission changes nothing',
    () async {
      final scheduler = FakeScheduler();
      final reminders = await loaded(scheduler);
      await reminders.add(6, 0);
      final morning = reminders.value!.single;

      await reminders.setEnabled(morning, false);
      expect(scheduler.scheduled!.single.enabled, isFalse);

      scheduler.granted = false;
      expect(
        await reminders.setEnabled(reminders.value!.single, true),
        isFalse,
      );
      expect(await reminders.add(7, 0), isFalse);
      expect(reminders.value!.single.enabled, isFalse);

      await reminders.remove(reminders.value!.single);
      expect(reminders.value, isEmpty);
      expect(scheduler.scheduled, isEmpty);
    },
  );

  test('first launch shows the default reminders off until saved', () async {
    SharedPreferences.setMockInitialValues({});
    final reminders = await loaded(FakeScheduler());

    expect(reminders.value, [
      const Reminder(
        hour: 6,
        minute: 0,
        enabled: false,
        label: 'Vavaka ny maraina',
      ),
      const Reminder(
        hour: 20,
        minute: 0,
        enabled: false,
        label: 'Vavaka ny hariva',
      ),
    ]);

    for (final reminder in reminders.value!) {
      await reminders.remove(reminder);
    }
    expect(await SharedPreferencesReminderStore().loadReminders(), isEmpty);
  });

  test('ignores malformed stored values', () async {
    SharedPreferences.setMockInitialValues({
      SharedPreferencesReminderStore.preferenceKey: ['25:00:1', 'x', '07:05:0'],
    });
    final reminders = await loaded(FakeScheduler());

    expect(reminders.value, [
      const Reminder(hour: 7, minute: 5, enabled: false),
    ]);
  });

  test(
    'Android schedules the saved time and label as the notification title',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      const timezone = MethodChannel('flutter_timezone');
      const notifications = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        messenger.setMockMethodCallHandler(timezone, null);
        messenger.setMockMethodCallHandler(notifications, null);
      });
      messenger.setMockMethodCallHandler(timezone, (_) async => 'UTC');
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(notifications, (call) async {
        calls.add(call);
        return call.method == 'initialize' ? true : null;
      });

      await LocalNotificationScheduler().schedule([
        const Reminder(hour: 7, minute: 45, label: 'Vavaka: maraina'),
        const Reminder(hour: 20, minute: 0),
      ]);

      expect(calls.map((call) => call.method), [
        'initialize',
        'cancelAllPendingNotifications',
        'zonedSchedule',
        'zonedSchedule',
      ]);
      expect(calls[2].arguments['title'], 'Vavaka: maraina');
      expect(calls[2].arguments['scheduledDateTime'], endsWith('T07:45:00'));
      expect(calls[3].arguments['title'], Copy.reminderTitle);
    },
  );
}
