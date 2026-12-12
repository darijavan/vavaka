import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/data/bookmark_store.dart';
import 'package:vavaka/data/prayer_lists.dart';
import 'package:vavaka/data/recent_store.dart';
import 'package:vavaka/data/reminders.dart';
import 'package:vavaka/data/watch_sync.dart';

import 'reminders_test.dart' show FakeScheduler;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('vavaka/watch');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late List<Object?> sent;

  setUp(() {
    sent = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'update');
      sent.add(call.arguments);
      return null;
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('sends all three lists once loaded, then on each change', () async {
    SharedPreferences.setMockInitialValues({
      'bookmarked_prayer_ids': ['b', 'a'],
      'recent_prayer_ids': ['r2', 'r1'],
      'daily_reminders': [
        const Reminder(hour: 6, minute: 30, prayer: (id: 'p', title: 'T'))
            .encode(),
      ],
    });
    final bookmarks = Bookmarks(SharedPreferencesBookmarkStore());
    final recents = RecentPrayers(SharedPreferencesRecentStore());
    final reminders = Reminders(
      SharedPreferencesReminderStore(),
      FakeScheduler(),
    );
    final sync = WatchSync(bookmarks, recents, reminders);
    addTearDown(sync.dispose);

    expect(sent, isEmpty, reason: 'nothing until every list has loaded');
    await pumpEventQueue();
    expect(sent, [
      {
        'bookmarks': ['a', 'b'],
        'recents': ['r2', 'r1'],
        'reminders': [
          '{"hour":6,"minute":30,"enabled":true,"prayerId":"p","prayerTitle":"T"}',
        ],
      },
    ]);

    await bookmarks.toggle('c');
    await pumpEventQueue();
    expect((sent.last! as Map)['bookmarks'], ['a', 'b', 'c']);

    sync.dispose();
    await recents.add('r3');
    await pumpEventQueue();
    expect(sent, hasLength(2), reason: 'nothing after dispose');
  });

  test('ignores a platform without the channel', () async {
    messenger.setMockMethodCallHandler(channel, null);
    SharedPreferences.setMockInitialValues({});
    final sync = WatchSync(
      Bookmarks(SharedPreferencesBookmarkStore()),
      RecentPrayers(SharedPreferencesRecentStore()),
      Reminders(SharedPreferencesReminderStore(), FakeScheduler()),
    );
    addTearDown(sync.dispose);
    await pumpEventQueue();
  });
}
