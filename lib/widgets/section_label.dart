import 'package:flutter/material.dart';

import '../theme.dart';

/// Upper-case overline used above lists, e.g. "5 VAVAKA".
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    // A heading for screen readers, read in normal case: some spell out
    // all-caps words letter by letter.
    return Semantics(
      header: true,
      label: text,
      excludeSemantics: true,
      child: Text(
        text.toUpperCase(),
        style: VavakaText.overline.copyWith(
          color: VavakaColors.of(context).textSecondary,
        ),
      ),
    );
  }
}
