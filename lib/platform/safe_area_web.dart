import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// Lets the page draw under the status bar, home indicator and toolbars.
/// The engine writes its own viewport tag at startup, so this amends it.
void enableEdgeToEdge() {
  final meta = web.document.querySelector('meta[name="viewport"]');
  final content = meta?.getAttribute('content') ?? '';
  if (meta != null && !content.contains('viewport-fit')) {
    meta.setAttribute('content', '$content, viewport-fit=cover');
  }
}

web.HTMLElement? _probe;

/// The browser's env(safe-area-inset-*), read off a hidden element padded
/// by them.
EdgeInsets safeAreaInsets() {
  final probe = _probe ??= () {
    final div = web.document.createElement('div') as web.HTMLElement;
    div.style.cssText =
        'position: fixed; visibility: hidden; pointer-events: none; '
        'padding: env(safe-area-inset-top) env(safe-area-inset-right) '
        'env(safe-area-inset-bottom) env(safe-area-inset-left);';
    web.document.body!.append(div);
    return div;
  }();
  final style = web.window.getComputedStyle(probe);
  double px(String value) => double.tryParse(value.replaceAll('px', '')) ?? 0;
  return EdgeInsets.fromLTRB(
    px(style.paddingLeft),
    px(style.paddingTop),
    px(style.paddingRight),
    px(style.paddingBottom),
  );
}
