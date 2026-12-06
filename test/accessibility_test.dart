import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/copy.dart';

import 'data/reminders_test.dart' show FakeScheduler;

import 'fake_prayers.dart';

/// Flutter's own accessibility guidelines on every page, in both themes, so
/// screen readers (the web app runs with semantics always on) get labelled,
/// large enough and readable controls.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(rootBundle.clear);

  // Desktop browsers report a desktop platform, with denser defaults.
  final platforms = TargetPlatformVariant({
    TargetPlatform.android,
    TargetPlatform.macOS,
  });

  const pages = [
    '/',
    '/categories/maraina',
    '/search',
    '/settings',
    '/favorites',
    '/recent',
    '/reminders',
    '/prayers/maraina-01',
  ];

  for (final width in [390.0, 1194.0]) {
    for (final theme in [ThemeMode.light, ThemeMode.dark]) {
      for (final page in pages) {
        testWidgets(
          '$page meets accessibility guidelines in ${theme.name} at $width',
          (tester) async {
            tester.view.physicalSize = Size(width, 844);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            SharedPreferences.setMockInitialValues({'theme_mode': theme.name});
            final semantics = tester.ensureSemantics();
            await tester.pumpWidget(
              MyApp(
                repository: fakePrayerRepository(),
                initialLocation: page,
                initialThemeMode: theme,
                reminderScheduler: FakeScheduler(),
              ),
            );
            await tester.pumpAndSettle();

            await expectLater(
              tester,
              meetsGuideline(labeledTapTargetGuideline),
            );
            await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
            // Needs a screenshot, which browser tests can't take; colours don't
            // depend on the renderer, so the native run covers it.
            if (!kIsWeb) {
              await expectLater(tester, meetsGuideline(textContrastGuideline));
            }
            semantics.dispose();
          },
          variant: platforms,
        );
      }
    }
  }

  testWidgets('reminder dialog meets accessibility guidelines', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MyApp(
        repository: fakePrayerRepository(),
        initialLocation: '/reminders',
        reminderScheduler: FakeScheduler(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(Copy.addReminder));
    await tester.pumpAndSettle();

    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    // Needs a screenshot, which browser tests can't take; colours don't
    // depend on the renderer, so the native run covers it.
    if (!kIsWeb) {
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    }
    semantics.dispose();
  }, variant: platforms);
}
