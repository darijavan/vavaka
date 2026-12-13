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

  /// Calls [method] on the Dart side, as ios/Runner/WatchSync.swift does.
  Future<void> fromWatch(String method, Object? arguments) async {
    final reply = await messenger.handlePlatformMessage(
      channel.name,
      channel.codec.encodeMethodCall(MethodCall(method, arguments)),
      (_) {},
    );
    expect(reply, isNotNull, reason: 'null means no handler took it');
    channel.codec.decodeEnvelope(reply!); // Throws if Dart reported an error.
  }

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('sends all three lists once loaded, then on each change', () async {
    SharedPreferences.setMockInitialValues({
      'bookmarked_prayer_ids': ['b', 'a'],
      'recent_prayer_ids': ['r2', 'r1'],
      'daily_reminders': [
        const Reminder(
          hour: 6,
          minute: 30,
          prayer: (id: 'p', title: 'T'),
        ).encode(),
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
          {
            'hour': 6,
            'minute': 30,
            'enabled': true,
            'label': '',
            'prayerId': 'p',
            'weekdays': [1, 2, 3, 4, 5, 6, 7],
          },
        ],
      },
    ]);

    await bookmarks.toggle('c');
    await pumpEventQueue();
    expect((sent.last! as Map)['bookmarks'], ['a', 'b', 'c']);

    await reminders.add(20, 0, label: 'Hariva', days: Reminder.dayBit(5));
    await pumpEventQueue();
    expect((sent.last! as Map)['reminders'], [
      isA<Map>(),
      {
        'hour': 20,
        'minute': 0,
        'enabled': true,
        'label': 'Hariva',
        'weekdays': [5],
      },
    ]);

    sync.dispose();
    await recents.add('r3');
    await pumpEventQueue();
    expect(sent, hasLength(3), reason: 'nothing after dispose');
  });

  test('saves and removes prayers from the watch', () async {
    SharedPreferences.setMockInitialValues({
      'bookmarked_prayer_ids': ['a'],
    });
    final bookmarks = Bookmarks(SharedPreferencesBookmarkStore());
    final sync = WatchSync(
      bookmarks,
      RecentPrayers(SharedPreferencesRecentStore()),
      Reminders(SharedPreferencesReminderStore(), FakeScheduler()),
    );
    addTearDown(sync.dispose);
    await pumpEventQueue();

    await fromWatch('setBookmark', {'id': 'b', 'saved': true});
    await fromWatch('setBookmark', {'id': 'a', 'saved': false});
    // Sent twice by the watch: no change, nothing new to send.
    await fromWatch('setBookmark', {'id': 'a', 'saved': false});
    await fromWatch('setBookmark', {'id': 3, 'saved': 'yes'});
    await pumpEventQueue();

    expect(bookmarks.value, {'b'});
    expect(await SharedPreferencesBookmarkStore().loadBookmarkedIds(), {'b'});
    expect(sent.map((s) => (s! as Map)['bookmarks']), [
      ['a'],
      ['a', 'b'],
      ['b'],
    ]);

    // Delivered together when the phone app launches: none may be lost.
    await Future.wait([
      fromWatch('setBookmark', {'id': 'c', 'saved': true}),
      fromWatch('setBookmark', {'id': 'd', 'saved': true}),
      fromWatch('setBookmark', {'id': 'd', 'saved': false}),
      fromWatch('setBookmark', {'id': 'c', 'saved': false}),
      fromWatch('setBookmark', {'id': 'c', 'saved': true}),
    ]);
    await pumpEventQueue();
    expect(bookmarks.value, {'b', 'c'});
    expect(await SharedPreferencesBookmarkStore().loadBookmarkedIds(), {
      'b',
      'c',
    });
  });

  test('sends nothing when a list failed to load', () async {
    SharedPreferences.setMockInitialValues({});
    final bookmarks = Bookmarks(FailingBookmarkStore());
    final sync = WatchSync(
      bookmarks,
      RecentPrayers(SharedPreferencesRecentStore()),
      Reminders(SharedPreferencesReminderStore(), FakeScheduler()),
    );
    addTearDown(sync.dispose);
    await pumpEventQueue();
    expect(bookmarks.value, isEmpty);
    expect(sent, isEmpty, reason: "an empty list would wipe the watch's copy");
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
    // A MissingPluginException escaping here would fail the test.
    await expectLater(pumpEventQueue(), completes);
  });
}

class FailingBookmarkStore implements BookmarkStore {
  @override
  Future<Set<String>> loadBookmarkedIds() async => throw Exception('disk');

  @override
  Future<bool> isBookmarked(String prayerId) async => false;

  @override
  Future<void> setBookmarked(
    String prayerId, {
    required bool bookmarked,
  }) async {}
}
