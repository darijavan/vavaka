import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../data/models/prayer_category.dart';
import '../data/prayer_lists.dart';
import '../data/prayer_repository.dart';
import '../theme.dart';
import '../widgets/error_message.dart';
import '../widgets/prayer_row.dart';
import '../widgets/section_label.dart';
import '../widgets/split_view.dart';
import '../widgets/vavaka_app_bar.dart';

class CategoryDetailScreen extends HookWidget {
  const CategoryDetailScreen({
    super.key,
    required this.repository,
    required this.bookmarks,
    required this.slug,
  });

  final PrayerRepository repository;
  final Bookmarks bookmarks;
  final String slug;

  @override
  Widget build(BuildContext context) {
    final future = useMemoized(() => repository.findCategoryBySlug(slug), [
      repository,
      slug,
    ]);
    final snapshot = useFuture(future);
    final category = snapshot.data;
    void back() => Navigator.maybePop(context);

    return VavakaScaffold(
      // The tablet master pane fits the count in its header too, like the
      // Figma "ipad-prayer-list" frames.
      appBar: isInMasterPane(context)
          ? VavakaAppBar(
              title: BackAction(
                label: category?.name,
                // Two lines fit the longest category name in the default
                // pane width, next to the count.
                maxLines: 2,
                onPressed: back,
              ),
              actions: [
                if (category != null)
                  Padding(
                    // With the bar's 8px trailing gap, ends 24px in like the rows.
                    padding: const EdgeInsets.only(right: 16),
                    child: SectionLabel('${category.prayerCount} vavaka'),
                  ),
              ],
            )
          : VavakaAppBar(
              leading: BackAction(onPressed: back),
              title: PageTitle(category?.name ?? ''),
            ),
      body: (context) => switch (snapshot) {
        AsyncSnapshot(:final error?) => ErrorMessage(error: error),
        AsyncSnapshot(data: final PrayerCategory category) => _CategoryBody(
          category: category,
          bookmarks: bookmarks,
          showCount: !isInMasterPane(context),
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }
}

class _CategoryBody extends StatelessWidget {
  const _CategoryBody({
    required this.category,
    required this.bookmarks,
    required this.showCount,
  });

  final PrayerCategory category;
  final Bookmarks bookmarks;
  final bool showCount;

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16 + MediaQuery.paddingOf(context).left,
        MediaQuery.paddingOf(context).top + (showCount ? 0 : 8),
        16 + MediaQuery.paddingOf(context).right,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        if (showCount) ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: SectionLabel('${category.prayerCount} vavaka · Malagasy'),
          ),
          Divider(height: 1, color: colors.dividerStrong),
        ],
        for (final (index, prayer) in category.prayers.indexed) ...[
          if (index > 0) const Divider(height: 1, indent: 8, endIndent: 8),
          PrayerRow(
            prayer: prayer,
            bookmarks: bookmarks,
            onTap: () => openPrayer(context, prayer.id),
          ),
        ],
      ],
    );
  }
}
