import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import 'app.dart';
import 'data/theme_mode_store.dart';
import 'platform/browser_history.dart';
import 'platform/safe_area.dart';
import 'widgets/split_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Flutter web builds its accessibility tree only after a hidden "enable
  // accessibility" button is pressed; build it from the start so screen
  // readers and keyboard users get the app as is.
  // Experiment: ?nosem leaves the accessibility tree off.
  if (kIsWeb && !Uri.base.queryParameters.containsKey('nosem')) {
    SemanticsBinding.instance.ensureSemantics();
  }
  if (kIsWeb) enableEdgeToEdge();
  if (kIsWeb) listenForBrowserNavigation();
  // Read the saved theme before the first frame; the native splash stays up
  // meanwhile, so a saved dark theme doesn't flash light on launch.
  // The dragged list pane width is read the same way, so it doesn't jump.
  var themeMode = ThemeMode.light;
  double? masterPaneWidth;
  try {
    (themeMode, masterPaneWidth) = await (
      SharedPreferencesThemeModeStore().loadThemeMode(),
      loadMasterPaneWidth(),
    ).wait.timeout(const Duration(seconds: 1));
  } catch (_) {
    // On error or timeout, start with the defaults rather than not at all.
  }
  runApp(
    MyApp(initialThemeMode: themeMode, initialMasterPaneWidth: masterPaneWidth),
  );
}
