import 'package:flutter/material.dart';

import '../copy.dart';
import '../data/reader_font.dart';
import '../theme.dart';

/// Chooses between the reader's fonts, each named in its own letters.
class ReaderFontPicker extends StatelessWidget {
  const ReaderFontPicker(this.readerFont, {super.key});

  final ReaderFontChoice readerFont;

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: Copy.textOptions,
      child: ValueListenableBuilder(
        valueListenable: readerFont,
        builder: (context, font, _) => SegmentedButton<ReaderFont>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            foregroundColor: colors.text,
            selectedForegroundColor: colors.background,
            selectedBackgroundColor: colors.accentText,
            side: BorderSide(color: colors.dividerStrong),
            padding: const EdgeInsets.symmetric(horizontal: 12),
          ),
          segments: [
            for (final option in ReaderFont.values)
              ButtonSegment(
                value: option,
                label: Text(
                  option.label,
                  style: TextStyle(fontFamily: option.family, fontSize: 16),
                ),
              ),
          ],
          selected: {?font},
          emptySelectionAllowed: font == null,
          onSelectionChanged: (fonts) => readerFont.choose(fonts.single),
        ),
      ),
    );
  }
}
