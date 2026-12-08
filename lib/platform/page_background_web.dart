import 'dart:ui';

import 'package:web/web.dart' as web;

void setPageBackground(Color color) {
  final hex =
      '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
  (web.document.documentElement! as web.HTMLElement).style.backgroundColor =
      hex;
  // Older Safari and Chrome on Android tint their bars from theme-color.
  web.document
      .querySelector('meta[name="theme-color"]')
      ?.setAttribute('content', hex);
}
