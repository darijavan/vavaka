import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/data/bookmark_store.dart';
import 'package:vavaka/data/models/prayer.dart';
import 'package:vavaka/data/models/prayer_category.dart';
import 'package:vavaka/data/prayer_lists.dart';
import 'package:vavaka/data/prayer_repository.dart';
import 'package:vavaka/screens/category_detail_screen.dart';
import 'package:vavaka/screens/category_list_screen.dart';
import 'package:vavaka/widgets/vavaka_app_bar.dart';

import 'fake_prayers.dart';
import 'text_options.dart';
import 'find_highlights.dart';

class _MissingCategoryRepository extends PrayerRepository {
  @override
  Future<PrayerCategory> findCategoryBySlug(String slug) {
    return Future.error(FormatException('Unknown prayer category: $slug'));
  }
}

class _RetryingCategoryRepository extends PrayerRepository {
  var attempts = 0;

  @override
  Future<List<PrayerCategory>> loadCategories() {
    attempts++;
    if (attempts == 1) {
      return Future.error(const FormatException('Temporary asset failure'));
    }

    return Future.value([
      PrayerCategory(slug: 'retry', name: 'Loaded categories', prayers: []),
    ]);
  }
}

class _SearchRepository extends PrayerRepository {
  final prayers = [
    Prayer(
      id: 'search-result',
      title: 'Vavaka maraina',
      category: 'isanandro',
      author: "'Abdu'l-Bahá VAVAKA",
      content: PrayerContent(
        schema: 'dast',
        paragraphs: ['Hazavao ny foko amin’ny vavaka sy ny fahazavanao.'],
      ),
    ),
  ];

  @override
  Future<List<PrayerCategory>> loadCategories() => Future.value([
    PrayerCategory(slug: 'isanandro', name: 'Isanandro', prayers: prayers),
  ]);
}

