import 'dart:js_interop';

import 'package:flutter/scheduler.dart';
import 'package:web/web.dart' as web;

double? _popState;

/// Notes each popstate; call once before the app runs.
void listenForBrowserNavigation() {
  web.window.addEventListener(
    'popstate',
    ((web.Event _) {
      _popState = web.window.performance.now();
    }).toJS,
  );
}

/// True for the page transitions that start in the frame after a browser back
/// or forward first asks, within a few seconds of it.
bool browserJustNavigated() {
  final at = _popState;
  if (at == null || web.window.performance.now() - at > 3000) return false;
  SchedulerBinding.instance.addPostFrameCallback((_) => _popState = null);
  return true;
}
