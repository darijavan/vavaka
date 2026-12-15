import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';

enum ReaderFont {
  serif(readingFont, 'Serif'),
  sans(uiFont, 'Sans serif');

  const ReaderFont(this.family, this.label);

  final String family;
  final String label;
}

/// The font prayers are shown in, saved on the device.
/// `null` until the saved choice has loaded.
class ReaderFontChoice extends ValueNotifier<ReaderFont?> {
  ReaderFontChoice() : super(null) {
    _load();
  }

  static const preferenceKey = 'prayer_reader_font';

  var _disposed = false;

  Future<void> _load() async {
    Object? saved;
    try {
      saved = (await SharedPreferences.getInstance()).get(preferenceKey);
    } catch (_) {
      // Unreadable settings must not keep the prayers hidden.
    }
    if (_disposed) return;
    value = ReaderFont.values.asNameMap()[saved] ?? ReaderFont.serif;
  }

  Future<void> choose(ReaderFont font) async {
    value = font;
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(preferenceKey, font.name);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