Future<void> pumpUntil(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) {
      return;
    }
  }
  fail('Timed out waiting for $finder');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('navigates from category list to prayer detail', (tester) async {
    await tester.pumpWidget(MyApp(repository: fakePrayerRepository()));
    await pumpUntil(tester, find.text('Ankizy'));

    expect(find.text('Vavaka'), findsWidgets);
    expect(find.text('Andro manelanelana'), findsOneWidget);
    expect(find.text('Ankizy'), findsOneWidget);

    await tester.tap(find.text('Ankizy'));
    final prayerTile = find.textContaining(fakePrayerTitle('ankizy-01'));
    await pumpUntil(tester, prayerTile);

    expect(find.text('Ankizy'), findsWidgets);
    expect(prayerTile, findsOneWidget);
    expect(find.textContaining('$fakeAuthor · 60 teny'), findsWidgets);

    await tester.tap(prayerTile);
    await pumpUntil(tester, find.textContaining(fakeParagraph('ankizy-01', 2)));
    await tester.pumpAndSettle();

    expect(find.textContaining(fakePrayerTitle('ankizy-01')), findsWidgets);
    expect(find.text('— $fakeAuthor'), findsOneWidget);
    expect(find.textContaining(fakeParagraph('ankizy-01', 2)), findsOneWidget);

    final paragraph = find.textContaining(fakeParagraph('ankizy-01', 2));
    Text paragraphText() => tester.widget<Text>(paragraph);

    expect(paragraphText().style?.fontSize, 18);
    final increaseButton = find.byTooltip(Copy.increaseTextSize);
    await openTextOptions(tester);
    await tester.tap(increaseButton);
    await tester.pumpAndSettle();
    expect(paragraphText().style?.fontSize, 20);
  });

  testWidgets('a pushed reader puts its path in the address bar', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp(initialLocation: '/categories/ankizy'));
    await tester.pumpAndSettle();

    final router = GoRouter.of(
      tester.element(find.byType(CategoryDetailScreen)),
    );
    router.push('/prayers/ankizy-01');
    await tester.pumpAndSettle();

    expect(
      router.routeInformationProvider.value.uri.path,
      '/prayers/ankizy-01',
    );
  });

  testWidgets('back navigation accepts taps outside the chevron', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp(initialLocation: '/categories/ankizy'));
    await tester.pumpAndSettle();

    final back = find.byType(BackAction);
    final target = tester.getRect(back);
    expect(target.width, greaterThanOrEqualTo(kMinInteractiveDimension));
    expect(target.height, greaterThanOrEqualTo(kMinInteractiveDimension));

    final chevron = find.descendant(
      of: back,
      matching: find.byIcon(Icons.chevron_left),
    );
    final tapPosition = target.topRight + const Offset(-4, 4);
    expect(tester.getRect(chevron).contains(tapPosition), isFalse);
    await tester.tapAt(tapPosition);
    await tester.pumpAndSettle();

    expect(find.byType(CategoryListScreen), findsOneWidget);
    expect(find.byType(BackAction), findsNothing);
  });

  testWidgets('only the home page shows the logo', (tester) async {
    for (final (page, title) in [
      ('/', null),
      ('/categories/ankizy', 'Ankizy'),
      ('/search', Copy.searchPrayers),
      ('/settings', Copy.settings),
      ('/settings/privacy', Copy.privacyPolicy),
      ('/favorites', 'Tiana'),
      ('/recent', 'Vao haingana'),
      ('/reminders', 'Tsiahy'),
      ('/prayers/ankizy-01', 'Ankizy'),
    ]) {
      await tester.pumpWidget(
        MyApp(
          key: ValueKey(page),
          repository: fakePrayerRepository(),
          initialLocation: page,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byType(BrandLockup),
        title == null ? findsOneWidget : findsNothing,
        reason: page,
      );
      if (title == null) continue;
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text(title)),
        findsOneWidget,
        reason: page,
      );
    }
  });

  testWidgets('a category name starts beside the back arrow, as the heading', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyApp(
        repository: fakePrayerRepository(),
        initialLocation: '/categories/ankizy',
      ),
    );
    await tester.pumpAndSettle();

    final name = find.text('Ankizy');
    final chevron = tester.getRect(find.byIcon(Icons.chevron_left));
    expect(tester.getRect(name).left, chevron.right + 4);
    expect(
      tester.getSemantics(name),
      isSemantics(label: 'Ankizy', isHeader: true, namesRoute: true),
    );
    semantics.dispose();
  });

  testWidgets('back chevron and labels have balanced horizontal padding', (
    tester,
  ) async {
    const chevron = Icons.chevron_left;
    for (final label in [null, 'Ankizy', "Vavaka ho an'ny firenena drehetra"]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: VavakaAppBar(
              title: BackAction(label: label, onPressed: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final target = tester.getRect(find.byType(BackAction));
      final icon = tester.getRect(find.byIcon(chevron));
      final content = label == null
          ? icon
          : icon.expandToInclude(tester.getRect(find.text(label)));
      expect(target.height, greaterThanOrEqualTo(kMinInteractiveDimension));
      expect(icon.center.dy, target.center.dy);
      expect(content.left - target.left, 12);
      expect(target.right - content.right, 12);
    }
  });

  testWidgets('search opens the keyboard once the page transition is over', (
    tester,
  ) async {
    await tester.pumpWidget(MyApp(repository: _SearchRepository()));
    await pumpUntil(tester, find.byTooltip(Copy.searchPrayers));
    await tester.tap(find.byTooltip(Copy.searchPrayers));
    while (find.byType(TextField).evaluate().isEmpty) {
      await tester.pump();
    }
    final page = ModalRoute.of(tester.element(find.byType(TextField)))!;
    var frames = 0;
    while (!page.animation!.isCompleted) {
      expect(tester.testTextInput.isVisible, isFalse);
      await tester.pump(const Duration(milliseconds: 16));
      frames++;
    }
    expect(frames, greaterThan(5));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
  }, skip: kIsWeb); // Browsers may only open it right after the tap.

  testWidgets('search does not open the keyboard over a prayer opened '
      'meanwhile', (tester) async {
    await tester.pumpWidget(MyApp(repository: _SearchRepository()));
    await pumpUntil(tester, find.byTooltip(Copy.searchPrayers));
    await tester.tap(find.byTooltip(Copy.searchPrayers));
    while (find.byType(TextField).evaluate().isEmpty) {
      await tester.pump();
    }
    GoRouter.of(
      tester.element(find.byType(TextField)),
    ).push('/prayers/search-result').ignore();
    await tester.pumpAndSettle();
    expect(find.textContaining('Hazavao ny foko'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
  }, skip: kIsWeb);

  testWidgets(
    'desktop search takes typing during the transition',
    (tester) async {
      await tester.pumpWidget(MyApp(repository: _SearchRepository()));
      await pumpUntil(tester, find.byTooltip(Copy.searchPrayers));
      await tester.tap(find.byTooltip(Copy.searchPrayers));
      while (find.byType(TextField).evaluate().isEmpty) {
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 16));
      final field = tester.element(find.byType(TextField));
      expect(ModalRoute.of(field)!.animation!.isCompleted, isFalse);
      expect(tester.testTextInput.isVisible, isTrue);
    },
    variant: TargetPlatformVariant.desktop(),
  );

  testWidgets('search reached by its address opens the keyboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      MyApp(repository: _SearchRepository(), initialLocation: '/search'),
    );
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('debounces search and highlights matches case-insensitively', (
    tester,
  ) async {
    await tester.pumpWidget(MyApp(repository: _SearchRepository()));
    await tester.tap(find.byTooltip(Copy.searchPrayers));
    await pumpUntil(tester, find.text(Copy.searchPrompt));

    await tester.enterText(find.byType(TextField), 'vAvAkA');
    await tester.pump();
    expect(find.text('Vavaka maraina'), findsNothing);

    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Vavaka maraina'), findsOneWidget);

    expect(highlightedTexts(tester), ['Vavaka', 'VAVAKA']);
    expect(find.text('VALINY 1'), findsOneWidget);

    await tester.tap(find.text('Vavaka maraina'));
    await pumpUntil(tester, find.textContaining('Hazavao ny foko'));

    expect(find.textContaining('Hazavao ny foko'), findsOneWidget);
  });

  testWidgets('retries category loading after an error', (tester) async {
    final repository = _RetryingCategoryRepository();

    await tester.pumpWidget(
      MaterialApp(home: CategoryListScreen(repository: repository)),
    );
    await pumpUntil(tester, find.textContaining('Temporary asset failure'));

    await tester.tap(find.text(Copy.retry));
    await pumpUntil(tester, find.text('Loaded categories'));

    expect(repository.attempts, 2);
    expect(find.text('Loaded categories'), findsOneWidget);
  });

  testWidgets('shows an error for an unknown category', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: CategoryDetailScreen(
          repository: _MissingCategoryRepository(),
          bookmarks: Bookmarks(SharedPreferencesBookmarkStore()),
          slug: 'does-not-exist',
        ),
      ),
    );
    await pumpUntil(
      tester,
      find.textContaining('Unknown prayer category: does-not-exist'),
    );

    expect(
      find.textContaining('Unknown prayer category: does-not-exist'),
      findsOneWidget,
    );
  });
}
