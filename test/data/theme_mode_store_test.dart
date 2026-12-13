import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/data/theme_mode_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('follows the device by default and for invalid preferences', () async {
    final store = SharedPreferencesThemeModeStore();

    expect(await store.loadThemeMode(), ThemeMode.system);

    SharedPreferences.setMockInitialValues({
      SharedPreferencesThemeModeStore.preferenceKey: 'sepia',
    });
    expect(await store.loadThemeMode(), ThemeMode.system);
  });

  test('keeps a saved light or system choice', () async {
    for (final mode in [ThemeMode.light, ThemeMode.system]) {
      await SharedPreferencesThemeModeStore().saveThemeMode(mode);
      expect(await SharedPreferencesThemeModeStore().loadThemeMode(), mode);
    }
  });

  test('persists dark mode for a newly created store', () async {
    await SharedPreferencesThemeModeStore().saveThemeMode(ThemeMode.dark);

    expect(
      await SharedPreferencesThemeModeStore().loadThemeMode(),
      ThemeMode.dark,
    );
  });
}
