import 'package:flutter/material.dart';

import 'app.dart';
import 'data/theme_mode_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Read the saved theme before the first frame; the native splash stays up
  // meanwhile, so a saved dark theme doesn't flash light on launch.
  var themeMode = ThemeMode.light;
  try {
    themeMode = await SharedPreferencesThemeModeStore().loadThemeMode();
  } catch (_) {
    // Start with the default theme rather than not starting at all.
  }
  runApp(MyApp(initialThemeMode: themeMode));
}
