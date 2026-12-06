import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/data/reminders.dart';
import 'package:vavaka/screens/prayer_detail_screen.dart';

import 'data/reminders_test.dart' show FakeScheduler;

(int, int) pickedTime(WidgetTester tester) {
  final initial = tester
      .widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker))
      .initialDateTime;
  return (initial.hour, initial.minute);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({
      SharedPreferencesReminderStore.preferenceKey: <String>[],
    });
  });

  testWidgets('empty reminders keep the add button reachable in landscape', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(844, 375);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(left: 28, bottom: 24);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MyApp(reminderScheduler: FakeScheduler()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tsiahy'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    final addReminder = find.text(Copy.addReminder);
    await tester.ensureVisible(addReminder);
    await tester.pumpAndSettle();
    await tester.tap(addReminder);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adds, toggles and deletes a daily reminder', (tester) async {
    final scheduler = FakeScheduler();
    await tester.pumpWidget(
      MyApp(initialLocation: '/reminders', reminderScheduler: scheduler),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(Copy.addReminder));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Vavaka maraina');
    await tester.tap(find.text(Copy.saveReminder));
    await tester.pumpAndSettle();

    expect(find.text('06:00'), findsOneWidget);
    expect(find.text('Vavaka maraina'), findsOneWidget);
    expect(find.text(Copy.remindersLabel.toUpperCase()), findsOneWidget);
    expect(scheduler.scheduled!.single.enabled, isTrue);
    expect(scheduler.scheduled!.single.label, 'Vavaka maraina');

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(scheduler.scheduled!.single.enabled, isFalse);

    await tester.tap(find.byTooltip(Copy.deleteReminder));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('06:00'), findsNothing);
    expect(scheduler.scheduled, isEmpty);
  });

  testWidgets('keeps time and label editable after a reminder is created', (
    tester,
  ) async {
    final scheduler = FakeScheduler();
    await tester.pumpWidget(
      MyApp(initialLocation: '/reminders', reminderScheduler: scheduler),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(Copy.addReminder));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Copy.saveReminder));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.edit_outlined), findsNothing);
    await tester.tap(find.text('06:00'));
    await tester.pumpAndSettle();
    expect(pickedTime(tester), (6, 0));
    // One row up on the hour wheel, two on the minute wheel.
    await tester.drag(find.text('06').first, const Offset(0, -32));
    await tester.pumpAndSettle();
    await tester.drag(find.text('00').last, const Offset(0, -64));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Fiomanana');
    await tester.tap(find.text(Copy.saveReminder));
    await tester.pumpAndSettle();

    expect(find.text('06:00'), findsNothing);
    expect(find.text('07:02'), findsOneWidget);
    expect(find.text('Fiomanana'), findsOneWidget);
    expect(scheduler.scheduled!.single.timeLabel, '07:02');
    expect(scheduler.scheduled!.single.label, 'Fiomanana');
  });

  testWidgets('limits a reminder to chosen weekdays', (tester) async {
    final scheduler = FakeScheduler();
    await tester.pumpWidget(
      MyApp(initialLocation: '/reminders', reminderScheduler: scheduler),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(Copy.addReminder));
    await tester.pumpAndSettle();
    // Turn off every day but Monday, then try Monday: the last selected
    // day can't be turned off.
    for (final day in [...Copy.weekdays.skip(1), Copy.weekdays.first]) {
      await tester.ensureVisible(find.text(day));
      await tester.tap(find.text(day));
      await tester.pump();
    }
    await tester.tap(find.text(Copy.saveReminder));
    await tester.pumpAndSettle();

    expect(find.text('Alatsinainy'), findsOneWidget);
    expect(scheduler.scheduled!.single.weekdays, [DateTime.monday]);
    expect(find.text(Copy.daily), findsNothing);
  });

  testWidgets('first launch lists the defaults with the switch first', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MyApp(initialLocation: '/reminders', reminderScheduler: FakeScheduler()),
    );
    await tester.pumpAndSettle();

    expect(find.text(Copy.morningPrayer), findsOneWidget);
    expect(find.text(Copy.eveningPrayer), findsOneWidget);
    expect(
      tester.getCenter(find.byType(Switch).first).dx,
      lessThan(tester.getCenter(find.text('06:00')).dx),
    );

    await tester.tap(find.text(Copy.addReminder));
    await tester.pumpAndSettle();
    expect(pickedTime(tester), (7, 0));
  });

  testWidgets('attaches a prayer that a notification tap opens', (
    tester,
  ) async {
    const title = 'Ry Andriamanitro ô, ry Afoko sy Fahazavako! Ity manomboka…';
    final scheduler = FakeScheduler();
    await tester.pumpWidget(
      MyApp(initialLocation: '/reminders', reminderScheduler: scheduler),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(Copy.addReminder));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(Copy.choosePrayer));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Copy.choosePrayer));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'afoko sy');
    await tester.pumpAndSettle();
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Copy.saveReminder));
    await tester.pumpAndSettle();

    expect(find.text("${Copy.daily} · $title"), findsOneWidget);
    expect(scheduler.scheduled!.single.prayer?.id, 'andro-manelanelana-01');

    scheduler.open!('andro-manelanelana-01');
    await tester.pumpAndSettle();
    expect(find.byType(PrayerDetailScreen), findsOneWidget);
  });

  testWidgets('explains when notification permission is refused', (
    tester,
  ) async {
    await tester.pumpWidget(
      MyApp(
        initialLocation: '/reminders',
        reminderScheduler: FakeScheduler(granted: false),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(Copy.addReminder));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Copy.saveReminder));
    await tester.pumpAndSettle();

    expect(find.text(Copy.permissionDenied), findsOneWidget);
    expect(find.text('06:00'), findsNothing);
  });
}
