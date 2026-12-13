@TestOn('vm') // Reads files from web/.
library;

import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:vavaka/data/theme_mode_store.dart';
import 'package:vavaka/theme.dart';

String _hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}'
        .toUpperCase();

// web/ is plain HTML and JSON, so it repeats values from Dart: keep them equal.
void main() {
  final light = _hex(VavakaColors.light.background);
  final dark = _hex(VavakaColors.dark.background);

  test('index.html pre-paints with the theme colours and preference key', () {
    final html = File('web/index.html').readAsStringSync();
    expect(html, contains('<meta name="theme-color" content="$light">'));
    expect(html, contains('html { background-color: $light; }'));
    expect(
      html,
      contains(
        "localStorage.getItem('flutter."
        "${SharedPreferencesThemeModeStore.preferenceKey}')",
      ),
    );
    expect(html, contains("matchMedia('(prefers-color-scheme: dark)')"));
    expect(dark.allMatches(html).length, 2);
  });

  // web/flutter_bootstrap.js embeds the app in #app on iOS, and
  // lib/platform/safe_area_web.dart measures that element.
  test('index.html has the iOS embedding host and viewport', () {
    final html = File('web/index.html').readAsStringSync();
    final bootstrap = File('web/flutter_bootstrap.js').readAsStringSync();
    expect(html, contains('<div id="app"></div>'));
    expect(html, contains('.ios-embed #app'));
    expect(html, contains('height: max(100lvh, var(--screen-height, 0px))'));
    expect(html, contains('viewport-fit=cover'));
    expect(bootstrap, contains("classList.add('ios-embed')"));
    expect(bootstrap, contains("getElementById('app')"));
    expect(bootstrap, contains("'--screen-height'"));
  });

  test('manifest.json uses the light background', () {
    final manifest = File('web/manifest.json').readAsStringSync();
    expect(manifest, contains('"background_color": "$light"'));
    expect(manifest, contains('"theme_color": "$light"'));
  });
}
