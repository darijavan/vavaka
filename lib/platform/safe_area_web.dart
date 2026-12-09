import 'dart:js_interop';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

/// Lets the page draw under the home indicator and, in landscape, the notch.
/// In full-page mode the engine writes its own viewport tag at startup, so
/// this amends it; web/index.html already has it for embedded mode.
void enableEdgeToEdge() {
  final meta = web.document.querySelector('meta[name="viewport"]');
  final content = meta?.getAttribute('content') ?? '';
  if (meta != null && !content.contains('viewport-fit')) {
    meta.setAttribute('content', '$content, viewport-fit=cover');
  }
}

/// What the browser covers of the app: the safe area plus, in an iOS tab,
/// its toolbar as [padding], and the on-screen keyboard as [keyboard].
/// Updated whenever the window or the visible part of it changes.
ValueListenable<({EdgeInsets padding, double keyboard})> get browserInsets {
  if (_insets == null) {
    final notifier = _insets = ValueNotifier(_measure());
    final update = ((web.Event _) {
      notifier.value = _measure();
    }).toJS;
    web.window.addEventListener('resize', update);
    web.window.addEventListener('scroll', update);
    web.window.visualViewport?.addEventListener('resize', update);
    web.window.visualViewport?.addEventListener('scroll', update);
  }
  return _insets!;
}

ValueNotifier<({EdgeInsets padding, double keyboard})>? _insets;
web.HTMLElement? _probe;

({EdgeInsets padding, double keyboard}) _measure() {
  // env(safe-area-inset-*), read off a hidden element padded by them.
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
  final safeArea = EdgeInsets.fromLTRB(
    px(style.paddingLeft),
    px(style.paddingTop),
    px(style.paddingRight),
    px(style.paddingBottom),
  );

  final viewport = web.window.visualViewport;
  final embedded = web.document.documentElement!.classList.contains(
    'ios-embed',
  );
  final host = web.document.getElementById('app');
  if (!embedded || host == null || viewport == null) {
    return (padding: safeArea, keyboard: 0.0);
  }
  // The app reaches past the layout viewport, under Safari's toolbar. The
  // keyboard shrinks only the visual viewport, so a shorter one means it's up.
  final appBottom = host.getBoundingClientRect().bottom;
  final layoutBottom = web.window.innerHeight.toDouble();
  final visibleBottom = viewport.offsetTop + viewport.height;
  return (
    padding: safeArea.copyWith(
      bottom: max(safeArea.bottom, appBottom - layoutBottom),
    ),
    keyboard: layoutBottom - visibleBottom > 1
        ? appBottom - visibleBottom
        : 0.0,
  );
}
