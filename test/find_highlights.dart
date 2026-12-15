import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every highlighted piece of text on screen, with where it is.
List<(String, Rect)> findHighlights(WidgetTester tester, [Finder? within]) {
  final paragraphs = within == null
      ? find.byType(RichText)
      : find.descendant(of: within, matching: find.byType(RichText));
  final found = <(String, Rect)>[];
  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    paragraphs,
  )) {
    var offset = 0;
    paragraph.text.visitChildren((span) {
      if (span is! TextSpan) return true;
      final end = offset + (span.text?.length ?? 0);
      if (span.style?.backgroundColor != null) {
        final boxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: offset, extentOffset: end),
        );
        // None when the row's line limit cuts the match off, since the test
        // font is wide.
        final box = boxes.isEmpty ? Rect.zero : boxes.first.toRect();
        found.add((
          span.text!,
          box.shift(paragraph.localToGlobal(Offset.zero)),
        ));
      }
      offset = end;
      return true;
    });
  }
  return found;
}

List<String> highlightedTexts(WidgetTester tester, [Finder? within]) => [
  for (final (text, _) in findHighlights(tester, within)) text,
];
