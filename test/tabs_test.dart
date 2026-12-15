import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/data/bookmark_store.dart';
import 'package:vavaka/data/recent_store.dart';
import 'package:vavaka/data/reminders.dart';
import 'package:vavaka/theme.dart';
import 'package:vavaka/widgets/empty_state.dart';
import 'package:vavaka/widgets/vavaka_app_bar.dart';
import 'package:vavaka/widgets/vavaka_tab_bar.dart';

import 'fake_prayers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Cached asset futures from a previous test never resolve in the next
  // test's fake-async zone.
  setUp(rootBundle.clear);

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  final tabBar = find.byType(VavakaTabBar);
  final blur = find.descendant(
    of: tabBar,
    matching: find.byType(BackdropFilter),
  );
  final highlight = find.descendant(
    of: tabBar,
    matching: find.byType(FractionallySizedBox),
  );
  Finder tabLabel(String label) =>
      find.descendant(of: tabBar, matching: find.text(label));

  testWidgets(
    'phone brand stays centered and navigation icons follow text size',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 720);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(MyApp(repository: fakePrayerRepository()));
      await tester.pumpAndSettle();

      final brand = find.byType(BrandLockup);
      final icons = [
        find.byIcon(Icons.settings_outlined),
        find.byIcon(Icons.search),
        find.byIcon(Icons.schedule),
        find.descendant(of: brand, matching: find.byType(Image)),
      ];
      expect(tester.getCenter(brand).dx, closeTo(160, 0.01));
      final sizes = icons.map((icon) => tester.getSize(icon).width).toList();
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      await tester.pumpAndSettle();

      expect(tester.getCenter(brand).dx, closeTo(160, 0.01));
      for (final (index, icon) in icons.indexed) {
        expect(tester.getSize(icon).width, greaterThan(sizes[index]));
        expect(tester.getSize(icon).width, lessThanOrEqualTo(32));
      }
      expect(
        tester.getRect(icons.first).right,
        lessThan(tester.getRect(brand).left),
      );
      expect(
        tester.getRect(icons[1]).left,
        greaterThan(tester.getRect(brand).right),
      );
    },
  );

  testWidgets('wide screen brand starts at the list pane edge', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MyApp(repository: fakePrayerRepository()));
    await tester.pumpAndSettle();

    final brand = find.byType(BrandLockup);
    final bar = find.ancestor(of: brand, matching: find.byType(AppBar));
    // Like before the phone centering: 16px in, as the theme sets it.
    expect(tester.getRect(brand).left, 16);
    expect(tester.getSize(bar).width, lessThan(1440));
  });

  for (final width in [390.0, 1194.0]) {
    testWidgets('tab bar floats and leaves the last row reachable at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(bottom: 34);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(MyApp(repository: fakePrayerRepository()));
      await tester.pumpAndSettle();

      final pill = find.descendant(
        of: tabBar,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Material &&
              widget.borderRadius == BorderRadius.circular(39),
        ),
      );
      final list = find.byType(ListView);
      expect(tester.widget<BackdropFilter>(blur).enabled, isTrue);
      expect(tester.widget<Material>(pill).color!.a, closeTo(0.90, 0.01));
      expect(
        tester.getRect(list).bottom,
        greaterThan(tester.getRect(pill).bottom),
      );
      expect(tester.getRect(pill).bottom, 844 - 34);

      final scrollable = find.descendant(
        of: list,
        matching: find.byType(Scrollable),
      );
      final position = tester.state<ScrollableState>(scrollable).position;
      final pillRect = tester.getRect(pill);
      await tester.dragFrom(
        Offset(pillRect.left - 2, pillRect.center.dy),
        const Offset(0, -120),
      );
      await tester.pumpAndSettle();
      expect(position.pixels, greaterThan(0));

      final lastCategory = find.text("Vavaka ho an'ny firenena drehetra");
      await tester.scrollUntilVisible(
        lastCategory,
        300,
        scrollable: scrollable,
      );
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

    testWidgets('rows start below the app bar and scroll behind it at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 32);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(MyApp(repository: fakePrayerRepository()));
      await tester.pumpAndSettle();

      final appBar = find.byType(VavakaAppBar);
      final appBarBlur = find.descendant(
        of: appBar,
        matching: find.byType(BackdropFilter),
      );
      expect(tester.widget<BackdropFilter>(appBarBlur).enabled, isTrue);
      final barRect = tester.getRect(appBar);
      final firstCategory = find.text('Andro manelanelana');
      expect(tester.getRect(firstCategory).top, greaterThan(barRect.bottom));
      expect(
        tester.getRect(find.byType(ListView)).top,
        lessThan(barRect.bottom),
      );

      final scrollable = find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      );
      tester.state<ScrollableState>(scrollable).position.jumpTo(24);
      await tester.pumpAndSettle();
      expect(tester.getRect(firstCategory).top, lessThan(barRect.bottom));
      expect(tester.getRect(appBar), barRect);
    });

    testWidgets(
      'tab highlight slides and can reverse mid-animation at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        await tester.pumpWidget(MyApp(repository: fakePrayerRepository()));
        await tester.pumpAndSettle();

        double highlightX() => tester.getCenter(highlight).dx;
        final homeX = tester.getCenter(tabLabel('Vavaka')).dx;
        final remindersX = tester.getCenter(tabLabel('Tsiahy')).dx;
        expect(highlightX(), closeTo(homeX, 0.01));

        await tester.tap(tabLabel('Tsiahy'));
        await tester.pump();
        expect(highlightX(), closeTo(homeX, 0.01));
        await tester.pump(const Duration(milliseconds: 120));
        final halfwayX = highlightX();
        expect(halfwayX, inExclusiveRange(homeX, remindersX));

        await tester.tap(tabLabel('Vavaka'));
        await tester.pump();
        expect(highlightX(), closeTo(halfwayX, 0.01));
        await tester.pumpAndSettle();
        expect(highlightX(), closeTo(homeX, 0.01));

        await openTab(tester, 'Tsiahy');
        expect(highlightX(), closeTo(remindersX, 0.01));
      },
    );
  }

  testWidgets('tab highlight jumps directly when animations are disabled', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MyApp(repository: fakePrayerRepository()));
    await tester.pumpAndSettle();

    await tester.tap(tabLabel('Tiana'));
    await tester.pump();
    expect(
      tester.getCenter(highlight).dx,
      closeTo(tester.getCenter(tabLabel('Tiana')).dx, 0.01),
    );
  });

  testWidgets('high contrast uses a solid tab bar', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(highContrast: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MyApp(repository: fakePrayerRepository()));
    await tester.pumpAndSettle();

    final surface = find
        .descendant(of: blur, matching: find.byType(Material))
        .first;
    expect(tester.widget<BackdropFilter>(blur).enabled, isFalse);
    expect(tester.widget<Material>(surface).color!.a, 1);
  });

  testWidgets('a tab label cut off by a large text size shows in a tooltip', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MyApp(repository: fakePrayerRepository()));
    await tester.pumpAndSettle();
    // The test font's wide glyphs fit "Tiana" only at the default size.
    expect(find.byTooltip('Tiana'), findsNothing);

    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Tiana'), findsOneWidget);

    // Desktop: hovering the tab shows it.
    final icon = find.descendant(
      of: tabBar,
      matching: find.byIcon(Icons.star_border),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(icon));
    await tester.pumpAndSettle();
    expect(find.text('Tiana'), findsNWidgets(2));
    await mouse.removePointer();
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('Tiana'), findsOneWidget);

    // Touch: long-pressing anywhere on the tab shows it.
    await tester.longPress(icon);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Tiana'), findsNWidgets(2));
    await tester.pumpAndSettle(const Duration(seconds: 2));
  });

  testWidgets('tab tooltip follows letter spacing changes', (tester) async {
    Future<void> pumpTabs(double? spacing) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(letterSpacingOverride: spacing),
            child: Center(
              child: SizedBox(
                width: 390,
                child: VavakaTabBar(currentIndex: 0, onSelected: (_) {}),
              ),
            ),
          ),
        ),
      );
    }

    bool isCutOff() => tester
        .renderObject<RenderParagraph>(tabLabel('Tiana'))
        .didExceedMaxLines;

    await pumpTabs(null);
    expect(isCutOff(), isFalse);
    expect(find.byTooltip('Tiana'), findsNothing);

    await pumpTabs(12);
    expect(isCutOff(), isTrue);
    expect(find.byTooltip('Tiana'), findsOneWidget);

    await pumpTabs(null);
    expect(find.byTooltip('Tiana'), findsNothing);
  });

  testWidgets('favorites tab lists bookmarked prayers', (tester) async {
    // The colours checked below are the light theme's; the app follows the
    // device, and a browser test runner reports the host's brightness.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    SharedPreferences.setMockInitialValues({
      SharedPreferencesBookmarkStore.preferenceKey: ['ankizy-01'],
    });
    await tester.pumpWidget(MyApp(repository: fakePrayerRepository()));
    await tester.pumpAndSettle();

    await openTab(tester, 'Tiana');

    expect(find.text('1 VAVAKA VOATAHIRY'), findsOneWidget);
    expect(find.textContaining(fakePrayerTitle('ankizy-01')), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.star)).color,
      VavakaColors.light.text,
    );

    await tester.tap(find.byTooltip(Copy.removeBookmark));
    await tester.pumpAndSettle();

    expect(find.text('0 VAVAKA VOATAHIRY'), findsOneWidget);
    expect(find.text(Copy.favoritesEmpty), findsOneWidget);
    final emptyStar = find.descendant(
      of: find.byType(EmptyState),
      matching: find.byIcon(Icons.star_border),
    );
    expect(tester.widget<Icon>(emptyStar).color, VavakaColors.light.text);
    expect(await SharedPreferencesBookmarkStore().loadBookmarkedIds(), isEmpty);
  });

  testWidgets('recent tab shows prayers opened in the reader', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MyApp(repository: fakePrayerRepository(), initialLocation: '/recent'),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Eto no hisehoan’ny vavaka novakinao farany.'),
      findsOneWidget,
    );

    await tester.pumpWidget(
      MyApp(
        repository: fakePrayerRepository(),
        key: ValueKey('reader'),
        initialLocation: '/prayers/ankizy-01',
      ),
    );
    await tester.pumpAndSettle();
    expect(await SharedPreferencesRecentStore().loadRecentIds(), ['ankizy-01']);

    await tester.pumpWidget(
      MyApp(
        repository: fakePrayerRepository(),
        key: ValueKey('recent'),
        initialLocation: '/recent',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Ankizy · '), findsOneWidget);
  });

  testWidgets('reminders tab shows the designed empty state', (tester) async {
    SharedPreferences.setMockInitialValues({
      SharedPreferencesReminderStore.preferenceKey: <String>[],
    });
    await tester.pumpWidget(MyApp(repository: fakePrayerRepository()));
    await tester.pumpAndSettle();

    await openTab(tester, 'Tsiahy');

    expect(
      find.text('Mametraha fampahatsiahivana mba hivavaka isan’andro.'),
      findsOneWidget,
    );
  });
}
