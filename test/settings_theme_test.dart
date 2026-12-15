import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/data/theme_mode_store.dart';
import 'package:vavaka/theme.dart';

class _MemoryThemeModeStore implements ThemeModeStore {
  _MemoryThemeModeStore(this.themeMode);

  ThemeMode themeMode;

  @override
  Future<ThemeMode> loadThemeMode() async => themeMode;

  @override
  Future<void> saveThemeMode(ThemeMode value) async => themeMode = value;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'Vita appears on long press and hover, and tapping closes Settings',
    (tester) async {
      await tester.pumpWidget(
        MyApp(themeModeStore: _MemoryThemeModeStore(ThemeMode.system)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(Copy.settings));
      await tester.pumpAndSettle();

      final done = find.byTooltip('Vita');
      expect(
        find.descendant(of: done, matching: find.byIcon(Icons.check)),
        findsOneWidget,
      );
      expect(find.text('Vita'), findsNothing);
      await tester.longPress(done);
      await tester.pumpAndSettle();
      expect(find.text('Vita'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Vita'), findsNothing);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(done));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Vita'), findsOneWidget);
      await mouse.moveTo(Offset.zero);
      await tester.pumpAndSettle();

      await tester.tap(done);
      await tester.pumpAndSettle();
      expect(done, findsNothing);
      expect(find.byTooltip(Copy.settings), findsOneWidget);
    },
  );

  testWidgets('Settings choice changes and persists the app theme mode', (
    tester,
  ) async {
    final store = _MemoryThemeModeStore(ThemeMode.light);
    await tester.pumpWidget(MyApp(themeModeStore: store));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip(Copy.settings));
    await tester.pumpAndSettle();

    ThemeMode appThemeMode() =>
        tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode!;
    expect(appThemeMode(), ThemeMode.light);
    bool selected(String label) =>
        tester.getSemantics(find.text(label)).flagsCollection.isSelected ==
        Tristate.isTrue;
    expect(selected('Mazava'), isTrue);
    expect(selected('Maizina'), isFalse);

    await tester.tap(find.byIcon(Icons.dark_mode_outlined));
    await tester.pumpAndSettle();
    expect(selected('Maizina'), isTrue);
    expect(selected('Mazava'), isFalse);
    expect(store.themeMode, ThemeMode.dark);
    expect(appThemeMode(), ThemeMode.dark);
    expect(
      Theme.of(tester.element(find.text('Maizina'))).brightness,
      Brightness.dark,
    );

    await tester.tap(find.text('Araka ny fitaovana'));
    await tester.pumpAndSettle();
    expect(selected('Araka ny fitaovana'), isTrue);
    expect(store.themeMode, ThemeMode.system);
    expect(appThemeMode(), ThemeMode.system);
  });

  testWidgets('cards fade together with the page background', (tester) async {
    // A phone: the wide list pane gives its pages the card color.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MyApp(
        themeModeStore: _MemoryThemeModeStore(ThemeMode.light),
        initialThemeMode: ThemeMode.light,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(Copy.settings));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maizina'));
    await tester.pump();

    // A quarter of the way through, and again at three quarters.
    for (final t in [0.25, 0.75]) {
      await tester.pump(kThemeAnimationDuration ~/ (t == 0.25 ? 4 : 2));
      final context = tester.element(find.text('Dikan-teny'));
      final card = tester.widget<Material>(
        find
            .ancestor(
              of: find.byType(ListTile),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(
        Theme.of(context).scaffoldBackgroundColor,
        isSameColorAs(
          Color.lerp(
            VavakaColors.light.background,
            VavakaColors.dark.background,
            t,
          )!,
        ),
      );
      expect(
        card.color,
        isSameColorAs(
          Color.lerp(VavakaColors.light.surface, VavakaColors.dark.surface, t)!,
        ),
      );
    }
    await tester.pumpAndSettle();
  });

  testWidgets('the selected theme highlight eases to the tapped option', (
    tester,
  ) async {
    // System and light look the same here, so only the highlight moves.
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(
      MyApp(themeModeStore: _MemoryThemeModeStore(ThemeMode.system)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(Copy.settings));
    await tester.pumpAndSettle();

    Color highlight(String label) =>
        (tester
                    .widget<Ink>(
                      find.ancestor(
                        of: find.text(label),
                        matching: find.byType(Ink),
                      ),
                    )
                    .decoration!
                as BoxDecoration)
            .color!;
    const colors = VavakaColors.light;

    expect(highlight('Mazava'), isSameColorAs(colors.surfaceRaised));
    await tester.tap(find.text('Mazava'));
    await tester.pump();
    await tester.pump(kThemeAnimationDuration ~/ 2);
    final halfway = Color.lerp(colors.surfaceRaised, colors.accentText, 0.5)!;
    expect(highlight('Mazava'), isSameColorAs(halfway));
    expect(highlight('Araka ny fitaovana'), isSameColorAs(halfway));
    await tester.pumpAndSettle();
    expect(highlight('Mazava'), isSameColorAs(colors.accentText));
    expect(
      highlight('Araka ny fitaovana'),
      isSameColorAs(colors.surfaceRaised),
    );

    // With animations turned off, it moves at once.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Araka ny fitaovana'));
    await tester.pump();
    await tester.pump();
    expect(highlight('Araka ny fitaovana'), isSameColorAs(colors.accentText));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'theme options stay in one row with large text on a narrow phone',
    (tester) async {
      await tester.pumpWidget(
        MyApp(themeModeStore: _MemoryThemeModeStore(ThemeMode.system)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(Copy.settings));
      await tester.pumpAndSettle();

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 700);
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();

      final buttons = [
        for (final icon in [
          Icons.smartphone_outlined,
          Icons.light_mode_outlined,
          Icons.dark_mode_outlined,
        ])
          tester.getRect(
            find
                .ancestor(of: find.byIcon(icon), matching: find.byType(InkWell))
                .first,
          ),
      ];
      expect(buttons[0].right, lessThanOrEqualTo(buttons[1].left));
      expect(buttons[1].right, lessThanOrEqualTo(buttons[2].left));
      for (final button in buttons) {
        expect(button.top, buttons.first.top);
        expect(button.height, greaterThanOrEqualTo(48));
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('system mode follows the device brightness', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(
      MyApp(themeModeStore: _MemoryThemeModeStore(ThemeMode.system)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(Copy.settings));
    await tester.pumpAndSettle();

    final label = find.text('Araka ny fitaovana');
    expect(Theme.of(tester.element(label)).brightness, Brightness.dark);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(label)).brightness, Brightness.light);
  });

  testWidgets('the first frame uses the initial theme mode', (tester) async {
    final store = _MemoryThemeModeStore(ThemeMode.dark);
    await tester.pumpWidget(
      MyApp(themeModeStore: store, initialThemeMode: ThemeMode.dark),
    );

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
  });
}
