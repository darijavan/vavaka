@TestOn('browser')
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/data/theme_mode_store.dart';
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
    expect(_pageBackground, 'rgb(20, 14, 18)');
    expect(_themeColor, '#140e12');

    await tester.tap(find.byTooltip(Copy.settings));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Endrika maizina'));
    await tester.pumpAndSettle();
    expect(_pageBackground, 'rgb(244, 236, 218)');
    expect(_themeColor, '#f4ecda');
  });
}
