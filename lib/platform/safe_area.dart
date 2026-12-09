// Flutter web reports no safe-area padding, and in an iOS browser tab the app runs
// embedded in a page element that reaches under the floating toolbar
// (web/flutter_bootstrap.js), where it also reports no keyboard. The web
// build measures both from the browser; the screens already pad by
// MediaQuery.padding.
export 'safe_area_stub.dart' if (dart.library.js_interop) 'safe_area_web.dart';
