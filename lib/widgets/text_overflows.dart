import 'package:flutter/widgets.dart';

/// Whether [Text] would truncate [text] at [maxWidth] and [maxLines].
bool textOverflows(
  BuildContext context,
  String text,
  TextStyle style, {
  required double maxWidth,
  int maxLines = 1,
}) {
  // Apply the same accessibility overrides as Text after merging styles.
  final effectiveStyle = DefaultTextStyle.of(context).style
      .merge(style)
      .copyWith(
        fontWeight: MediaQuery.boldTextOf(context) ? FontWeight.bold : null,
        height: MediaQuery.maybeLineHeightScaleFactorOverrideOf(context),
        letterSpacing: MediaQuery.maybeLetterSpacingOverrideOf(context),
        wordSpacing: MediaQuery.maybeWordSpacingOverrideOf(context),
      );
  final painter = TextPainter(
    text: TextSpan(text: text, style: effectiveStyle),
    locale: Localizations.maybeLocaleOf(context),
    maxLines: maxLines,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout(maxWidth: maxWidth);
  final overflows = painter.didExceedMaxLines;
  painter.dispose();
  return overflows;
}
