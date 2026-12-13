import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../copy.dart';

/// The prayer a reminder opens; the title is kept so rows and notifications
/// can show it without loading the prayer data.
typedef ReminderPrayer = ({String id, String title});

@immutable
class Reminder {
  const Reminder({
    required this.hour,
    required this.minute,
    this.enabled = true,
    this.label = '',
    this.prayer,
    this.days = everyDay,
  });

  /// [days] bit for each weekday, Monday ([DateTime.monday]) first.
  static int dayBit(int weekday) => 1 << (weekday - 1);
  static const everyDay = 0x7F;

  /// Parses the JSON written by [encode], or the older `HH:MM:1` with an
  /// optional label after the third colon.
  static Reminder? decode(String value) {
    if (value.startsWith('{')) {
      try {
        final json = jsonDecode(value) as Map<String, dynamic>;
        final hour = json['hour'] as int;
        final minute = json['minute'] as int;
        if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
        final prayerId = json['prayerId'] as String?;
        var days = everyDay;
        if (json['days'] case final List<dynamic> weekdays) {
          days = 0;
          for (final weekday in weekdays.cast<int>()) {
            if (weekday < 1 || weekday > 7) return null;
            days |= dayBit(weekday);
          }
          if (days == 0) return null;
        }
        return Reminder(
          hour: hour,
          minute: minute,
          enabled: json['enabled'] as bool,
          label: json['label'] as String? ?? '',
          prayer: prayerId == null
              ? null
              : (id: prayerId, title: json['prayerTitle'] as String? ?? ''),
          days: days,
        );
      } catch (_) {
        return null;
      }
    }
    final parts = value.split(':');
    if (parts.length < 3) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || hour < 0 || hour > 23) return null;
    if (minute == null || minute < 0 || minute > 59) return null;
    return Reminder(
      hour: hour,
      minute: minute,
      enabled: parts[2] == '1',
      label: parts.skip(3).join(':'),
    );
  }

  final int hour;
  final int minute;
  final bool enabled;
  final String label;
  final ReminderPrayer? prayer;

  /// Bit mask of the weekdays it rings on; see [dayBit].
  final int days;

  /// Whether it rings on [weekday], a [DateTime.weekday] value.
  bool ringsOn(int weekday) => days & dayBit(weekday) != 0;

  /// Weekdays it rings on, Monday first, as [DateTime.weekday] values.
  List<int> get weekdays => [
    for (var weekday = 1; weekday <= 7; weekday++)
      if (days & dayBit(weekday) != 0) weekday,
  ];

  String get timeLabel =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  String encode() => jsonEncode({
    'hour': hour,
    'minute': minute,
    'enabled': enabled,
    if (label.isNotEmpty) 'label': label,
    if (prayer case final prayer?) ...{
      'prayerId': prayer.id,
      'prayerTitle': prayer.title,
    },
    if (days != everyDay) 'days': weekdays,
  });

  int get _minutesOfDay => hour * 60 + minute;

  /// Time and days identify a reminder: clashing ones can't be saved, so no
  /// two reminders share both.
  bool _sameAs(Reminder other) =>
      _minutesOfDay == other._minutesOfDay && days == other.days;

  Reminder copyWith({bool? enabled}) => Reminder(
    hour: hour,
    minute: minute,
    enabled: enabled ?? this.enabled,
    label: label,
    prayer: prayer,
    days: days,
  );

  @override
  bool operator ==(Object other) =>
      other is Reminder &&
      other.hour == hour &&
      other.minute == minute &&
      other.enabled == enabled &&
      other.label == label &&
      other.prayer == prayer &&
      other.days == days;

  @override
  int get hashCode => Object.hash(hour, minute, enabled, label, prayer, days);
}

abstract class ReminderStore {
  Future<List<Reminder>> loadReminders();

  Future<void> saveReminders(List<Reminder> reminders);
}

class SharedPreferencesReminderStore implements ReminderStore {
  static const preferenceKey = 'daily_reminders';

  /// Shown until the user first saves; off, so nothing asks for permission
  /// until a switch is turned on.
  /// Each opens the first prayer of its category (Maraina, Hariva).
  static const defaults = [
    Reminder(
      hour: 6,
      minute: 0,
      enabled: false,
      label: Copy.morningPrayer,
      prayer: (
        id: 'maraina-01',
        title: 'Nifoha aho anio maraina, nohon\'ny Fahasoavanao, ry…',
      ),
    ),
    Reminder(
      hour: 20,
      minute: 0,
      enabled: false,
      label: Copy.eveningPrayer,
      prayer: (
        id: 'hariva-01',
        title: 'Ry Andriamanitro ô, Mpampianatro, Anton\'ny faniriako! Ity…',
      ),
    ),
  ];

  @override
  Future<List<Reminder>> loadReminders() async {
    final preferences = await SharedPreferences.getInstance();
    final stored = preferences.getStringList(preferenceKey);
    if (stored == null) return defaults;
    return [for (final value in stored) ?Reminder.decode(value)];
  }

  @override
  Future<void> saveReminders(List<Reminder> reminders) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(preferenceKey, [
      for (final reminder in reminders) reminder.encode(),
    ]);
  }
}

/// Delivers the notifications for the enabled reminders.
abstract class ReminderScheduler {
  /// Asks the OS for permission to notify; false when refused.
  Future<bool> requestPermission();

  /// Replaces every scheduled notification with [reminders].
  Future<void> schedule(List<Reminder> reminders);

