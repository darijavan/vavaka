import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/theme.dart';

import 'fake_prayers.dart';

const _longestName = "Famaranana ny fivoarian'ny Antenimiera am-panahy";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  // A desktop window, so the list pane takes its default 384px width.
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

  // Runs before the real font is loaded: the test font's wide glyphs make
  // the longest name overflow.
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

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: tester.getCenter(label));
    await tester.pumpAndSettle();
    expect(find.byTooltip(_longestName), findsOneWidget);
    expect(find.text(_longestName), findsNWidgets(2));
  });

  testWidgets(
    'the longest category name fits the default list pane',
    (tester) async {
      final font = FontLoader(uiFont);
      for (final weight in ['Regular', 'Medium', 'SemiBold']) {
        final bytes = File(
          'assets/fonts/HankenGrotesk-$weight.ttf',
        ).readAsBytesSync();
        font.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await font.load();

      await openCategory(
        tester,
        'famaranana-ny-fivoarian-ny-antenimiera-am-panahy',
      );
      final label = tester.renderObject<RenderParagraph>(
        find.text(_longestName),
      );
      expect(label.didExceedMaxLines, isFalse);
      expect(find.byTooltip(_longestName), findsNothing);
    },
    skip: kIsWeb, // Reads the font file.
  );
}
