import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/data/theme_mode_store.dart';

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
    expect(
      tester
          .widget<RadioGroup<ThemeMode>>(find.byType(RadioGroup<ThemeMode>))
          .groupValue,
      ThemeMode.light,
    );

    await tester.tap(find.text('Maizina'));
    await tester.pumpAndSettle();
    expect(store.themeMode, ThemeMode.dark);
    expect(appThemeMode(), ThemeMode.dark);
    expect(
      Theme.of(tester.element(find.text('Maizina'))).brightness,
      Brightness.dark,
    );

    await tester.tap(find.text('Araka ny fitaovana'));
    await tester.pumpAndSettle();
    expect(store.themeMode, ThemeMode.system);
    expect(appThemeMode(), ThemeMode.system);
  });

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
