import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../copy.dart';
import '../data/models/prayer_category.dart';
import '../data/prayer_lists.dart';
import '../data/prayer_repository.dart';
import '../theme.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_message.dart';
import '../widgets/prayer_row.dart';
import '../widgets/search_highlight.dart';
import '../widgets/section_label.dart';
import '../widgets/split_view.dart';
import '../widgets/vavaka_app_bar.dart';
import 'dart:async';

class SearchScreen extends HookWidget {
  const SearchScreen({
    super.key,
    required this.repository,
    required this.bookmarks,
  });

  final PrayerRepository repository;
  final Bookmarks bookmarks;

  @override
  Widget build(BuildContext context) {
    final query = useState('');
    final debouncedQuery = useState('');
    final snapshot = useFuture(
      useMemoized(repository.loadCategories, [repository]),
    );
    useEffect(() {
      final timer = Timer(
        const Duration(milliseconds: 300),
        () => debouncedQuery.value = query.value,
      );
      return timer.cancel;
    }, [query.value]);
    final focusNode = useFocusNode();
    // Browsers may only open the keyboard right after a tap, and desktops have
    // none to wait for.
    final autofocus = kIsWeb || isDesktop;
    // The keyboard resizes the whole app on every frame it slides in, so it
    // waits for the page transition, or both stutter.
    useEffect(() {
      if (autofocus) return null;
      Animation<double>? transition;
      void focusWhenShown(AnimationStatus status) {
        if (!status.isCompleted) return;
        transition?.removeStatusListener(focusWhenShown);
        // Unless a reminder has opened a prayer over the app meanwhile.
        final shell = Navigator.of(context).context;
        if (ModalRoute.isCurrentOf(shell) ?? true) focusNode.requestFocus();
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        transition = ModalRoute.of(context)?.animation
          ?..addStatusListener(focusWhenShown);
        focusWhenShown(transition?.status ?? AnimationStatus.completed);
      });
      return () => transition?.removeStatusListener(focusWhenShown);
    }, [focusNode, autofocus]);
    final colors = VavakaColors.of(context);

    return Scaffold(
      appBar: VavakaAppBar(
        leading: BackAction(onPressed: () => Navigator.maybePop(context)),
        title: const PageTitle(Copy.searchPrayers),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              16 + MediaQuery.paddingOf(context).left,
              16,
              16 + MediaQuery.paddingOf(context).right,
              8,
            ),
            child: TextField(
              focusNode: focusNode,
              autofocus: autofocus,
              style: VavakaText.callout.copyWith(color: colors.text),
              decoration: InputDecoration(
                hintText: Copy.searchPrayers,
                hintStyle: TextStyle(color: colors.textMuted),
                prefixIcon: Icon(Icons.search, color: colors.textMuted),
                filled: true,
                fillColor: colors.surfaceRaised,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (value) => query.value = value,
            ),
          ),
          Expanded(
            child: switch (snapshot) {
              AsyncSnapshot(:final error?) => ErrorMessage(error: error),
              AsyncSnapshot(data: final List<PrayerCategory> categories) =>
                _Results(
                  categories: categories,
                  bookmarks: bookmarks,
                  query: debouncedQuery.value.trim(),
                ),
              _ => const SizedBox.shrink(),
            },
          ),
        ],
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({
    required this.categories,
    required this.bookmarks,
    required this.query,
  });

  final List<PrayerCategory> categories;
  final Bookmarks bookmarks;
  final String query;

  @override
  Widget build(BuildContext context) {
    final pattern = searchPattern(query);
    if (pattern == null) {
      return const EmptyState(icon: Icons.search, message: Copy.searchPrompt);
    }

    final matches = [
      for (final category in categories)
        for (final prayer in category.prayers)
          if (pattern.hasMatch(prayer.fullTitle) ||
              pattern.hasMatch(prayer.author) ||
              pattern.hasMatch(prayer.plainText))
            (prayer, category.name),
    ];
    if (matches.isEmpty) {
      return const EmptyState(icon: Icons.search_off, message: Copy.noResults);
    }

    return ListView.separated(
      padding: EdgeInsets.fromLTRB(
        16 + MediaQuery.paddingOf(context).left,
        8,
        16 + MediaQuery.paddingOf(context).right,
        16 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: matches.length + 1,
      separatorBuilder: (context, index) => index == 0
          ? const SizedBox(height: 8)
          : const Divider(height: 1, indent: 8, endIndent: 8),
      itemBuilder: (context, index) {
        if (index == 0) return SectionLabel('Valiny ${matches.length}');
        final (prayer, categoryName) = matches[index - 1];
        return PrayerRow(
          prayer: prayer,
          bookmarks: bookmarks,
          categoryName: categoryName,
          highlight: pattern,
          onTap: () => openPrayer(context, prayer.id, query: query),
        );
      },
    );
  }
}
