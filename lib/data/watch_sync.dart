import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'prayer_lists.dart';
import 'reminders.dart';

/// Sends the saved prayers, recent prayers and reminders to the Apple Watch
/// app whenever one changes, through `ios/Runner/WatchSync.swift`. The watch
/// reads them in `ios/VavakaWatch/PhoneSync.swift`. Prayers saved or removed
/// on the watch come back as "setBookmark".
class WatchSync {
  WatchSync(
    this._bookmarks,
    this._recents,
    this._reminders, {
    MethodChannel channel = const MethodChannel('vavaka/watch'),
  }) : _channel = channel {
    for (final list in _lists) {
      list.addListener(_send);
    }
    _channel.setMethodCallHandler(_receive);
    _send();
  }

  final Bookmarks _bookmarks;
  final RecentPrayers _recents;
  final Reminders _reminders;
  final MethodChannel _channel;

  List<Listenable> get _lists => [_bookmarks, _recents, _reminders];

  void _send() {
    final (bookmarks, recents, reminders) = (
      _bookmarks.value,
      _recents.value,
      _reminders.value,
    );
    // Wait until all three have loaded, so the watch never gets empty lists
    // that are only still loading.
    if (bookmarks == null || recents == null || reminders == null) return;
    // A list that failed to load reads as empty: sending it would wipe the
    // watch's copy, so keep that copy until the next launch.
    if (_bookmarks.loadFailed || _recents.loadFailed || _reminders.loadFailed) {
      return;
    }
    _channel
        .invokeMethod<void>('update', {
          'bookmarks': bookmarks.toList()..sort(),
          'recents': recents,
          'reminders': [
            for (final reminder in reminders)
              {
                'hour': reminder.hour,
                'minute': reminder.minute,
                'enabled': reminder.enabled,
                'label': reminder.label,
                if (reminder.prayer case final prayer?) 'prayerId': prayer.id,
                'weekdays': reminder.weekdays,
              },
          ],
        })
        .then<void>(
          (_) {},
          // No watch support (tests, other platforms): nothing to sync.
          onError: (Object _) {},
        );
  }

  /// The watch's edits, applied one at a time: saving reads and writes the
  /// whole list, so two at once could lose one.
  Future<void> _edits = Future.value();

  Future<void> _receive(MethodCall call) {
    if (call.method != 'setBookmark') throw MissingPluginException();
    final edit = _edits.then((_) async {
      // Native sends these only after the first update, so the lists have loaded.
      if (call.arguments case {
        'id': final String id,
        'saved': final bool saved,
      }) {
        await _bookmarks.setBookmarked(id, bookmarked: saved);
      }
    });
    _edits = edit.catchError((Object _) {});
    return edit;
  }

  void dispose() {
    _channel.setMethodCallHandler(null);
    for (final list in _lists) {
      list.removeListener(_send);
    }
  }
}
