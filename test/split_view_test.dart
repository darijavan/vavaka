import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/screens/prayer_detail_screen.dart';
import 'package:vavaka/widgets/frosted_surface.dart';
import 'package:vavaka/widgets/split_view.dart';
import 'package:vavaka/widgets/vavaka_app_bar.dart';
import 'package:vavaka/widgets/vavaka_tab_bar.dart';

import 'fake_prayers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('the prayer open beside the list stays in the address', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyApp(
        repository: fakePrayerRepository(),
        initialLocation: '/categories/ankizy',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining(fakePrayerTitle('ankizy-01')).first);
    await tester.pumpAndSettle();

    Uri address() => GoRouter.of(
      tester.element(find.byType(VavakaTabBar)),
    ).routeInformationProvider.value.uri;
    expect(address().toString(), '/categories/ankizy?prayer=ankizy-01');

    // Browsing the list keeps the prayer open, and in the address.
    await tester.tap(find.byType(BackAction).first);
    await tester.pumpAndSettle();
    expect(address().toString(), '/?prayer=ankizy-01');
    expect(find.byType(PrayerDetailScreen), findsOneWidget);

    // Starting at that location reopens it.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MyApp(
        repository: fakePrayerRepository(),
        initialLocation: '/categories/ankizy?prayer=ankizy-01',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining(fakeParagraph('ankizy-01', 2)), findsOneWidget);
  });

  testWidgets('switching tabs keeps the open prayer', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyApp(
        repository: fakePrayerRepository(),
        initialLocation: '/categories/ankizy',
      ),
    );
    await tester.pumpAndSettle();
    final tabBar = find.byType(VavakaTabBar);
    Uri address() =>
        GoRouter.of(tester.element(tabBar)).routeInformationProvider.value.uri;
    Future<void> tapTab(int index) async {
      await tester.tap(
        find.descendant(of: tabBar, matching: find.byType(InkWell)).at(index),
      );
      await tester.pumpAndSettle();
    }

    await tester.tap(find.textContaining(fakePrayerTitle('ankizy-01')).first);
    await tester.pumpAndSettle();
    await tapTab(2);
    await tapTab(0);
    await tester.tap(find.textContaining(fakePrayerTitle('ankizy-02')).first);
    await tester.pumpAndSettle();
    await tapTab(2);
    expect(address().queryParameters['prayer'], 'ankizy-02');
    expect(find.textContaining(fakeParagraph('ankizy-02', 1)), findsOneWidget);
  });

  testWidgets('a vertical hinge separates browsing from the reader', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(696, 800);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(right: 24);
    tester.view.displayFeatures = const [
      DisplayFeature(
        bounds: Rect.fromLTWH(340, 0, 16, 800),
        type: DisplayFeatureType.hinge,
        state: DisplayFeatureState.postureHalfOpened,
      ),
    ];
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyApp(
        repository: fakePrayerRepository(),
        initialLocation: '/categories/ankizy',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining(fakePrayerTitle('ankizy-01')).first);
    await tester.pumpAndSettle();

    final tabBar = find.byType(VavakaTabBar);
    final reader = find.byType(PrayerDetailScreen);
    expect(tester.getRect(tabBar).right, 340);
    expect(tester.getRect(reader).left, 356);
    expect(MediaQuery.paddingOf(tester.element(tabBar)).right, 0);
    expect(MediaQuery.paddingOf(tester.element(reader)).right, 24);

    tester.view.displayFeatures = [];
    tester.view.padding = const FakeViewPadding();
    tester.view.physicalSize = const Size(390, 844);
    await tester.pumpAndSettle();
    expect(find.textContaining(fakeParagraph('ankizy-01', 2)), findsOneWidget);
    expect(tester.getRect(reader).size, const Size(390, 844));
    expect(tabBar, findsNothing);
    expect(
      find.descendant(of: reader, matching: find.byType(BackAction)),
      findsOneWidget,
    );
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(reader, findsNothing);
    expect(find.textContaining(fakePrayerTitle('ankizy-02')), findsOneWidget);
  });

  testWidgets('a horizontal fold keeps browsing and reading above the hinge', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(820, 780);
    tester.view.devicePixelRatio = 1;
    tester.view.displayFeatures = const [
      DisplayFeature(
        bounds: Rect.fromLTWH(0, 390, 820, 0),
        type: DisplayFeatureType.fold,
        state: DisplayFeatureState.postureHalfOpened,
      ),
    ];
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyApp(
        repository: fakePrayerRepository(),
        initialLocation: '/categories/ankizy',
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.getRect(find.byType(VavakaTabBar)).bottom, 390);
    await tester.tap(find.textContaining(fakePrayerTitle('ankizy-01')).first);
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byType(PrayerDetailScreen)).bottom, 390);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a very short landscape window keeps only the outer safe inset', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(844, 340);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(right: 32);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyApp(
        repository: fakePrayerRepository(),
        initialLocation: '/categories/ankizy',
      ),
    );
    await tester.pumpAndSettle();

    final appBar = find.byType(VavakaAppBar);
    expect(tester.getRect(appBar).right, 844);
    final pill = find.descendant(
      of: find.byType(VavakaTabBar),
      matching: find.byType(FrostedSurface),
    );
    expect(tester.getRect(pill).right, 844 - 32 - 10);
    expect(find.text('Vavaka Baháʼí'), findsNothing);
  });

  for (final (height, splits) in [(359.0, false), (360.0, true)]) {
    testWidgets('a ${height}dp-tall landscape window splits: $splits', (
      tester,
    ) async {
      tester.view.physicalSize = Size(844, height);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MyApp(
          repository: fakePrayerRepository(),
          initialLocation: '/categories/ankizy',
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Vavaka Baháʼí'),
        splits ? findsOneWidget : findsNothing,
      );
    });
  }

  for (final side in ['left', 'right']) {
    testWidgets(
      'a landscape phone with a $side cutout shows the reader next to the list',
      (tester) async {
        tester.view.physicalSize = const Size(844, 390);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = side == 'left'
            ? const FakeViewPadding(left: 32)
            : const FakeViewPadding(right: 32);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MyApp(
            repository: fakePrayerRepository(),
            initialLocation: '/categories/ankizy',
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Vavaka Baháʼí'), findsOneWidget);

        await tester.tap(
          find.textContaining(fakePrayerTitle('ankizy-01')).first,
        );
        await tester.pumpAndSettle();

        final tabBar = find.byType(VavakaTabBar);
        final reader = find.byType(PrayerDetailScreen);
        expect(tester.getRect(tabBar).right, 384);
        expect(tester.getRect(reader).left, 384);
        expect(find.text('5 VAVAKA'), findsOneWidget);
        final listPadding = MediaQuery.paddingOf(tester.element(tabBar));
        final readerPadding = MediaQuery.paddingOf(tester.element(reader));
        if (side == 'left') {
          expect(listPadding.left, 32);
          expect(readerPadding.left, 0);
          // List rows start past the cutout plus their usual 16dp margin.
          final row = find.textContaining(fakePrayerTitle('ankizy-01')).first;
          expect(tester.getRect(row).left, greaterThanOrEqualTo(32 + 16));
        } else {
          expect(listPadding.right, 0);
          expect(readerPadding.right, 32);
          // Prayer text ends before the cutout plus the reader's 40dp margin.
          final text = find.textContaining(fakeParagraph('ankizy-01', 2));
          expect(tester.getRect(text).right, lessThanOrEqualTo(844 - 32 - 40));
        }

        await tester.tap(find.text('Tsiahy'));
        await tester.pumpAndSettle();
        expect(find.text(Copy.addReminder), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('tablet shows the reader next to the prayer list', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1194, 834);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MyApp(
        repository: fakePrayerRepository(),
        initialLocation: '/categories/ankizy',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Vavaka Baháʼí'), findsOneWidget);
    // Without a Material ancestor the welcome text gets the yellow
    // double-underline fallback style.
    final welcomeStyle = tester
        .widget<RichText>(
          find.descendant(
            of: find.text('Vavaka Baháʼí'),
            matching: find.byType(RichText),
          ),
        )
        .text
        .style;
    expect(welcomeStyle?.decoration, TextDecoration.none);
    expect(find.text('5 VAVAKA'), findsOneWidget);

    await tester.tap(find.textContaining(fakePrayerTitle('ankizy-01')).first);
    await tester.pumpAndSettle();

    // The list stays visible while the detail pane shows the reader.
    expect(find.textContaining(fakePrayerTitle('ankizy-02')), findsOneWidget);
    expect(find.textContaining(fakeParagraph('ankizy-01', 2)), findsOneWidget);
    expect(find.text('Sokajy: Ankizy'), findsOneWidget);
    expect(find.text('Vavaka Baháʼí'), findsNothing);
  });

  testWidgets('phone pushes the reader over the list', (tester) async {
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

    await tester.tap(find.textContaining(fakePrayerTitle('ankizy-01')).first);
    await tester.pumpAndSettle();

    expect(find.textContaining(fakePrayerTitle('ankizy-02')), findsNothing);
    expect(find.textContaining(fakeParagraph('ankizy-01', 2)), findsOneWidget);
  });

  testWidgets('settings slider updates an open tablet reader', (tester) async {
    tester.view.physicalSize = const Size(1194, 834);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MyApp(
        repository: fakePrayerRepository(),
        initialLocation: '/categories/ankizy',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining(fakePrayerTitle('ankizy-01')).first);
    await tester.pumpAndSettle();

    final paragraph = find.textContaining(fakeParagraph('ankizy-01', 2));
    expect(tester.widget<Text>(paragraph).style?.fontSize, 18);

    await tester.tap(find.byIcon(Icons.menu_book_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(Copy.settings));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Slider), const Offset(100, 0));
    await tester.pumpAndSettle();

    final size = tester.widget<Slider>(find.byType(Slider)).value;
    expect(size, isNot(18));
    expect(tester.widget<Text>(paragraph).style?.fontSize, size);
  });

  group('desktop resize handle', () {
    final handle = find.byKey(const ValueKey('split-view-resize-handle'));
    final tabBar = find.byType(VavakaTabBar);

    Future<void> pumpDesktop(
      WidgetTester tester, {
      TargetPlatform platform = TargetPlatform.macOS,
      Map<String, Object> preferences = const {},
    }) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues(preferences);
      // Loaded before the app starts, as main() does.
      final width = await loadMasterPaneWidth();
      await tester.pumpWidget(
        MyApp(
          repository: fakePrayerRepository(),
          initialMasterPaneWidth: width,
        ),
      );
    }

    testWidgets('drags, remembers and resets the list pane width', (
      tester,
    ) async {
      await pumpDesktop(tester);
      await tester.pumpAndSettle();
      expect(tester.getRect(tabBar).right, 432);

      await tester.drag(handle, const Offset(100, 0));
      await tester.pumpAndSettle();
      expect(tester.getRect(tabBar).right, 532);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getDouble(masterPaneWidthKey), 532);

      // The reader keeps at least half the window.
      await tester.drag(handle, const Offset(1000, 0));
      await tester.pumpAndSettle();
      expect(tester.getRect(tabBar).right, 720);

      await tester.tap(handle);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(tester.getRect(tabBar).right, 432);
      expect(preferences.getDouble(masterPaneWidthKey), isNull);
      // Reset before the end-of-test check, which runs before tear-downs.
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('restores a saved width at launch', (tester) async {
      await pumpDesktop(tester, preferences: {masterPaneWidthKey: 500.0});
      // Already in place on the first frame: no jump.
      expect(tester.getRect(tabBar).right, 500);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('is not offered on an iPad', (tester) async {
      await pumpDesktop(tester, platform: TargetPlatform.iOS);
      await tester.pumpAndSettle();
      expect(handle, findsNothing);
      debugDefaultTargetPlatformOverride = null;
    });
  });

  testWidgets('the master pane back button lines up with the prayer titles', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyApp(
        repository: fakePrayerRepository(),
        initialLocation: '/categories/ankizy',
      ),
    );
    await tester.pumpAndSettle();

    final chevron = tester.getRect(find.byIcon(Icons.chevron_left));
    final title = tester.getRect(
      find.textContaining(fakePrayerTitle('ankizy-01')).first,
    );
    // The chevron glyph's stroke starts 8px into its 24px box.
    expect(chevron.left + 8, title.left);
  });
}
