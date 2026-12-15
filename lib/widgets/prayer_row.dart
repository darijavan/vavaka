import 'package:flutter/material.dart';

import '../copy.dart';
import '../data/models/prayer.dart';
import '../data/prayer_lists.dart';
import '../theme.dart';
import 'search_highlight.dart';
import 'split_view.dart';

/// Prayer list row: title, "author · N teny" metadata and a bookmark star.
class PrayerRow extends StatelessWidget {
  const PrayerRow({
    super.key,
    required this.prayer,
    required this.bookmarks,
    required this.onTap,
    this.categoryName,
    this.highlight,
  });

  final Prayer prayer;
  final Bookmarks bookmarks;
  final VoidCallback onTap;

  /// Prefixed to the metadata when rows from several categories are mixed.
  final String? categoryName;

  /// Search matches to highlight. When the title has none, the words around
  /// the first match in the prayer are shown too.
  final RegExp? highlight;

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);
    final label = prayer.label;
    final excerpt = highlight?.hasMatch(prayer.fullTitle) ?? true
        ? null
        : searchExcerpt(prayer.plainText, highlight);
    List<TextSpan> highlighted(String text, {int start = 0, int? end}) =>
        highlightSpans(
          text,
          highlight,
          style: searchHighlightStyle(colors),
          start: start,
          end: end,
        );

    final selected = PrayerSelection.maybeOf(context)?.value == prayer.id;

    return Material(
      color: selected ? colors.surfaceRaised : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          if (label != null)
                            TextSpan(
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                              children: highlighted(
                                prayer.fullTitle,
                                end:
                                    prayer.fullTitle.length -
                                    prayer.title.length,
                              ),
                            ),
                          ...highlighted(
                            prayer.fullTitle,
                            start:
                                prayer.fullTitle.length - prayer.title.length,
                          ),
                        ],
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: VavakaText.rowTitle.copyWith(color: colors.text),
                    ),
                    if (excerpt != null) ...[
                      const SizedBox(height: 6),
                      Text.rich(
                        TextSpan(children: highlighted(excerpt)),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: VavakaText.callout.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text.rich(
                      TextSpan(
                        children: [
                          if (categoryName != null)
                            TextSpan(text: '$categoryName · '),
                          ...highlighted(prayer.author),
                          TextSpan(text: ' · ${prayer.wordCount} teny'),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: VavakaText.footnote.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              BookmarkStar(bookmarks: bookmarks, prayerId: prayer.id, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class BookmarkStar extends StatelessWidget {
  const BookmarkStar({
    super.key,
    required this.bookmarks,
    required this.prayerId,
    this.size = 24,
  });

  final Bookmarks bookmarks;
  final String prayerId;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);
    return ValueListenableBuilder(
      valueListenable: bookmarks,
      builder: (context, ids, _) {
        final bookmarked = ids?.contains(prayerId) ?? false;
        return IconButton(
          tooltip: bookmarked ? Copy.removeBookmark : Copy.bookmark,
          // At least 44 px across, so it's easy to hit (WCAG 2.5.5).
          constraints: BoxConstraints.tight(
            Size.square(size + 12 < 44 ? 44 : size + 12),
          ),
          padding: EdgeInsets.zero,
          iconSize: size,
          onPressed: ids == null
              ? null
              : () => bookmarks.toggle(prayerId).catchError((Object _) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text(Copy.bookmarkFailed)),
                    );
                  }
                }),
          icon: Icon(
            bookmarked ? Icons.star : Icons.star_border,
            color: colors.text,
          ),
        );
      },
    );
  }
}
