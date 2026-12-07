import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';

import 'fake_prayers.dart';

void main() {
  setUp(rootBundle.clear);

  for (final (platform, scale) in [
    (TargetPlatform.macOS, kIsWeb ? 1.0 : desktopTextScale),
    (TargetPlatform.windows, kIsWeb ? 1.0 : desktopTextScale),
    (TargetPlatform.linux, kIsWeb ? 1.0 : desktopTextScale),
    (TargetPlatform.iOS, 1.0),
    (TargetPlatform.android, 1.0),
  ]) {
    testWidgets('text scale on ${platform.name} is $scale', (tester) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.platformDispatcher.textScaleFactorTestValue = 1.2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(MyApp(repository: fakePrayerRepository()));
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(Navigator).first);
      final system = MediaQueryData.fromView(tester.view).textScaler;
      // The system text size is kept and multiplied.
      expect(
        MediaQuery.textScalerOf(context).scale(10),
        closeTo(system.scale(10) * scale, 1e-9),
      );
      // Reset before the end-of-test check, which runs before tear-downs.
      debugDefaultTargetPlatformOverride = null;
    });
  }
}
