import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';

import 'data/bookmark_store.dart';
import 'data/font_size_store.dart';
import 'data/prayer_lists.dart';
import 'data/prayer_repository.dart';
import 'data/notification_scheduler.dart';
import 'data/prayer_sharer.dart';
import 'data/reader_font.dart';
import 'data/recent_store.dart';
import 'data/reminders.dart';
import 'data/theme_mode_store.dart';
import 'data/watch_sync.dart';
import 'platform/page_background.dart';
import 'platform/safe_area.dart';
import 'screens/category_detail_screen.dart';
import 'screens/category_list_screen.dart';
import 'screens/prayer_detail_screen.dart';
import 'screens/privacy_screen.dart';
import 'screens/reminders_screen.dart';
import 'screens/saved_prayers_screen.dart';
import 'screens/search_screen.dart';
import 'screens/settings_screen.dart';
import 'theme.dart';
import 'widgets/search_highlight.dart';
import 'widgets/split_view.dart';

class MyApp extends HookWidget {
  const MyApp({
    super.key,
    this.repository,
    this.bookmarkStore,
    this.recentStore,
    this.reminderStore,
    this.reminderScheduler,
    this.fontSizeStore,
    this.themeModeStore,
    this.initialThemeMode = ThemeMode.system,
    this.initialMasterPaneWidth,
    this.prayerSharer,
    this.initialLocation = '/',
  });

  final PrayerRepository? repository;
  final BookmarkStore? bookmarkStore;
  final RecentStore? recentStore;
  final ReminderStore? reminderStore;
  final ReminderScheduler? reminderScheduler;
  final FontSizeStore? fontSizeStore;
  final ThemeModeStore? themeModeStore;

  /// Theme for the first frame, so a saved dark theme doesn't flash light.
  final ThemeMode initialThemeMode;

  /// List pane width dragged in an earlier session, so it doesn't jump.
  final double? initialMasterPaneWidth;
  final PrayerSharer? prayerSharer;
  final String initialLocation;

