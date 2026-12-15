import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/copy.dart';
import 'package:vavaka/widgets/vavaka_app_bar.dart';

import 'fake_prayers.dart';

void main() {
  testWidgets('Settings opens the privacy policy, and back returns to it', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      MyApp(repository: fakePrayerRepository(), initialLocation: '/settings'),
    );
    await tester.pumpAndSettle();

    final row = find.text(Copy.privacyPolicy);
    if (kIsWeb) {
      expect(row, findsNothing);
      return;
    }
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text(Copy.privacyIntro), findsOneWidget);

    await tester.tap(find.byType(BackAction));
    await tester.pumpAndSettle();
    expect(find.text(Copy.privacyIntro), findsNothing);
    expect(find.byTooltip('Vita'), findsOneWidget);
  });
}
