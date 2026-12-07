import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import 'app.dart';
import 'data/theme_mode_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Flutter web builds its accessibility tree only after a hidden "enable
  // accessibility" button is pressed; build it from the start so screen
  // readers and keyboard users get the app as is.
  if (kIsWeb) SemanticsBinding.instance.ensureSemantics();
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
