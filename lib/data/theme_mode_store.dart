import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class ThemeModeStore {
  Future<ThemeMode> loadThemeMode();

  Future<void> saveThemeMode(ThemeMode themeMode);
}

class SharedPreferencesThemeModeStore implements ThemeModeStore {
  static const preferenceKey = 'theme_mode';

  @override
  Future<ThemeMode> loadThemeMode() async {
    final preferences = await SharedPreferences.getInstance();
    // Nothing saved, or an unknown value, follows the device.
    final saved = preferences.getString(preferenceKey);
    return ThemeMode.values.asNameMap()[saved] ?? ThemeMode.system;
  }

  @override
  Future<void> saveThemeMode(ThemeMode themeMode) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(preferenceKey, themeMode.name);
  }
}
