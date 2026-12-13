@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/data/theme_mode_store.dart';
import 'package:vavaka/theme.dart';
import 'package:web/web.dart' as web;

class _MemoryThemeModeStore implements ThemeModeStore {
  _MemoryThemeModeStore(this.themeMode);

  ThemeMode themeMode;

  @override
  Future<ThemeMode> loadThemeMode() async => themeMode;

  @override
  Future<void> saveThemeMode(ThemeMode value) async => themeMode = value;
}

String get _pageBackground =>
    (web.document.documentElement! as web.HTMLElement).style.backgroundColor;

String _rgb(Color c) =>
    'rgb(${(c.r * 255).round()}, ${(c.g * 255).round()}, ${(c.b * 255).round()})';

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

String? get _themeColor => web.document
    .querySelector('meta[name="theme-color"]')
    ?.getAttribute('content');

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final meta = web.document.createElement('meta')
      ..setAttribute('name', 'theme-color');
    web.document.head!.append(meta);
    addTearDown(() => meta.remove());
  });

  testWidgets('page background and theme-color follow the theme', (
    tester,
  ) async {
    await tester.pumpWidget(
      MyApp(
        themeModeStore: _MemoryThemeModeStore(ThemeMode.dark),
        initialThemeMode: ThemeMode.dark,
      ),
    );
    await tester.pumpAndSettle();
    expect(_pageBackground, _rgb(VavakaColors.dark.background));
    expect(_themeColor, _hex(VavakaColors.dark.background));

    await tester.tap(find.byTooltip(Copy.settings));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mazava'));
    await tester.pumpAndSettle();
    expect(_pageBackground, _rgb(VavakaColors.light.background));
    expect(_themeColor, _hex(VavakaColors.light.background));
  });

  testWidgets('in system mode the page follows the device brightness', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(
      MyApp(themeModeStore: _MemoryThemeModeStore(ThemeMode.system)),
    );
    await tester.pumpAndSettle();
    expect(_pageBackground, _rgb(VavakaColors.dark.background));

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(_pageBackground, _rgb(VavakaColors.light.background));
  });
}
