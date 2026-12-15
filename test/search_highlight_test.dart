import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/screens/prayer_detail_screen.dart';
import 'package:vavaka/widgets/prayer_row.dart';
import 'package:vavaka/widgets/search_highlight.dart';

import 'fake_prayers.dart';
import 'text_options.dart';
import 'find_highlights.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({});
  });

  List<String> pieces(String text, String query, {int start = 0, int? end}) => [
    for (final span in highlightSpans(
      text,
      searchPattern(query),
      style: const TextStyle(),
      start: start,
      end: end,
    ))
      span.style == null ? span.text! : '[${span.text}]',
  ];

  test('marks every match, whatever the case and the apostrophe', () {
    expect(pieces("Amin'ny, AMIN'NY", 'amin’ny'), [
      "[Amin'ny]",
      ', ',
      "[AMIN'NY]",
    ]);
    expect(pieces('a.b', '.'), ['a', '[.]', 'b']);
    expect(pieces('abc', ''), ['abc']);
  });

  test('accents make no difference, in the query or the text', () {
    const text = 'Ry Andriamanitra ô';
    for (final query in [
      'ry andriamanitra o',
      'RY ANDRIAMANITRA Ô',
      'ry andriamanitra ò',
      'ry andriamanitra o\u0302',
    ]) {
      expect(pieces(text, query), ['[$text]']);
    }
    expect(pieces("Bahá'u'lláh", 'baha’u’llah'), ["[Bahá'u'lláh]"]);
    expect(pieces('Ô Tompo', 'o tompo'), ['[Ô Tompo]']);
    expect(searchPattern('\u0302'), isNull);
  });

  test('a match split between two widgets is marked in both', () {
    expect(pieces('Ry Tompo ô', 'tompo', end: 5), ['Ry ', '[To]']);
    expect(pieces('Ry Tompo ô', 'tompo', start: 5), ['[mpo]', ' ô']);
  });

  test('the excerpt starts at a word shortly before the match', () {
    final text = '${'teny ' * 20}\n\nhazavao ny foko';
    final excerpt = searchExcerpt(text, searchPattern('HAZAVAO'))!;
    expect(excerpt, startsWith('…teny '));
    expect(excerpt, endsWith('teny hazavao ny foko'));
    expect(excerpt.indexOf('hazavao'), lessThan(45));
    expect(searchExcerpt('hazavao', searchPattern('hazavao')), 'hazavao');
    expect(searchExcerpt('hazavao', searchPattern('tsy misy')), isNull);
  });

  final reader = find.byType(PrayerDetailScreen);

  Future<void> search(WidgetTester tester, double width, String query) async {
    tester.view.physicalSize = Size(width, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyApp(repository: fakePrayerRepository(), initialLocation: '/search'),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), query);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  for (final width in [390.0, 1194.0]) {
    testWidgets('a result opens at its highlighted text, which a tap clears, '
        'at $width', (tester) async {
      const query = 'andininy 9 amin’ny vavaka $longPrayerId';
      final match = fakeParagraph(longPrayerId, 9).replaceAll('.', '');
      await search(tester, width, query);
      expect(highlightedTexts(tester, find.byType(PrayerRow)), [match]);

      await tester.tap(find.byType(PrayerRow));
      await tester.pumpAndSettle();
      final scroll = tester
          .state<ScrollableState>(
            find.descendant(of: reader, matching: find.byType(Scrollable)),
          )
          .position;
      expect(scroll.pixels, greaterThan(0));
      var (text, rect) = findHighlights(tester, reader).first;
      expect(match, startsWith(text));
      expect(rect.top, inInclusiveRange(100, 600));

      // Opening the same result again goes back to the match.
      if (width > 720) {
        scroll.jumpTo(0);
        await tester.tap(find.byType(PrayerRow));
        await tester.pumpAndSettle();
        expect(scroll.pixels, greaterThan(0));
        (_, rect) = findHighlights(tester, reader).first;
      }

      final before = scroll.pixels;
      await tester.tapAt(rect.center);
      await tester.pumpAndSettle();
      await tester.tap(find.text(Copy.clearHighlight));
      await tester.pumpAndSettle();
      expect(find.text(Copy.clearHighlight), findsNothing);
      expect(findHighlights(tester, reader), isEmpty);
      expect(scroll.pixels, before);
    });
  }

  testWidgets('a match at the start includes the drop cap', (tester) async {
    await search(tester, 390, 'Andininy 1 amin’ny vavaka maraina-01');
    await tester.tap(find.byType(PrayerRow));
    await tester.pumpAndSettle();
    final texts = highlightedTexts(tester, reader);
    expect(texts, contains('A'));
    expect(texts.first, startsWith('ndininy 1'));
  });

  testWidgets('dismissing the menu keeps the highlight', (tester) async {
    await search(tester, 390, 'Andininy 2 amin’ny vavaka maraina-01');
    await tester.tap(find.byType(PrayerRow));
    await tester.pumpAndSettle();
    await tester.tapAt(findHighlights(tester, reader).first.$2.center);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text(Copy.clearHighlight), findsNothing);
    expect(findHighlights(tester, reader), isNotEmpty);
  });

  testWidgets('resizing the text keeps the match in place', (tester) async {
    await search(tester, 390, 'andininy 9 amin’ny vavaka $longPrayerId');
    await tester.tap(find.byType(PrayerRow));
    await tester.pumpAndSettle();
    double top() => findHighlights(tester, reader).first.$2.top;
    final before = top();

    await openTextOptions(tester);
    for (final button in [
      Copy.increaseTextSize,
      Copy.increaseTextSize,
      Copy.decreaseTextSize,
    ]) {
      await tester.tap(find.byTooltip(button));
      // Every frame of the animation, not only the last.
      for (var frame = 0; frame < 12; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(top(), closeTo(before, 12));
      }
    }

    await tester.tapAt(const Offset(5, 5)); // Closes the options.
    await tester.pumpAndSettle();
    final still = await tester.startGesture(
      const Offset(150, 500),
      pointer: 21,
    );
    final moving = await tester.startGesture(
      const Offset(250, 500),
      pointer: 22,
    );
    await tester.pump();
    for (var step = 0; step < 4; step++) {
      await moving.moveBy(const Offset(10, 0));
      await tester.pump();
      expect(top(), closeTo(before, 12));
    }
    expect(top(), closeTo(before, 12));
    await moving.up();
    await still.up();
    await tester.pumpAndSettle();
    expect(top(), closeTo(before, 12));
  });

  testWidgets('resizing away from the matches does not scroll to them', (
    tester,
  ) async {
    await search(tester, 390, 'andininy 9 amin’ny vavaka $longPrayerId');
    await tester.tap(find.byType(PrayerRow));
    await tester.pumpAndSettle();
    final scroll = tester
        .state<ScrollableState>(
          find.descendant(of: reader, matching: find.byType(Scrollable)),
        )
        .position;
    scroll.jumpTo(100);
    await tester.pumpAndSettle();
    await openTextOptions(tester);
    await tester.tap(find.byTooltip(Copy.increaseTextSize));
    await tester.pumpAndSettle();
    expect(scroll.pixels, 100);
  });

  testWidgets('the keyboard reaches the highlight and clears it', (
    tester,
  ) async {
    await search(tester, 390, 'andininy 9 amin’ny vavaka $longPrayerId');
    await tester.tap(find.byType(PrayerRow));
    await tester.pumpAndSettle();
    final scroll = tester
        .state<ScrollableState>(
          find.descendant(of: reader, matching: find.byType(Scrollable)),
        )
        .position;
    final opened = scroll.pixels;
    scroll.jumpTo(0);
    await tester.pumpAndSettle();

    bool underlined() => tester
        .widgetList<RichText>(
          find.descendant(of: reader, matching: find.byType(RichText)),
        )
        .any(
          (text) => !text.text.visitChildren(
            (span) => span.style?.decoration != TextDecoration.underline,
          ),
        );
    expect(underlined(), isFalse);
    for (var tab = 0; tab < 10 && !underlined(); tab++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
    }
    expect(underlined(), isTrue);
    // The focused match is on screen.
    expect(scroll.pixels, closeTo(opened, 1));

    // The underline follows the focus.
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(underlined(), isFalse);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
    await tester.pumpAndSettle();
    expect(underlined(), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text(Copy.clearHighlight), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text(Copy.clearHighlight), findsNothing);
    expect(findHighlights(tester, reader), isEmpty);
  });

  testWidgets('a pinch that moves in its first and last frames keeps the match '
      'in place', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await search(tester, 390, 'andininy 9 amin’ny vavaka $longPrayerId');
    await tester.tap(find.byType(PrayerRow));
    await tester.pumpAndSettle();
    double top() => findHighlights(tester, reader).first.$2.top;
    final before = top();

    final still = await tester.startGesture(
      const Offset(150, 500),
      pointer: 31,
    );
    final moving = await tester.startGesture(
      const Offset(250, 500),
      pointer: 32,
    );
    await moving.moveBy(const Offset(20, 0));
    await tester.pumpAndSettle();
    expect(top(), closeTo(before, 12));
    await moving.moveBy(const Offset(20, 0));
    await moving.up();
    await still.up();
    await tester.pumpAndSettle();
    expect(top(), closeTo(before, 12));
  });

  testWidgets('resizing keeps a later match in place when another one wraps '
      'around the drop cap', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    // Every paragraph has this phrase, the first one across its opening lines.
    await search(tester, 390, 'amin’ny vavaka $longPrayerId. Vavaka');
    await tester.tap(find.byType(PrayerRow));
    await tester.pumpAndSettle();
    final scroll = tester
        .state<ScrollableState>(
          find.descendant(of: reader, matching: find.byType(Scrollable)),
        )
        .position;
    final ninth = find.textContaining(fakeParagraph(longPrayerId, 9));
    scroll.jumpTo(scroll.pixels + tester.getTopLeft(ninth).dy - 200);
    await tester.pumpAndSettle();
    final paragraphTop = tester.getTopLeft(ninth).dy;
    final pieces = <int>{};
    await openTextOptions(tester);
    for (final button in [
      for (var i = 0; i < 3; i++) Copy.decreaseTextSize,
      for (var i = 0; i < 10; i++) Copy.increaseTextSize,
    ]) {
      await tester.tap(find.byTooltip(button));
      await tester.pumpAndSettle();
      pieces.add(findHighlights(tester, reader).length);
      expect(tester.getTopLeft(ninth).dy, closeTo(paragraphTop, 150));
    }
    // The case under test happened: the split came and went.
    expect(pieces.length, greaterThan(1));
  });

  testWidgets(
    'a prayer that fits on screen still bounces',
    (tester) async {
      await search(tester, 1194, 'andininy 2 amin’ny vavaka maraina-01');
      await tester.tap(find.byType(PrayerRow));
      await tester.pumpAndSettle();
      final scroll = tester
          .state<ScrollableState>(
            find.descendant(of: reader, matching: find.byType(Scrollable)),
          )
          .position;
      expect(scroll.maxScrollExtent, 0);
      final drag = await tester.startGesture(const Offset(800, 300));
      await drag.moveBy(const Offset(0, 60));
      await drag.moveBy(const Offset(0, 60));
      expect(scroll.pixels, lessThan(0));
      await drag.up();
      await tester.pumpAndSettle();
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'a mouse press on the text does not scroll to the match',
    (tester) async {
      await search(tester, 1194, 'andininy 9 amin’ny vavaka $longPrayerId');
      await tester.tap(find.byType(PrayerRow), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      final scroll = tester
          .state<ScrollableState>(
            find.descendant(of: reader, matching: find.byType(Scrollable)),
          )
          .position;
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(800, 400), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(scroll.pixels, 0);
      // Nor do the keys open the menu from there.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text(Copy.clearHighlight), findsNothing);
    },
    variant: TargetPlatformVariant.desktop(),
  );

  testWidgets('a pinch resting on the highlight does not open the menu', (
    tester,
  ) async {
    await search(tester, 390, 'Andininy 2 amin’ny vavaka maraina-01');
    await tester.tap(find.byType(PrayerRow));
    await tester.pumpAndSettle();
    final at = findHighlights(tester, reader).first.$2.center;
    final resting = await tester.startGesture(at, pointer: 11);
    final moving = await tester.startGesture(
      at + const Offset(0, 100),
      pointer: 12,
    );
    await moving.moveBy(const Offset(40, 0));
    await moving.up();
    await resting.up();
    await tester.pumpAndSettle();
    expect(find.text(Copy.clearHighlight), findsNothing);

    await tester.tapAt(findHighlights(tester, reader).first.$2.center);
    await tester.pumpAndSettle();
    expect(find.text(Copy.clearHighlight), findsOneWidget);
  });

  testWidgets('a prayer opened from a list has no leftover highlight', (
    tester,
  ) async {
    await search(tester, 1194, 'Andininy 2 amin’ny vavaka maraina-01');
    await tester.tap(find.byType(PrayerRow));
    await tester.pumpAndSettle();
    expect(findHighlights(tester, reader), isNotEmpty);

    await tester.tap(find.text('Vao haingana'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PrayerRow).first);
    await tester.pumpAndSettle();
    expect(reader, findsOneWidget);
    expect(findHighlights(tester, reader), isEmpty);
  });

  testWidgets(
    'a mouse click on the highlight opens the menu',
    (tester) async {
      await search(tester, 1194, 'Andininy 2 amin’ny vavaka maraina-01');
      await tester.tap(find.byType(PrayerRow));
      await tester.pumpAndSettle();
      await tester.tapAt(
        findHighlights(tester, reader).first.$2.center,
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(find.text(Copy.clearHighlight), findsOneWidget);
    },
    variant: TargetPlatformVariant.desktop(),
  );

  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('highlights meet accessibility guidelines in ${theme.name}', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'theme_mode': theme.name});
      final semantics = tester.ensureSemantics();
      Future<void> check() async {
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
        // Needs a screenshot, which browser tests can't take.
        if (!kIsWeb) {
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        }
      }

      await search(tester, 390, 'amin’ny vavaka maraina-01');
      await check();
      await tester.tap(find.byType(PrayerRow));
      await tester.pumpAndSettle();
      await check();
      // The paragraph is read whole, says what it does, and isn't a link.
      final paragraph = find.semantics.byLabel(
        RegExp('^Andininy 1 amin’ny vavaka maraina-01.*lehibe\\.\$'),
      );
      expect(
        paragraph,
        isSemantics(
          hint: Copy.clearHighlight,
          hasTapAction: true,
          isLink: false,
        ),
      );
      tester.semantics.tap(paragraph);
      await tester.pumpAndSettle();
      expect(findHighlights(tester, reader), isEmpty);
      expect(find.semantics.byHint(Copy.clearHighlight), findsNothing);
      semantics.dispose();
    });
  }
}
