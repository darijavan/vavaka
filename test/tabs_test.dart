import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/data/bookmark_store.dart';
import 'package:vavaka/data/recent_store.dart';
import 'package:vavaka/widgets/vavaka_tab_bar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Cached asset futures from a previous test never resolve in the next
  // test's fake-async zone.
  setUp(rootBundle.clear);

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  for (final width in [390.0, 1194.0]) {
    testWidgets('tab bar floats and leaves the last row reachable at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      final tabBar = find.byType(VavakaTabBar);
      final pill = find.descendant(
        of: tabBar,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Material &&
              widget.borderRadius == BorderRadius.circular(39),
        ),
      );
      final list = find.byType(ListView);
      expect(
        tester.getRect(list).bottom,
        greaterThan(tester.getRect(pill).bottom),
      );
      expect(tester.getRect(pill).bottom, 844 - 34);

      final position = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      final pillRect = tester.getRect(pill);
      await tester.dragFrom(
        Offset(pillRect.left - 2, pillRect.center.dy),
        const Offset(0, -120),
      );
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(0));

      final lastCategory = find.text("Vavaka ho an'ny firenena drehetra");
      await tester.scrollUntilVisible(lastCategory, 300);
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();

      final lastRow = find.ancestor(
        of: lastCategory,
        matching: find.byType(InkWell),
      );
      expect(
        tester.getRect(lastRow).bottom,
        lessThan(tester.getRect(pill).top),
      );
      expect(lastCategory.hitTestable(), findsOneWidget);
    });
  }

  testWidgets('favorites tab lists bookmarked prayers', (tester) async {
    SharedPreferences.setMockInitialValues({
      SharedPreferencesBookmarkStore.preferenceKey: ['ankizy-01'],
    });
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    await openTab(tester, 'Tiana');

    expect(find.text('1 VAVAKA VOATAHIRY'), findsOneWidget);
    expect(find.textContaining('Ry Andriamanitro! Tariho aho'), findsOneWidget);

    await tester.tap(find.byTooltip(Copy.removeBookmark));
    await tester.pumpAndSettle();

    expect(find.text('0 VAVAKA VOATAHIRY'), findsOneWidget);
    expect(find.text(Copy.favoritesEmpty), findsOneWidget);
    expect(await SharedPreferencesBookmarkStore().loadBookmarkedIds(), isEmpty);
  });

  testWidgets('recent tab shows prayers opened in the reader', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp(initialLocation: '/recent'));
    await tester.pumpAndSettle();

    expect(
      find.text('Eto no hisehoan’ny vavaka novakinao farany.'),
      findsOneWidget,
    );

    await tester.pumpWidget(
      const MyApp(
        key: ValueKey('reader'),
        initialLocation: '/prayers/ankizy-01',
      ),
    );
    await tester.pumpAndSettle();
    expect(await SharedPreferencesRecentStore().loadRecentIds(), ['ankizy-01']);

    await tester.pumpWidget(
      const MyApp(key: ValueKey('recent'), initialLocation: '/recent'),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Ankizy · '), findsOneWidget);
  });

  testWidgets('reminders tab shows the designed empty state', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    await openTab(tester, 'Tsiahy');

    expect(
      find.text('Mametraha fampahatsiahivana mba hivavaka isan’andro.'),
      findsOneWidget,
    );
  });
}
