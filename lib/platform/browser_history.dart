// Whether the browser itself just went back or forward (its buttons, or
// Safari's edge swipe, which has already animated the change).
export 'browser_history_stub.dart'
    if (dart.library.js_interop) 'browser_history_web.dart';
