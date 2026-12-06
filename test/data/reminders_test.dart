import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/data/notification_scheduler.dart';
import 'package:vavaka/data/prayer_repository.dart';
import 'package:vavaka/data/reminders.dart';

class FakeScheduler implements ReminderScheduler {
  FakeScheduler({this.granted = true});

  bool granted;
  List<Reminder>? scheduled;
  void Function(String prayerId)? open;

  @override
  void onOpenPrayer(void Function(String prayerId) open) => this.open = open;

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
        await reminders.edit(
          original,
          hour: 9,
          minute: 0,
          label: 'Vavaka',
          prayer: null,
        ),
        isFalse,
      );
      expect(scheduler.scheduled, isNull);
      expect(
        await reminders.edit(
          original,
          hour: 10,
          minute: 30,
          label: '  Vavaka: maraina  ',
          prayer: null,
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
        await reminders.edit(
          edited,
          hour: 10,
          minute: 30,
          label: '  ',
          prayer: null,
        ),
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

    expect(reminders.value!.map((r) => (r.timeLabel, r.label, r.enabled)), [
      ('06:00', 'Vavaka ny maraina', false),
      ('20:00', 'Vavaka ny hariva', false),
    ]);
    // Each default opens the first prayer of the matching category.
    final repository = PrayerRepository();
    for (final (reminder, category) in [
      (reminders.value![0], 'maraina'),
      (reminders.value![1], 'hariva'),
    ]) {
      final first = (await repository.findCategoryBySlug(category)).prayers[0];
      expect(reminder.prayer, (id: first.id, title: first.title));
    }

    for (final reminder in reminders.value!) {
      await reminders.remove(reminder);
    }
    expect(await SharedPreferencesReminderStore().loadReminders(), isEmpty);
  });

  test('stores the attached prayer and can detach it', () async {
    final reminders = await loaded(FakeScheduler());
    const prayer = (id: 'andro-manelanelana-01', title: 'Ry Andriamanitro ô');

    await reminders.add(7, 0, label: 'Vavaka: maraina', prayer: prayer);
    final stored = await SharedPreferencesReminderStore().loadReminders();
    expect(stored.single.prayer, prayer);
    expect(stored.single.label, 'Vavaka: maraina');

    await reminders.setEnabled(stored.single, false);
    expect(reminders.value!.single.prayer, prayer);

    await reminders.edit(
      reminders.value!.single,
      hour: 7,
      minute: 0,
      label: 'Vavaka: maraina',
      prayer: null,
    );
    expect(reminders.value!.single.prayer, isNull);
  });

  test('ignores malformed stored values', () async {
    SharedPreferences.setMockInitialValues({
      SharedPreferencesReminderStore.preferenceKey: [
        '25:00:1',
        'x',
        '{"hour":24,"minute":0,"enabled":true}',
        '{"hour":"7"}',
        '07:05:0',
      ],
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
        const Reminder(
          hour: 7,
          minute: 45,
          label: 'Vavaka: maraina',
          prayer: (id: 'andro-manelanelana-01', title: 'Ry Andriamanitro ô'),
        ),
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
      expect(calls[2].arguments['payload'], 'andro-manelanelana-01');
      expect(calls[2].arguments['body'], 'Ry Andriamanitro ô');
      expect(calls[3].arguments['title'], Copy.reminderTitle);
      expect(calls[3].arguments['body'], Copy.reminderBody);
      expect(calls[3].arguments['payload'], isEmpty);
    },
  );
}
