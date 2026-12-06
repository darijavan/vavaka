import 'package:flutter/material.dart';

import 'app.dart';
import 'data/theme_mode_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Read the saved theme before the first frame; the native splash stays up
  // meanwhile, so a saved dark theme doesn't flash light on launch.
  var themeMode = ThemeMode.light;
  try {
    themeMode = await SharedPreferencesThemeModeStore().loadThemeMode().timeout(
      const Duration(seconds: 1),
    );
  } catch (_) {
    // On error or timeout, start with the default theme rather than not at all.
  }
  runApp(MyApp(initialThemeMode: themeMode));
}
