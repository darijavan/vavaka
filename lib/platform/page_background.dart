// Safari tints its floating toolbars from the page background, which the
// Flutter canvas does not set, so the web build paints it to match the theme.
export 'page_background_stub.dart'
    if (dart.library.js_interop) 'page_background_web.dart';
