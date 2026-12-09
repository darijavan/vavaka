// Flutter web keeps the app inside Safari's safe area and reports no safe-area
// padding, so the web build opts into drawing edge to edge and reads the
// insets from CSS itself; the screens already pad by MediaQuery.padding.
export 'safe_area_stub.dart' if (dart.library.js_interop) 'safe_area_web.dart';
