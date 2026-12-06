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
  });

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
        return Reminder(
          hour: hour,
          minute: minute,
          enabled: json['enabled'] as bool,
          label: json['label'] as String? ?? '',
          prayer: prayerId == null
              ? null
              : (id: prayerId, title: json['prayerTitle'] as String? ?? ''),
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
  });

  int get _minutesOfDay => hour * 60 + minute;

  Reminder copyWith({bool? enabled}) => Reminder(
    hour: hour,
    minute: minute,
    enabled: enabled ?? this.enabled,
    label: label,
    prayer: prayer,
  );

  @override
  bool operator ==(Object other) =>
      other is Reminder &&
      other.hour == hour &&
      other.minute == minute &&
      other.enabled == enabled &&
      other.label == label &&
      other.prayer == prayer;

  @override
  int get hashCode => Object.hash(hour, minute, enabled, label, prayer);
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

/// Delivers daily notifications for the enabled reminders.
abstract class ReminderScheduler {
  /// Asks the OS for permission to notify; false when refused.
  Future<bool> requestPermission();

  /// Replaces every scheduled notification with [reminders].
  Future<void> schedule(List<Reminder> reminders);

  /// Calls [open] with the prayer of a tapped notification, including the
  /// one that launched the app.
  void onOpenPrayer(void Function(String prayerId) open);
}

/// Daily reminders, sorted by time, shared with the Tsiahy screen.
class Reminders extends ValueNotifier<List<Reminder>?> {
  Reminders(this._store, this._scheduler) : super(null) {
    _pendingUpdate = _store.loadReminders().then<void>(
      (reminders) => value = List.unmodifiable(_sorted(reminders)),
      onError: (Object _) => value = const [],
    );
  }

  final ReminderStore _store;
  final ReminderScheduler _scheduler;
  late Future<void> _pendingUpdate;

  /// Returns false when notification permission was refused.
  Future<bool> add(
    int hour,
    int minute, {
    String label = '',
    ReminderPrayer? prayer,
  }) async {
    if (!await _scheduler.requestPermission()) return false;
    return _update(
      (reminders) => [
        ...reminders.where((r) => r.hour != hour || r.minute != minute),
        Reminder(
          hour: hour,
          minute: minute,
          label: label.trim(),
          prayer: prayer,
        ),
      ],
    );
  }

  /// Returns false if another reminder already uses the requested time.
  Future<bool> edit(
    Reminder reminder, {
    required int hour,
    required int minute,
    required String label,
    required ReminderPrayer? prayer,
  }) => _update((reminders) {
    final index = reminders.indexWhere(
      (r) => r._minutesOfDay == reminder._minutesOfDay,
    );
    final collision = reminders.indexWhere(
      (r) => r.hour == hour && r.minute == minute,
    );
    if (index == -1 || (collision != -1 && collision != index)) return null;
    return [
      for (final (i, r) in reminders.indexed)
        i == index
            ? Reminder(
                hour: hour,
                minute: minute,
                enabled: r.enabled,
                label: label.trim(),
                prayer: prayer,
              )
            : r,
    ];
  });

  /// Returns false when enabling needed a permission that was refused.
  Future<bool> setEnabled(Reminder reminder, bool enabled) async {
    if (enabled && !await _scheduler.requestPermission()) return false;
    return _update(
      (reminders) => [
        for (final r in reminders)
          r._minutesOfDay == reminder._minutesOfDay
              ? r.copyWith(enabled: enabled)
              : r,
      ],
    );
  }

  Future<void> remove(Reminder reminder) async {
    await _update(
      (reminders) => [
        ...reminders.where((r) => r._minutesOfDay != reminder._minutesOfDay),
      ],
    );
  }

  Future<bool> _update(List<Reminder>? Function(List<Reminder>) change) {
    final update = _pendingUpdate.then((_) async {
      final previous = value ?? const <Reminder>[];
      final reminders = change(previous);
      if (reminders == null) return false;
      final sorted = List<Reminder>.unmodifiable(_sorted(reminders));
      try {
        await _scheduler.schedule(sorted);
        await _store.saveReminders(sorted);
      } catch (_) {
        await _scheduler.schedule(previous).onError((_, _) {});
        rethrow;
      }
      value = sorted;
      return true;
    });
    // Queue edits so an earlier reschedule cannot overwrite a newer one.
    _pendingUpdate = update.then<void>((_) {}, onError: (Object _) {});
    return update;
  }

  static List<Reminder> _sorted(List<Reminder> reminders) =>
      [...reminders]..sort((a, b) => a._minutesOfDay - b._minutesOfDay);
}
