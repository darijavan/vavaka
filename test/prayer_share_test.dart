import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/data/bookmark_store.dart';
import 'package:vavaka/data/font_size_store.dart';
import 'package:vavaka/data/prayer_lists.dart';
import 'package:vavaka/data/models/prayer.dart';
import 'package:vavaka/data/prayer_repository.dart';
import 'package:vavaka/data/prayer_sharer.dart';
import 'package:vavaka/data/reader_font.dart';
import 'package:vavaka/data/recent_store.dart';
import 'package:vavaka/screens/prayer_detail_screen.dart';
import 'package:vavaka/theme.dart';

class _RecordingPrayerSharer implements PrayerSharer {
  String? text;

  @override
  Future<void> share(String text) async => this.text = text;
}

class _ControllablePrayerSharer implements PrayerSharer {
  final calls = <Completer<void>>[];

  @override
  Future<void> share(String text) {
    final call = Completer<void>();
    calls.add(call);
    return call.future;
  }
}

class _ShareRepository extends PrayerRepository {
  _ShareRepository({this.dropCap = true});

  static const opening =
      'Vavaka fitsapana. Vavaka fitsapana. '
      'Vavaka fitsapana. Vavaka fitsapana. Vavaka fitsapana. '
      'Vavaka fitsapana. Vavaka fitsapana.';

  final bool dropCap;

  @override
  Future<Prayer?> findPrayerById(String id) => Future.value(
    Prayer(
      id: id,
      title: 'Vavaka fitsapana',
      category: 'fitsapana',
      author: "'Abdu'l-Bahá",
      dropCap: dropCap,
      content: PrayerContent(
        schema: 'dast',
        paragraphs: [opening, 'Hazavao ny foko.'],
      ),
    ),
  );
}

