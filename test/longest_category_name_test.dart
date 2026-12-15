// Its own file: the real font it loads stays loaded for the whole isolate.
@TestOn('vm') // Reads the font files.
library;

import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/theme.dart';

import 'fake_prayers.dart';
import 'master_pane_header_test.dart' show openCategory;

const name = "Famaranana ny fivoarian'ny Antenimiera am-panahy";

Future<void> loadUiFont() async {
  final font = FontLoader(uiFont);
  for (final weight in ['Regular', 'Medium', 'SemiBold']) {
    final bytes = File(
      'assets/fonts/HankenGrotesk-$weight.ttf',
    ).readAsBytesSync();
    font.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await font.load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the longest category name fits the default list pane', (
    tester,
  ) async {
    await loadUiFont();

    await openCategory(
      tester,
      'famaranana-ny-fivoarian-ny-antenimiera-am-panahy',
    );
    final label = find.text(name);
    expect(
      tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
      isFalse,
    );
    expect(find.byTooltip(name), findsNothing);
    // Clear of the "1 VAVAKA" count on the right.
    expect(
      tester.getRect(label).right,
      lessThan(tester.getRect(find.text('1 VAVAKA')).left),
    );
  });

  testWidgets('the longest category name wraps in the phone list', (
    tester,
  ) async {
    await loadUiFont();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MyApp(repository: fakePrayerRepository()));
    await tester.pumpAndSettle();

    final label = tester.renderObject<RenderParagraph>(find.text(name));
    expect(label.size.height, 2 * tester.getSize(find.text('Ankizy')).height);
  });

  for (final width in [320.0, 360.0, 390.0]) {
    testWidgets('the longest category name fits its own page at $width', (
      tester,
    ) async {
      await loadUiFont();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 720);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MyApp(
          repository: fakePrayerRepository(),
          initialLocation:
              '/categories/famaranana-ny-fivoarian-ny-antenimiera-am-panahy',
        ),
      );
      await tester.pumpAndSettle();

      final label = tester.renderObject<RenderParagraph>(find.text(name));
      expect(label.didExceedMaxLines, isFalse);
    });
  }

  testWidgets('list rows stay roomy at the smallest iOS text size', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 0.82;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MyApp(repository: fakePrayerRepository()));
    await tester.pumpAndSettle();

    final pitch =
        tester.getCenter(find.text('Fahamarinana')).dy -
        tester.getCenter(find.text('Fahafatesana')).dy;
    expect(pitch, closeTo(49, 1));
  });
}
