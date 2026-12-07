import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';

import 'fake_prayers.dart';

const _longestName = "Famaranana ny fivoarian'ny Antenimiera am-panahy";

/// Opens a category in a desktop window, so the list pane takes its default
/// 384px width.
Future<void> openCategory(WidgetTester tester, String slug) async {
  tester.view.physicalSize = const Size(1280, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MyApp(
      repository: fakePrayerRepository(),
      initialLocation: '/categories/$slug',
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  // The test font's wide glyphs make the longest name overflow here; with
  // the real font it fits (see longest_category_name_test.dart).
  testWidgets('a cut-off category name shows in full in a tooltip', (
    tester,
  ) async {
    await openCategory(tester, 'ankizy');
    expect(find.byTooltip('Ankizy'), findsNothing);

    await openCategory(
      tester,
      'famaranana-ny-fivoarian-ny-antenimiera-am-panahy',
    );
    final label = find.text(_longestName).first;
    expect(
      tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
      isTrue,
    );
    expect(find.byTooltip(_longestName), findsOneWidget);

    // Desktop: hovering shows the tooltip.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: tester.getCenter(label));
    await tester.pumpAndSettle();
    expect(find.text(_longestName), findsNWidgets(2));
    await mouse.removePointer();
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text(_longestName), findsOneWidget);

    // Touch: long-pressing shows it, without going back.
    await tester.longPress(label);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(_longestName), findsNWidgets(2));
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(find.text(_longestName), findsOneWidget);
  });
}
