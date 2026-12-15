import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';

import '../copy.dart';
import '../data/models/prayer_category.dart';
import '../data/prayer_repository.dart';
import '../theme.dart';
import '../widgets/error_message.dart';
import '../widgets/split_view.dart';
import '../widgets/vavaka_app_bar.dart';

class CategoryListScreen extends HookWidget {
  const CategoryListScreen({super.key, required this.repository});

  final PrayerRepository repository;

  @override
  Widget build(BuildContext context) {
    final retryAttempt = useState(0);
    final future = useMemoized(repository.loadCategories, [
      repository,
      retryAttempt.value,
    ]);
    final snapshot = useFuture(future);
    final colors = VavakaColors.of(context);

    final settingsButton = IconButton(
      tooltip: Copy.settings,
      onPressed: () => context.go('/settings'),
      icon: Icon(
        Icons.settings_outlined,
        size: navigationIconSize(context, appBarIconSize),
      ),
    );
    final searchButton = IconButton(
      tooltip: Copy.searchPrayers,
      onPressed: () => context.go('/search'),
      icon: Icon(
        Icons.search,
        size: navigationIconSize(context, appBarIconSize),
      ),
    );

    return VavakaScaffold(
      appBar: isInMasterPane(context)
          ? VavakaAppBar(
              title: const BrandLockup(),
              actions: [searchButton, settingsButton],
            )
          : VavakaAppBar(
              leading: Padding(
                padding: const EdgeInsetsDirectional.only(start: 12),
                child: settingsButton,
              ),
              title: const BrandLockup(),
              actions: [searchButton],
            ),
      body: (context) => switch (snapshot) {
        AsyncSnapshot(:final error?) => ErrorMessage(
          error: error,
          onRetry: () => retryAttempt.value++,
        ),
        AsyncSnapshot(data: final List<PrayerCategory> categories) =>
          ListView.separated(
            padding: EdgeInsets.fromLTRB(
              12 + MediaQuery.paddingOf(context).left,
              MediaQuery.paddingOf(context).top,
              12 + MediaQuery.paddingOf(context).right,
              MediaQuery.paddingOf(context).bottom,
            ),
            itemCount: categories.length,
            separatorBuilder: (context, index) =>
                const Divider(height: 1, indent: 8, endIndent: 8),
            itemBuilder: (context, index) {
              final category = categories[index];
              return InkWell(
                onTap: () => context.go('/categories/${category.slug}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 14,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          category.name,
                          style: VavakaText.listItem.copyWith(
                            color: colors.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${category.prayerCount}',
                        style: VavakaText.footnote.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        _ => const SizedBox.shrink(),
      },
    );
  }
}
