import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/screens/prayer_detail_screen.dart';
import 'package:vavaka/widgets/frosted_surface.dart';
import 'package:vavaka/widgets/vavaka_app_bar.dart';
import 'package:vavaka/widgets/vavaka_tab_bar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    rootBundle.clear();
    SharedPreferences.setMockInitialValues({});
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
    await tester.pumpWidget(const MyApp(initialLocation: '/categories/ankizy'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Tariho aho').first);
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
    expect(find.textContaining('mamirapiratra'), findsOneWidget);
    expect(tester.getRect(reader).size, const Size(390, 844));
    expect(tabBar, findsNothing);
    expect(
      find.descendant(of: reader, matching: find.byType(BackAction)),
      findsOneWidget,
    );
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(reader, findsNothing);
    expect(find.textContaining('Beazo ireto zaza'), findsOneWidget);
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
    await tester.pumpWidget(const MyApp(initialLocation: '/categories/ankizy'));
    await tester.pumpAndSettle();

    expect(tester.getRect(find.byType(VavakaTabBar)).bottom, 390);
    await tester.tap(find.textContaining('Tariho aho').first);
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
    await tester.pumpWidget(const MyApp(initialLocation: '/categories/ankizy'));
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

  testWidgets('a landscape phone shows the reader next to the prayer list', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    tester.view.padding = const FakeViewPadding(right: 32);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MyApp(initialLocation: '/categories/ankizy'));
    await tester.pumpAndSettle();

    expect(find.text('Vavaka Baháʼí'), findsOneWidget);
    final list = tester.getRect(find.text('5 VAVAKA'));
    expect(list.right, lessThanOrEqualTo(384));

    await tester.tap(find.textContaining('Tariho aho').first);
    await tester.pumpAndSettle();
    expect(find.text('Vavaka Baháʼí'), findsNothing);
    expect(find.text('5 VAVAKA'), findsOneWidget);

    await tester.tap(find.text('Tsiahy'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('tablet shows the reader next to the prayer list', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1194, 834);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MyApp(initialLocation: '/categories/ankizy'));
    await tester.pumpAndSettle();

    expect(find.text('Vavaka Baháʼí'), findsOneWidget);
    expect(find.text('5 VAVAKA'), findsOneWidget);

    await tester.tap(find.textContaining('Tariho aho').first);
    await tester.pumpAndSettle();

    // The list stays visible while the detail pane shows the reader.
    expect(find.textContaining('Beazo ireto zaza'), findsOneWidget);
    expect(find.textContaining('mamirapiratra'), findsOneWidget);
    expect(find.text('Sokajy: Ankizy'), findsOneWidget);
    expect(find.text('Vavaka Baháʼí'), findsNothing);
  });

  testWidgets('phone pushes the reader over the list', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MyApp(initialLocation: '/categories/ankizy'));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Tariho aho').first);
    await tester.pumpAndSettle();

    expect(find.textContaining('Beazo ireto zaza'), findsNothing);
    expect(find.textContaining('mamirapiratra'), findsOneWidget);
  });

  testWidgets('settings slider updates an open tablet reader', (tester) async {
    tester.view.physicalSize = const Size(1194, 834);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MyApp(initialLocation: '/categories/ankizy'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Tariho aho').first);
    await tester.pumpAndSettle();

    final paragraph = find.textContaining('mamirapiratra');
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
}
