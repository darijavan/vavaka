import 'package:flutter/foundation.dart';

/// Skips a test that loads bundled assets (the prayer data) in a browser:
/// `flutter test --platform chrome` doesn't serve them, so they never load.
/// Whole files of such tests use `@TestOn('vm')` instead.
const browserNeedsAssets = kIsWeb;
