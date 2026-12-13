import 'package:flutter/foundation.dart';

import 'bookmark_store.dart';
import 'recent_store.dart';

/// Bookmarked prayer ids shared by every screen showing a star.
/// `null` until the store has loaded.
class Bookmarks extends ValueNotifier<Set<String>?> {
  Bookmarks(this._store) : super(null) {
    _store.loadBookmarkedIds().then<void>(
      (ids) => value = Set.unmodifiable(ids),
      onError: (Object _) {
        loadFailed = true;
        value = const {};
      },
    );
  }

  final BookmarkStore _store;

  /// Whether the saved ids could not be read, so [value] is not the real list.
  bool loadFailed = false;

  bool contains(String prayerId) => value?.contains(prayerId) ?? false;

  /// Changes are saved one at a time: the store reads and writes the whole
  /// list, so two at once (a tap here, an edit from the watch) could lose one.
  Future<void> _saving = Future.value();

  Future<void> _queue(Future<void> Function() change) {
    final done = _saving.then((_) => change());
    _saving = done.catchError((Object _) {});
    return done;
  }

  /// Flips the star as it is shown now, even if a change is still saving.
  Future<void> toggle(String prayerId) =>
      setBookmarked(prayerId, bookmarked: !contains(prayerId));

  Future<void> setBookmarked(String prayerId, {required bool bookmarked}) =>
      _queue(() => _set(prayerId, bookmarked: bookmarked));

  /// Persists first so a failed save leaves the visible state untouched.
  Future<void> _set(String prayerId, {required bool bookmarked}) async {
    if (contains(prayerId) == bookmarked) return;
    await _store.setBookmarked(prayerId, bookmarked: bookmarked);
    final ids = {...?value};
    bookmarked ? ids.add(prayerId) : ids.remove(prayerId);
    value = Set.unmodifiable(ids);
  }
}

/// Recently opened prayer ids, most recent first.
class RecentPrayers extends ValueNotifier<List<String>?> {
  RecentPrayers(this._store) : super(null) {
    _loaded = _store.loadRecentIds().then<void>(
      (ids) => value = List.unmodifiable(ids),
      onError: (Object _) {
        loadFailed = true;
        value = const <String>[];
      },
    );
  }

  final RecentStore _store;

  /// Whether the saved ids could not be read, so [value] is not the real list.
  bool loadFailed = false;
  late final Future<void> _loaded;

  Future<void> add(String prayerId) async {
    await _loaded;
    final ids = [
      prayerId,
      ...value!.where((id) => id != prayerId),
    ].take(RecentStore.maximumLength).toList(growable: false);
    value = ids;
    await _store.saveRecentIds(ids);
  }
}
