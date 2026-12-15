import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/screens/prayer_detail_screen.dart';
import 'package:vavaka/widgets/prayer_row.dart';
import 'package:vavaka/widgets/search_highlight.dart';

import 'fake_prayers.dart';

/// Every highlighted piece of text on screen, with where it is.
List<(String, Rect)> _highlights(WidgetTester tester, [Finder? within]) {
  final paragraphs = within == null
      ? find.byType(RichText)
      : find.descendant(of: within, matching: find.byType(RichText));
  final found = <(String, Rect)>[];
  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    paragraphs,
  )) {
    var offset = 0;
    paragraph.text.visitChildren((span) {
      if (span is! TextSpan) return true;
      final end = offset + (span.text?.length ?? 0);
      if (span.style?.backgroundColor != null) {
        final boxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: offset, extentOffset: end),
        );
        // None when the row's line limit cuts the match off, since the test
        // font is wide.
        final box = boxes.isEmpty ? Rect.zero : boxes.first.toRect();
        found.add((
          span.text!,
          box.shift(paragraph.localToGlobal(Offset.zero)),
        ));
      }
      offset = end;
      return true;
    });
  }
  return found;
}

List<String> highlightedTexts(WidgetTester tester, [Finder? within]) => [
  for (final (text, _) in _highlights(tester, within)) text,
];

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
      var (text, rect) = _highlights(tester, reader).first;
      expect(match, startsWith(text));
      expect(rect.top, inInclusiveRange(100, 600));

      // Opening the same result again goes back to the match.
      if (width > 720) {
        scroll.jumpTo(0);
        await tester.tap(find.byType(PrayerRow));
        await tester.pumpAndSettle();
        expect(scroll.pixels, greaterThan(0));
        (_, rect) = _highlights(tester, reader).first;
      }

      final before = scroll.pixels;
      await tester.tapAt(rect.center);
      await tester.pumpAndSettle();
      await tester.tap(find.text(Copy.clearHighlight));
      await tester.pumpAndSettle();
      expect(find.text(Copy.clearHighlight), findsNothing);
      expect(_highlights(tester, reader), isEmpty);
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
    await tester.tapAt(_highlights(tester, reader).first.$2.center);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.text(Copy.clearHighlight), findsNothing);
    expect(_highlights(tester, reader), isNotEmpty);
  });

  testWidgets('a prayer opened from a list has no leftover highlight', (
    tester,
  ) async {
    await search(tester, 1194, 'Andininy 2 amin’ny vavaka maraina-01');
    await tester.tap(find.byType(PrayerRow));
    await tester.pumpAndSettle();
    expect(_highlights(tester, reader), isNotEmpty);

    await tester.tap(find.text('Vao haingana'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PrayerRow).first);
    await tester.pumpAndSettle();
    expect(reader, findsOneWidget);
    expect(_highlights(tester, reader), isEmpty);
  });

  testWidgets(
    'a mouse click on the highlight opens the menu',
    (tester) async {
      await search(tester, 1194, 'Andininy 2 amin’ny vavaka maraina-01');
      await tester.tap(find.byType(PrayerRow));
      await tester.pumpAndSettle();
      await tester.tapAt(
        _highlights(tester, reader).first.$2.center,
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
      // As a screen reader does, without a position.
      tester.semantics.tap(
        find.semantics.byLabel(RegExp('^amin’ny vavaka maraina-01')).first,
      );
      await tester.pumpAndSettle();
      await check();
      await tester.tap(find.text(Copy.clearHighlight));
      await tester.pumpAndSettle();
      expect(_highlights(tester, reader), isEmpty);
      semantics.dispose();
    });
  }
}