Future<void> _tapShare(WidgetTester tester) async {
  await tester.tap(find.byTooltip(Copy.moreOptions));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Zarao'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({});
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'reader menu uses the ${brightness.name} palette below the button',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildVavakaTheme(brightness),
            home: PrayerDetailScreen(
              repository: _ShareRepository(),
              bookmarks: Bookmarks(SharedPreferencesBookmarkStore()),
              recentPrayers: RecentPrayers(SharedPreferencesRecentStore()),
              fontSizeStore: SharedPreferencesFontSizeStore(),
              readerFont: ReaderFontChoice(),
              prayerSharer: _RecordingPrayerSharer(),
              prayerId: 'share-test',
            ),
          ),
        );
        await tester.pumpAndSettle();

        final trigger = find.ancestor(
          of: find.byTooltip(Copy.moreOptions),
          matching: find.byType(PopupMenuButton<void>),
        );
        final colors = VavakaColors.of(tester.element(trigger));
        final buttonBottom = tester.getRect(trigger).bottom;
        await tester.tap(trigger);
        await tester.pumpAndSettle();

        final menu = find
            .ancestor(
              of: find.byType(PopupMenuItem<void>),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Material &&
                    widget.shape is RoundedRectangleBorder,
              ),
            )
            .first;
        expect(tester.widget<Material>(menu).color, colors.surface);
        expect(tester.getRect(menu).top, greaterThanOrEqualTo(buttonBottom));
        expect(tester.getSize(menu).height, kMinInteractiveDimension);
        expect(
          tester.widget<Text>(find.text('Zarao')).style?.fontFamily,
          uiFont,
        );
      },
    );
  }

  testWidgets('shares the loaded prayer title, author, and all paragraphs', (
    tester,
  ) async {
    final sharer = _RecordingPrayerSharer();
    final repository = _ShareRepository();
    final prayer = await repository.findPrayerById('share-test');

    await tester.pumpWidget(
      MaterialApp(
        home: PrayerDetailScreen(
          repository: repository,
          bookmarks: Bookmarks(SharedPreferencesBookmarkStore()),
          recentPrayers: RecentPrayers(SharedPreferencesRecentStore()),
          fontSizeStore: SharedPreferencesFontSizeStore(),
          readerFont: ReaderFontChoice(),
          prayerSharer: sharer,
          prayerId: 'share-test',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _tapShare(tester);

    expect(
      sharer.text,
      [prayer!.title, prayer.author, ...prayer.paragraphs].join('\n\n'),
    );
  });

  testWidgets(
    'copies a selection and preserves paragraph breaks in Select all',
    (tester) async {
      String? copiedText;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: PrayerDetailScreen(
            repository: _ShareRepository(),
            bookmarks: Bookmarks(SharedPreferencesBookmarkStore()),
            recentPrayers: RecentPrayers(SharedPreferencesRecentStore()),
            fontSizeStore: SharedPreferencesFontSizeStore(),
            readerFont: ReaderFontChoice(),
            prayerId: 'share-test',
          ),
        ),
      );
      await tester.pumpAndSettle();

      final firstLines = find.textContaining('Vavaka fitsapana.').first;
      final cap = find.text('V');
      final opening = tester.widget<Text>(firstLines);
      final remaining = find.text(
        _ShareRepository.opening.substring(
          opening.textSpan!.toPlainText().length,
        ),
      );
      expect(
        tester.widget<Text>(cap).style!.fontSize,
        opening.style!.fontSize! * 3.6,
      );
      expect(
        tester.widget<Text>(cap).style!.color,
        VavakaColors.of(tester.element(cap)).accent,
      );
      expect(
        tester.getTopLeft(firstLines).dx,
        greaterThan(tester.getTopLeft(cap).dx),
      );
      expect(tester.getTopLeft(remaining).dx, tester.getTopLeft(cap).dx);
      // Two indented lines beside the cap, not one (web once split early).
      expect(
        tester.getSize(firstLines).height,
        greaterThan(1.5 * tester.getSize(find.text('Hazavao ny foko.')).height),
      );
      expect(
        tester.getTopLeft(remaining).dy,
        tester.getBottomLeft(firstLines).dy,
      );

      final localizations = MaterialLocalizations.of(
        tester.element(firstLines),
      );
      final firstWord = tester.getTopLeft(firstLines) + const Offset(20, 15);
      final copy = find.text(localizations.copyButtonLabel);

      await tester.longPressAt(firstWord);
      await tester.pumpAndSettle();
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(copiedText, 'Vavaka');

      await tester.longPressAt(firstWord);
      await tester.pumpAndSettle();
      await tester.tap(find.text(localizations.selectAllButtonLabel));
      await tester.pumpAndSettle();
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(
        copiedText,
        "${_ShareRepository.opening}\n\nHazavao ny foko.\n\n— 'Abdu'l-Bahá",
      );
    },
  );

  testWidgets('a prayer can opt out of the drop cap', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PrayerDetailScreen(
          repository: _ShareRepository(dropCap: false),
          bookmarks: Bookmarks(SharedPreferencesBookmarkStore()),
          recentPrayers: RecentPrayers(SharedPreferencesRecentStore()),
          fontSizeStore: SharedPreferencesFontSizeStore(),
          readerFont: ReaderFontChoice(),
          prayerId: 'share-test',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('V'), findsNothing);
    expect(find.text(_ShareRepository.opening), findsOneWidget);
  });

  testWidgets('recovers from a share failure and allows a successful retry', (
    tester,
  ) async {
    final sharer = _ControllablePrayerSharer();
    final repository = _ShareRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: PrayerDetailScreen(
          repository: repository,
          bookmarks: Bookmarks(SharedPreferencesBookmarkStore()),
          recentPrayers: RecentPrayers(SharedPreferencesRecentStore()),
          fontSizeStore: SharedPreferencesFontSizeStore(),
          readerFont: ReaderFontChoice(),
          prayerSharer: sharer,
          prayerId: 'ankizy-01',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _tapShare(tester);
    expect(sharer.calls, hasLength(1));

    // While the first share is pending, the menu entry is disabled.
    await tester.tap(find.byTooltip(Copy.moreOptions));
    await tester.pumpAndSettle();
    final shareItem = find.ancestor(
      of: find.text('Zarao'),
      matching: find.byType(PopupMenuItem<void>),
    );
    expect(tester.widget<PopupMenuItem<void>>(shareItem).enabled, isFalse);
    await tester.tap(find.text('Zarao'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(sharer.calls, hasLength(1));
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();

    sharer.calls.single.completeError(Exception('share failed'));
    await tester.pumpAndSettle();

    expect(find.text(Copy.shareFailed), findsOneWidget);

    await _tapShare(tester);
    expect(sharer.calls, hasLength(2));

    sharer.calls.last.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
