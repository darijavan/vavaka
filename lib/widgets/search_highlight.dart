import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme.dart';

/// The search a prayer was opened from, for the reader to highlight. Every
/// instance is distinct, so opening the same result again scrolls back to it.
class SearchHighlight {
  SearchHighlight({required this.prayerId, required this.query});

  final String prayerId;
  final String query;
}

/// Matches [query] in any case, or null when there is nothing to look for.
RegExp? searchPattern(String query) => query.isEmpty
    ? null
    : RegExp(
        // Phone keyboards type curly apostrophes; the prayers have straight
        // ones.
        RegExp.escape(query).replaceAll(RegExp('[\'‘’ʼ]'), '[\'‘’ʼ]'),
        caseSensitive: false,
        unicode: true,
      );

/// How matches look in search results and in the reader.
/// Underlined when [focused] from the keyboard.
TextStyle searchHighlightStyle(VavakaColors colors, {bool focused = false}) =>
    TextStyle(
      color: colors.text,
      backgroundColor: colors.accent.withValues(alpha: 0.3),
      decoration: focused ? TextDecoration.underline : null,
      decorationThickness: 2,
    );

/// A highlighted match, or the part of one that fits in its widget.
class HighlightSpan extends TextSpan {
  const HighlightSpan({
    super.text,
    super.style,
    super.recognizer,
    required this.continued,
  });

  /// Whether the match starts in an earlier widget, as around a drop cap.
  final bool continued;
}

/// The part of [text] from [start] to [end], with what [pattern] matches in
/// the whole text in [style]. Only matches get the [recognizer].
List<TextSpan> highlightSpans(
  String text,
  RegExp? pattern, {
  required TextStyle style,
  GestureRecognizer? recognizer,
  int start = 0,
  int? end,
}) {
  final stop = end ?? text.length;
  final spans = <TextSpan>[];
  var position = start;
  for (final match in pattern?.allMatches(text) ?? const <RegExpMatch>[]) {
    final from = math.max(match.start, position);
    final to = math.min(match.end, stop);
    if (from >= to) continue;
    if (from > position) {
      spans.add(TextSpan(text: text.substring(position, from)));
    }
    spans.add(
      HighlightSpan(
        continued: match.start < from,
        text: text.substring(from, to),
        style: style,
        recognizer: recognizer,
      ),
    );
    position = to;
  }
  if (position < stop) {
    spans.add(TextSpan(text: text.substring(position, stop)));
  }
  return spans;
}

/// The words around the first match in [text], or null without a match.
String? searchExcerpt(String text, RegExp? pattern) {
  final match = pattern?.firstMatch(text);
  if (match == null) return null;
  // Little enough before the match to keep it on the first two lines.
  final start = match.start <= 30
      ? 0
      : text.lastIndexOf(RegExp(r'\s'), match.start - 30) + 1;
  final end = math.min(text.length, match.end + 200);
  return '${start == 0 ? '' : '…'}${text.substring(start, end)}'.replaceAll(
    RegExp(r'\s+'),
    ' ',
  );
}