  /// Calls [open] with the prayer of a tapped notification, including the
  /// one that launched the app.
  void onOpenPrayer(void Function(String prayerId) open);
}

/// Outcome of a change that schedules notifications.
enum ReminderResult { saved, permissionDenied, timeInUse, tooMany }

/// Prayer reminders, sorted by time, shared with the Tsiahy screen.
class Reminders extends ValueNotifier<List<Reminder>?> {
  Reminders(this._store, this._scheduler) : super(null) {
    _pendingUpdate = _store.loadReminders().then<void>(
      (reminders) => value = List.unmodifiable(_sorted(reminders)),
      onError: (Object _) {
        loadFailed = true;
        value = const [];
      },
    );
  }

  /// Whether the saved reminders could not be read, so [value] is not the
  /// real list.
  bool loadFailed = false;

  /// iOS keeps at most 64 pending notifications; the cap applies everywhere
  /// so reminders behave the same on every device.
  static const maxNotifications = 64;

  final ReminderStore _store;
  final ReminderScheduler _scheduler;
  late Future<void> _pendingUpdate;

  /// Whether a reminder other than [except] rings at this time on one of
  /// [days]. Reminders at the same time on different days don't clash.
  bool clashes(int hour, int minute, int days, {Reminder? except}) =>
      (value ?? const <Reminder>[]).any(
        (r) => _clash(r, hour, minute, days, except),
      );

  static bool _clash(
    Reminder r,
    int hour,
    int minute,
    int days,
    Reminder? except,
  ) =>
      r.hour == hour &&
      r.minute == minute &&
      r.days & days != 0 &&
      (except == null || !r._sameAs(except));

  Future<ReminderResult> add(
    int hour,
    int minute, {
    String label = '',
    ReminderPrayer? prayer,
    int days = Reminder.everyDay,
  }) async {
    if (!await _scheduler.requestPermission()) {
      return ReminderResult.permissionDenied;
    }
    return _update((reminders) {
      if (reminders.any((r) => _clash(r, hour, minute, days, null))) {
        return null;
      }
      return [
        ...reminders,
        Reminder(
          hour: hour,
          minute: minute,
          label: label.trim(),
          prayer: prayer,
          days: days,
        ),
      ];
    });
  }

  Future<ReminderResult> edit(
    Reminder reminder, {
    required int hour,
    required int minute,
    required String label,
    required ReminderPrayer? prayer,
    required int days,
  }) => _update((reminders) {
    final index = reminders.indexWhere((r) => r._sameAs(reminder));
    if (index == -1 ||
        reminders.any((r) => _clash(r, hour, minute, days, reminder))) {
      return null;
    }
    return [
      for (final (i, r) in reminders.indexed)
        i == index
            ? Reminder(
                hour: hour,
                minute: minute,
                enabled: r.enabled,
                label: label.trim(),
                prayer: prayer,
                days: days,
              )
            : r,
    ];
  });

  Future<ReminderResult> setEnabled(Reminder reminder, bool enabled) async {
    if (enabled && !await _scheduler.requestPermission()) {
      return ReminderResult.permissionDenied;
    }
    return _update(
      (reminders) => [
        for (final r in reminders)
          r._sameAs(reminder) ? r.copyWith(enabled: enabled) : r,
      ],
    );
  }

  Future<void> remove(Reminder reminder) async {
    await _update(
      (reminders) => [...reminders.where((r) => !r._sameAs(reminder))],
    );
  }

  /// Schedules the saved reminders again, for platforms that only schedule
  /// a limited time ahead or only while the app runs.
  Future<void> reschedule() {
    final update = _pendingUpdate.then(
      (_) => _scheduler.schedule(value ?? const []),
    );
    _pendingUpdate = update.then<void>((_) {}, onError: (Object _) {});
    return update;
  }

  /// [change] returns null when the new time clashes with another reminder.
  Future<ReminderResult> _update(
    List<Reminder>? Function(List<Reminder>) change,
  ) {
    final update = _pendingUpdate.then((_) async {
      final previous = value ?? const <Reminder>[];
      final reminders = change(previous);
      if (reminders == null) return ReminderResult.timeInUse;
      if (notificationCount(reminders) > maxNotifications &&
          notificationCount(reminders) > notificationCount(previous)) {
        return ReminderResult.tooMany;
      }
      final sorted = List<Reminder>.unmodifiable(_sorted(reminders));
      try {
        await _scheduler.schedule(sorted);
        await _store.saveReminders(sorted);
      } catch (_) {
        await _scheduler.schedule(previous).onError((_, _) {});
        rethrow;
      }
      value = sorted;
      return ReminderResult.saved;
    });
    // Queue edits so an earlier reschedule cannot overwrite a newer one.
    _pendingUpdate = update.then<void>((_) {}, onError: (Object _) {});
    return update;
  }

  /// Pending notifications [reminders] need: one per daily reminder, one per
  /// chosen weekday otherwise.
  static int notificationCount(List<Reminder> reminders) => reminders
      .where((r) => r.enabled)
      .fold(
        0,
        (sum, r) => sum + (r.days == Reminder.everyDay ? 1 : r.weekdays.length),
      );

  static List<Reminder> _sorted(List<Reminder> reminders) =>
      [...reminders]..sort(
        (a, b) => a._minutesOfDay != b._minutesOfDay
            ? a._minutesOfDay - b._minutesOfDay
            // Same time: by first weekday, so Monday ones come first.
            : a.weekdays.first != b.weekdays.first
            ? a.weekdays.first - b.weekdays.first
            : a.days - b.days,
      );
}
