import 'package:flutter/widgets.dart';

/// Whether [text] in [style] runs past [maxLines] at [maxWidth], measured as
/// a Text there draws it: merged with the inherited style, bold when the
/// device asks for bold text, in the current locale and text scale. Callers show a cut-off label in full in a tooltip.
bool textOverflows(
  BuildContext context,
  String text,
  TextStyle style, {
  required double maxWidth,
  int maxLines = 1,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style
          .merge(style)
          .merge(
            MediaQuery.boldTextOf(context)
                ? const TextStyle(fontWeight: FontWeight.bold)
                : null,
          ),
    ),
    locale: Localizations.maybeLocaleOf(context),
    maxLines: maxLines,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout(maxWidth: maxWidth);
  final overflows = painter.didExceedMaxLines;
  painter.dispose();
  return overflows;
}
