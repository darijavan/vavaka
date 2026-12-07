// Its own file: the real font it loads stays loaded for the whole isolate.
@TestOn('vm') // Reads the font files.
library;

import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/theme.dart';

import 'master_pane_header_test.dart' show openCategory;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the longest category name fits the default list pane', (
    tester,
  ) async {
    final font = FontLoader(uiFont);
    for (final weight in ['Regular', 'Medium', 'SemiBold']) {
      final bytes = File(
        'assets/fonts/HankenGrotesk-$weight.ttf',
      ).readAsBytesSync();
      font.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await font.load();

    const name = "Famaranana ny fivoarian'ny Antenimiera am-panahy";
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
}
