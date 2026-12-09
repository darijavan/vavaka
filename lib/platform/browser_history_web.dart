import 'dart:js_interop';

import 'package:web/web.dart' as web;

var _lastPopState = -1.0;

/// Notes each popstate; call once before the app runs.
void listenForBrowserNavigation() {
  web.window.addEventListener(
    'popstate',
    ((web.Event _) {
      _lastPopState = web.window.performance.now();
    }).toJS,
  );
}

/// True within a moment of a browser back or forward, by which time the app
/// has started the matching page transition.
bool browserJustNavigated() =>
    _lastPopState >= 0 && web.window.performance.now() - _lastPopState < 500;
