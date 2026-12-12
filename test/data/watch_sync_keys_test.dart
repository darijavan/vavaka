import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/data/bookmark_store.dart';
import 'package:vavaka/data/recent_store.dart';
import 'package:vavaka/data/reminders.dart';

/// `ios/Runner/WatchSync.swift` reads these preferences natively, as
/// `flutter.<key>` string arrays in UserDefaults, to send them to the watch.
/// Changing a key or its format here needs the same change there and in
/// `ios/VavakaWatch/PhoneSync.swift`.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the watch sync keys stay string lists under the same names', () async {
    await SharedPreferencesBookmarkStore().setBookmarked('b', bookmarked: true);
    await SharedPreferencesRecentStore().saveRecentIds(['r2', 'r1']);
    await SharedPreferencesReminderStore().saveReminders([
      const Reminder(hour: 6, minute: 30, prayer: (id: 'p', title: 'T')),
    ]);

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getStringList('bookmarked_prayer_ids'), ['b']);
    expect(preferences.getStringList('recent_prayer_ids'), ['r2', 'r1']);
    expect(preferences.getStringList('daily_reminders'), [
      '{"hour":6,"minute":30,"enabled":true,"prayerId":"p","prayerTitle":"T"}',
    ]);
  });
}
