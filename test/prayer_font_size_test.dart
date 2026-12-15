import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/data/bookmark_store.dart';
import 'package:vavaka/data/font_size_store.dart';
import 'package:vavaka/data/prayer_lists.dart';
import 'package:vavaka/data/reader_font.dart';
import 'package:vavaka/data/recent_store.dart';
import 'package:vavaka/screens/prayer_detail_screen.dart';
import 'package:vavaka/theme.dart';
import 'package:vavaka/widgets/reader_font_picker.dart';

import 'fake_prayers.dart';
import 'text_options.dart';

class _MemoryFontSizeStore implements FontSizeStore {
  _MemoryFontSizeStore(this.fontSize);

  double fontSize;
  final loadCompleter = Completer<double>();
  final savedValues = <double>[];
  var _loaded = false;

  @override
  Future<double> loadFontSize() async {
    if (!_loaded) {
      fontSize = await loadCompleter.future;
      _loaded = true;
    }
    return fontSize;
  }

  @override
  Future<void> saveFontSize(double value) async {
    fontSize = value;
    savedValues.add(value);
  }
}

Future<void> _pumpReader(
  WidgetTester tester,
  FontSizeStore fontSizeStore, {
  String prayerId = 'ankizy-01',
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: PrayerDetailScreen(
        repository: fakePrayerRepository(),
        bookmarks: Bookmarks(SharedPreferencesBookmarkStore()),
        recentPrayers: RecentPrayers(SharedPreferencesRecentStore()),
        fontSizeStore: fontSizeStore,
        readerFont: ReaderFontChoice(),
        prayerId: prayerId,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({});
  });

  for (final width in [390.0, 1194.0]) {
    testWidgets('the text options grow out of their button to the middle, '
        'under the app bar, at $width', (tester) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MyApp(
          repository: fakePrayerRepository(),
          initialLocation: width < 720
              ? '/prayers/ankizy-01'
              : '/?prayer=ankizy-01',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip(Copy.increaseTextSize), findsNothing);
      final reader = tester.getRect(find.byType(PrayerDetailScreen));
      final button = tester.getRect(find.byTooltip(Copy.textOptions));
      expect(button.right, closeTo(reader.right - 10, 1));

      await tester.tap(find.byTooltip(Copy.textOptions));
      await tester.pump();
      final panel = find
          .ancestor(
            of: find.byType(ReaderFontPicker),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Material && widget.shape is RoundedRectangleBorder,
            ),
          )
          .last;
      expect(tester.getRect(panel).center, button.center);
      expect(tester.getRect(panel).width, closeTo(button.width, 20));
      await tester.pumpAndSettle();
      final open = tester.getRect(panel);
      expect(open.center.dx, closeTo(reader.center.dx, 1));
      expect(open.top, appBarHeight + 8);
      expect(open.width, 304);
      // The whole prayer dims, but not the app bar or the list pane.
      expect(
        tester.getRect(find.byKey(const ValueKey('text-options-backdrop'))),
        Rect.fromLTRB(reader.left, appBarHeight, reader.right, reader.bottom),
      );

      // Turning the device moves the button, so the panel closes.
      tester.view.physicalSize = Size(width, 700);
      await tester.pumpAndSettle();
      expect(find.byType(ReaderFontPicker), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('tapping Aa while the options close opens no second panel', (
    tester,
  ) async {
    final store = _MemoryFontSizeStore(18);
    store.loadCompleter.complete(store.fontSize);
    await _pumpReader(tester, store);
    await tester.pumpAndSettle();
    final button = tester.getCenter(find.byTooltip(Copy.textOptions));
    await openTextOptions(tester);
    await tester.tapAt(const Offset(5, 300));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 130));
    await tester.tapAt(button);
    await tester.pumpAndSettle();
    expect(find.byType(ReaderFontPicker), findsNothing);
    await openTextOptions(tester);
    expect(find.byType(ReaderFontPicker), findsOneWidget);
  });

  for (final textScale in [1.0, 2.0]) {
    testWidgets('the reader actions are equal circles at ${textScale}x text', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final store = _MemoryFontSizeStore(18);
      store.loadCompleter.complete(store.fontSize);
      await _pumpReader(
        tester,
        store,
        theme: buildVavakaTheme(Brightness.light),
      );
      await tester.pumpAndSettle();
      final sizes = {
        for (final tooltip in [Copy.bookmark, 'Zarao', Copy.textOptions])
          tester.getSize(
            find.descendant(
              of: find.ancestor(
                of: find.byTooltip(tooltip),
                matching: find.byType(IconButton),
              ),
              matching: find.byType(InkWell),
            ),
          ),
      };
      expect(sizes, hasLength(1));
      expect(sizes.single.width, sizes.single.height);
    });
  }

  testWidgets('Aa dims like the icons beside it without a prayer', (
    tester,
  ) async {
    final store = _MemoryFontSizeStore(18);
    store.loadCompleter.complete(store.fontSize);
    await _pumpReader(tester, store, prayerId: 'missing');
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text('Aa')).style!.color,
      IconTheme.of(tester.element(find.byIcon(Icons.ios_share))).color,
    );
    expect(tester.widget<Text>(find.text('Aa')).style!.color!.a, lessThan(1));
  });

  testWidgets('pinching resizes within the limits and saves on release', (
    tester,
  ) async {
    final store = _MemoryFontSizeStore(18);
    store.loadCompleter.complete(store.fontSize);
    await _pumpReader(tester, store, prayerId: longPrayerId);
    await tester.pumpAndSettle();

    final reader = find.byType(ListView);
    final paragraph = find.textContaining(fakeParagraph(longPrayerId, 2));
    double? displayedSize() => tester.widget<Text>(paragraph).style?.fontSize;

    // One finger changes scroll position, never the font size.
    await tester.drag(reader, const Offset(0, -100));
    await tester.pumpAndSettle();
    double scrollOffset() =>
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;
    final offsetBeforePinch = scrollOffset();
    expect(offsetBeforePinch, greaterThan(0));
    expect(displayedSize(), 18.0);
    expect(store.savedValues, isEmpty);

    final center = tester.getCenter(reader);
    final left = await tester.startGesture(center - const Offset(100, 0));
    final right = await tester.startGesture(center + const Offset(100, 0));
    await tester.pump();
    await left.moveBy(const Offset(-2, 0));
    await right.moveBy(const Offset(2, 0));
    await tester.pump();
    expect(displayedSize(), closeTo(18.36, 0.01));
    await left.moveBy(const Offset(-80, -90));
    await right.moveBy(const Offset(80, 90));
    await tester.pump();
    expect(displayedSize(), FontSizeStore.maximumFontSize);
    expect(scrollOffset(), offsetBeforePinch);
    expect(store.savedValues, isEmpty);
    await left.up();
    await right.up();
    await tester.pumpAndSettle();
    expect(store.savedValues, [FontSizeStore.maximumFontSize]);

    final inwardLeft = await tester.startGesture(center - const Offset(100, 0));
    final inwardRight = await tester.startGesture(
      center + const Offset(100, 0),
    );
    await tester.pump();
    await inwardLeft.moveBy(const Offset(80, 0));
    await inwardRight.moveBy(const Offset(-80, 0));
    await tester.pump();
    expect(displayedSize(), FontSizeStore.minimumFontSize);
    await inwardLeft.up();
    await inwardRight.up();
    await tester.pumpAndSettle();
    expect(store.savedValues, [
      FontSizeStore.maximumFontSize,
      FontSizeStore.minimumFontSize,
    ]);

    await openTextOptions(tester);
    await tester.tap(find.byTooltip(Copy.increaseTextSize));
    await tester.pumpAndSettle();
    expect(displayedSize(), 16.0);
    expect(store.fontSize, 16.0);
  });

  testWidgets('waits for the saved size, then persists reader changes', (
    tester,
  ) async {
    final store = _MemoryFontSizeStore(24.0);
    await _pumpReader(tester, store);
    await tester.pumpAndSettle();

    expect(find.textContaining(fakeParagraph('ankizy-01', 2)), findsNothing);
    final optionsButton = find.ancestor(
      of: find.byTooltip(Copy.textOptions),
      matching: find.byType(IconButton),
    );
    expect(tester.widget<IconButton>(optionsButton).onPressed, isNull);
    expect(store.savedValues, isEmpty);

    store.loadCompleter.complete(store.fontSize);
    await tester.pumpAndSettle();

    final paragraph = find.textContaining(fakeParagraph('ankizy-01', 2));
    expect(tester.widget<Text>(paragraph).style?.fontSize, 24.0);

    await openTextOptions(tester);
    await tester.tap(find.byTooltip(Copy.increaseTextSize));
    await tester.pump();
    expect(tester.widget<Text>(paragraph).style?.fontSize, 24.0);
    await tester.pump(const Duration(milliseconds: 60));
    expect(
      tester.widget<Text>(paragraph).style?.fontSize,
      inExclusiveRange(24.0, 26.0),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(paragraph).style?.fontSize, 26.0);
    expect(store.savedValues, [26.0]);

    await tester.pumpWidget(const SizedBox());
    await _pumpReader(tester, store);
    await tester.pumpAndSettle();

    final reopenedParagraph = find.textContaining(
      fakeParagraph('ankizy-01', 2),
    );
    expect(tester.widget<Text>(reopenedParagraph).style?.fontSize, 26.0);
    expect(store.savedValues, [26.0]);

    store.fontSize = 31;
    await tester.pumpWidget(const SizedBox());
    await _pumpReader(tester, store);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(reopenedParagraph).style?.fontSize, 31);
    await openTextOptions(tester);
    await tester.tap(find.byTooltip(Copy.increaseTextSize));
    await tester.pumpAndSettle();
    expect(store.savedValues.last, FontSizeStore.maximumFontSize);
    expect(
      tester.widget<Text>(reopenedParagraph).style?.fontSize,
      FontSizeStore.maximumFontSize,
    );
  });

  testWidgets('reduced motion applies the target size without a transition', (
    tester,
  ) async {
    final store = _MemoryFontSizeStore(22);
    store.loadCompleter.complete(store.fontSize);
    await _pumpReader(tester, store);
    await tester.pumpAndSettle();

    final paragraph = find.textContaining(fakeParagraph('ankizy-01', 2));
    double? displayedSize() => tester.widget<Text>(paragraph).style?.fontSize;
    await openTextOptions(tester);
    await tester.tap(find.byTooltip(Copy.increaseTextSize));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(displayedSize(), inExclusiveRange(22.0, 24.0));

    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pump();
    expect(displayedSize(), 24.0);

    await tester.tap(find.byTooltip(Copy.decreaseTextSize));
    await tester.pump();
    expect(displayedSize(), 22.0);
    expect(store.savedValues, [24.0, 22.0]);
  });

  testWidgets('the font choice restyles the prayer and is kept', (
    tester,
  ) async {
    final store = _MemoryFontSizeStore(18);
    store.loadCompleter.complete(store.fontSize);
    await _pumpReader(tester, store);
    await tester.pumpAndSettle();
    final paragraph = find.textContaining(fakeParagraph('ankizy-01', 2));
    String? family() => tester.widget<Text>(paragraph).style?.fontFamily;
    expect(family(), readingFont);

    await openTextOptions(tester);
    await tester.tap(find.text(ReaderFont.sans.label));
    await tester.pumpAndSettle();
    // Applied behind the panel, which stays open.
    expect(family(), uiFont);
    expect(find.byTooltip(Copy.increaseTextSize), findsOneWidget);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byTooltip(Copy.increaseTextSize), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await _pumpReader(tester, store);
    await tester.pumpAndSettle();
    expect(family(), uiFont);
  });

  testWidgets('an unknown saved font falls back to serif', (tester) async {
    SharedPreferences.setMockInitialValues({ReaderFontChoice.preferenceKey: 3});
    final font = ReaderFontChoice();
    addTearDown(font.dispose);
    await tester.pumpAndSettle();
    expect(font.value, ReaderFont.serif);
  });

  testWidgets('the keyboard opens the text options, uses and closes them', (
    tester,
  ) async {
    final store = _MemoryFontSizeStore(18);
    store.loadCompleter.complete(store.fontSize);
    await _pumpReader(tester, store);
    await tester.pumpAndSettle();
    Focus.of(tester.element(find.text('Aa'))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byTooltip(Copy.increaseTextSize), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(store.savedValues, [16.0]);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byTooltip(Copy.increaseTextSize), findsNothing);
  });

  testWidgets('the text options fit a small phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final store = _MemoryFontSizeStore(18);
    store.loadCompleter.complete(store.fontSize);
    await _pumpReader(tester, store);
    await tester.pumpAndSettle();
    await openTextOptions(tester);
    expect(tester.takeException(), isNull);
    final sans = tester.getRect(find.text(ReaderFont.sans.label));
    expect(sans.right, lessThan(320));
    expect(sans.bottom, lessThan(568));
  });
}