  @override
  Widget build(BuildContext context) {
    final resolvedRepository = useMemoized(
      () => repository ?? PrayerRepository(),
      [repository],
    );
    final bookmarks = useMemoized(
      () => Bookmarks(bookmarkStore ?? SharedPreferencesBookmarkStore()),
      [bookmarkStore],
    );
    useEffect(() => bookmarks.dispose, [bookmarks]);
    final recentPrayers = useMemoized(
      () => RecentPrayers(recentStore ?? SharedPreferencesRecentStore()),
      [recentStore],
    );
    useEffect(() => recentPrayers.dispose, [recentPrayers]);
    final scheduler = useMemoized(
      () => reminderScheduler ?? LocalNotificationScheduler(),
      [reminderScheduler],
    );
    final reminders = useMemoized(
      () => Reminders(
        reminderStore ?? SharedPreferencesReminderStore(),
        scheduler,
      ),
      [reminderStore, scheduler],
    );
    useEffect(() => reminders.dispose, [reminders]);
    useEffect(() {
      if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return null;
      return WatchSync(bookmarks, recentPrayers, reminders).dispose;
    }, [bookmarks, recentPrayers, reminders]);
    final resolvedFontSizeStore = useMemoized(
      () => fontSizeStore ?? SharedPreferencesFontSizeStore(),
      [fontSizeStore],
    );
    final readerFontSize = useState<double?>(null);
    useEffect(() {
      var active = true;
      resolvedFontSizeStore.loadFontSize().then((value) {
        if (active) readerFontSize.value = value;
      });
      return () => active = false;
    }, [resolvedFontSizeStore]);
    final readerFont = useMemoized(ReaderFontChoice.new);
    useEffect(() => readerFont.dispose, [readerFont]);
    final resolvedThemeModeStore = useMemoized(
      () => themeModeStore ?? SharedPreferencesThemeModeStore(),
      [themeModeStore],
    );
    final themeMode = useState(initialThemeMode);
    useEffect(() {
      var active = true;
      resolvedThemeModeStore.loadThemeMode().then((value) {
        if (active) themeMode.value = value;
      });
      return () => active = false;
    }, [resolvedThemeModeStore]);
    final resolvedPrayerSharer = useMemoized(
      () => prayerSharer ?? const PlatformPrayerSharer(),
      [prayerSharer],
    );
    // Pushed pages, like the reader, put their path in the address bar too,
    // so a reload reopens them rather than the page below.
    GoRouter.optionURLReflectsImperativeAPIs = true;
    // The prayer open beside the list in wide windows. It is kept in the
    // address bar as ?prayer=, so a reload reopens it, and carried along
    // while browsing the list.
    final prayerSelection = useMemoized(() => ValueNotifier<String?>(null));
    useEffect(() => prayerSelection.dispose, [prayerSelection]);
    final searchHighlight = useMemoized(
      () => ValueNotifier<SearchHighlight?>(null),
    );
    useEffect(() => searchHighlight.dispose, [searchHighlight]);
    final addressRead = useRef(false);
    final router = useMemoized(
      () => GoRouter(
        initialLocation: initialLocation,
        // On web the address bar wins, so links and reloads keep their page.
        overridePlatformDefaultLocation: !kIsWeb,
        // The address opens a prayer on the first load (a reload or a
        // link); after that the open prayer decides it, since tabs come back
        // with the address they were left at.
        redirect: (context, state) {
          final uri = state.uri;
          final firstLoad = !addressRead.value;
          addressRead.value = true;
          if (uri.path.startsWith('/prayers/')) return null;
          final inAddress = uri.queryParameters['prayer'];
          if (firstLoad && inAddress != null) {
            prayerSelection.value = inAddress;
            return null;
          }
          final open = prayerSelection.value;
          if (inAddress == open) return null;
          final query = {...uri.queryParameters}..remove('prayer');
          if (open != null) query['prayer'] = open;
          return Uri(
            path: uri.path,
            queryParameters: query.isEmpty ? null : query,
          ).toString();
        },
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, shell) => AdaptiveShell(
              shell: shell,
              location: state.uri,
              selection: prayerSelection,
              searchHighlight: searchHighlight,
              initialMasterPaneWidth: initialMasterPaneWidth,
              readerBuilder: (prayerId, embedded, onBack) => PrayerDetailScreen(
                key: ValueKey(prayerId),
                repository: resolvedRepository,
                bookmarks: bookmarks,
                recentPrayers: recentPrayers,
                fontSizeStore: resolvedFontSizeStore,
                sharedFontSize: readerFontSize,
                readerFont: readerFont,
                prayerSharer: resolvedPrayerSharer,
                searchHighlight: searchHighlight,
                prayerId: prayerId,
                embedded: embedded,
                onBack: onBack,
              ),
            ),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/',
                    builder: (context, state) =>
                        CategoryListScreen(repository: resolvedRepository),
                    routes: [
                      GoRoute(
                        path: 'categories/:slug',
                        builder: (context, state) => CategoryDetailScreen(
                          repository: resolvedRepository,
                          bookmarks: bookmarks,
                          slug: state.pathParameters['slug']!,
                        ),
                      ),
                      GoRoute(
                        path: 'search',
                        builder: (context, state) => SearchScreen(
                          repository: resolvedRepository,
                          bookmarks: bookmarks,
                        ),
                      ),
                      GoRoute(
                        path: 'settings',
                        builder: (context, state) => SettingsScreen(
                          fontSizeStore: resolvedFontSizeStore,
                          sharedFontSize: readerFontSize,
                          readerFont: readerFont,
                          themeMode: themeMode,
                          onThemeModeChanged: (value) {
                            themeMode.value = value;
                            resolvedThemeModeStore.saveThemeMode(value);
                          },
                        ),
                        routes: [
                          GoRoute(
                            path: 'privacy',
                            builder: (context, state) => const PrivacyScreen(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/favorites',
                    builder: (context, state) => FavoritesScreen(
                      repository: resolvedRepository,
                      bookmarks: bookmarks,
                    ),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/recent',
                    builder: (context, state) => RecentScreen(
                      repository: resolvedRepository,
                      bookmarks: bookmarks,
                      recentPrayers: recentPrayers,
                    ),
                  ),
                ],
              ),
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: '/reminders',
                    builder: (context, state) => RemindersScreen(
                      reminders: reminders,
                      repository: resolvedRepository,
                    ),
                  ),
                ],
              ),
            ],
          ),
          // Outside the shell: the reader replaces the tab bar with its own
          // button for the text options.
          GoRoute(
            path: '/prayers/:id',
            builder: (context, state) => SingleDisplayPane(
              child: PrayerDetailScreen(
                repository: resolvedRepository,
                bookmarks: bookmarks,
                recentPrayers: recentPrayers,
                fontSizeStore: resolvedFontSizeStore,
                sharedFontSize: readerFontSize,
                readerFont: readerFont,
                prayerSharer: resolvedPrayerSharer,
                searchHighlight: searchHighlight,
                prayerId: state.pathParameters['id']!,
              ),
            ),
          ),
        ],
      ),
      [
        resolvedRepository,
        bookmarks,
        recentPrayers,
        reminders,
        resolvedFontSizeStore,
        resolvedThemeModeStore,
        resolvedPrayerSharer,
        initialLocation,
      ],
    );
    useEffect(() => router.dispose, [router]);
    useEffect(() {
      scheduler.onOpenPrayer((id) {
        searchHighlight.value = null;
        router.push('/prayers/$id');
      });
      return null;
    }, [scheduler, router]);
    // Windows schedules four weeks ahead, and Linux and web only while
    // running, so they renew at launch and whenever the app comes back to
    // the front.
    void renewReminders() {
      if (kIsWeb ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux) {
        reminders.reschedule().catchError(
          (Object e) => debugPrint('Reminder scheduling failed: $e'),
        );
      }
    }

    useEffect(() {
      renewReminders();
      return null;
    }, [reminders]);
    useOnAppLifecycleStateChange((_, state) {
      if (state == AppLifecycleState.resumed) renewReminders();
    });
    final lightTheme = useMemoized(() => buildVavakaTheme(Brightness.light));
    final darkTheme = useMemoized(() => buildVavakaTheme(Brightness.dark));
    final platformBrightness = usePlatformBrightness();
    final isDark = switch (themeMode.value) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system => platformBrightness == Brightness.dark,
    };
    useEffect(() {
      setPageBackground(
        isDark ? VavakaColors.dark.background : VavakaColors.light.background,
      );
      return null;
    }, [isDark]);

    return MaterialApp.router(
      title: 'Vavaka',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode.value,
      theme: lightTheme,
      darkTheme: darkTheme,
      routerConfig: router,
      // The UI and prayers are Malagasy, but Material only has English
      // strings, so the app locale stays English. Tell screen readers the
      // language here instead: this sets lang="mg" on the page content.
      // Web only: mobile and desktop screen readers have no Malagasy voice.
      // Web also supplies the safe-area padding and, in iOS browser tabs, the
      // toolbar and keyboard, which the engine reports as zero.
      builder: kIsWeb
          ? (context, child) => ValueListenableBuilder(
              valueListenable: browserInsets,
              child: Semantics(
                localeForSubtree: const Locale('mg'),
                container: true,
                child: child!,
              ),
              builder: (context, insets, app) {
                final mediaQuery = MediaQuery.of(context);
                // Take the larger of the engine's and the browser's value on
                // each side, and always wrap, so the tree keeps its shape.
                EdgeInsets larger(EdgeInsets a, EdgeInsets b) =>
                    EdgeInsets.fromLTRB(
                      max(a.left, b.left),
                      max(a.top, b.top),
                      max(a.right, b.right),
                      max(a.bottom, b.bottom),
                    );
                // The engine reports the keyboard in full-page mode, the
                // browser in embedded mode (iOS tabs).
                final keyboard = max(
                  mediaQuery.viewInsets.bottom,
                  insets.keyboard,
                );
                return MediaQuery(
                  data: mediaQuery.copyWith(
                    // Like native iOS, the keyboard covers the bottom inset.
                    padding: larger(
                      mediaQuery.padding,
                      insets.padding.copyWith(
                        bottom: max(0, insets.padding.bottom - keyboard),
                      ),
                    ),
                    viewPadding: larger(mediaQuery.viewPadding, insets.padding),
                    viewInsets: mediaQuery.viewInsets.copyWith(
                      bottom: keyboard,
                    ),
                  ),
                  child: app!,
                );
              },
            )
          : isDesktop
          ? (context, child) {
              // The type sizes come from the phone design, but a laptop
              // screen is read from about twice as far away, so desktop text
              // is enlarged on top of the system text size.
              final mediaQuery = MediaQuery.of(context);
              return MediaQuery(
                data: mediaQuery.copyWith(
                  textScaler: _DesktopTextScaler(mediaQuery.textScaler),
                ),
                child: child!,
              );
            }
          : null,
    );
  }
}

/// How much larger text is on macOS, Windows and Linux than on phones.
const desktopTextScale = 1.15;

/// Enlarges whatever the system text size gives by [desktopTextScale],
/// keeping its curve (Apple platforms scale large text less than small).
class _DesktopTextScaler extends TextScaler {
  const _DesktopTextScaler(this.system);

  final TextScaler system;

  @override
  double scale(double fontSize) => system.scale(fontSize) * desktopTextScale;

  @override
  @Deprecated('Use scale() instead.')
  double get textScaleFactor => scale(14) / 14;

  @override
  bool operator ==(Object other) =>
      other is _DesktopTextScaler && other.system == system;

  @override
  int get hashCode => Object.hash(system, desktopTextScale);
}
