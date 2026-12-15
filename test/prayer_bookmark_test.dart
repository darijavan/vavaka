import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/data/bookmark_store.dart';
import 'package:vavaka/data/font_size_store.dart';
import 'package:vavaka/data/prayer_lists.dart';
import 'package:vavaka/data/prayer_repository.dart';
import 'package:vavaka/data/reader_font.dart';
import 'package:vavaka/data/recent_store.dart';
import 'package:vavaka/screens/prayer_detail_screen.dart';
import 'package:vavaka/theme.dart';

Future<void> _pumpReader(
  WidgetTester tester, {
  Brightness brightness = Brightness.light,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildVavakaTheme(brightness),
      home: PrayerDetailScreen(
        repository: PrayerRepository(),
        bookmarks: Bookmarks(SharedPreferencesBookmarkStore()),
        recentPrayers: RecentPrayers(SharedPreferencesRecentStore()),
        fontSizeStore: SharedPreferencesFontSizeStore(),
        readerFont: ReaderFontChoice(),
        prayerId: 'ankizy-01',
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('bookmarks and unbookmarks the current prayer', (tester) async {
    await _pumpReader(tester);

    expect(
      tester.widget<Icon>(find.byIcon(Icons.star_border)).color,
      VavakaColors.light.text,
    );
    await tester.tap(find.byTooltip(Copy.bookmark));
    await tester.pumpAndSettle();

    expect(
      await SharedPreferencesBookmarkStore().isBookmarked('ankizy-01'),
      isTrue,
    );
    expect(find.byTooltip(Copy.removeBookmark), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.star)).color,
      VavakaColors.light.text,
    );

    await tester.tap(find.byTooltip(Copy.removeBookmark));
    await tester.pumpAndSettle();

    expect(
      await SharedPreferencesBookmarkStore().isBookmarked('ankizy-01'),
      isFalse,
    );
    expect(find.byTooltip(Copy.bookmark), findsOneWidget);
  });

  testWidgets('loads an existing bookmark when the reader opens', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      SharedPreferencesBookmarkStore.preferenceKey: ['ankizy-01'],
    });
    await _pumpReader(tester, brightness: Brightness.dark);

    expect(find.byTooltip(Copy.removeBookmark), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.star)).color,
      VavakaColors.dark.text,
    );
  });
}
