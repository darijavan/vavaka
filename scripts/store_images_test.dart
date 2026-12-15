// Renders the Google Play images from the app itself into store/play/images.
// Run it through scripts/store_images.sh, which converts them for Play.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vavaka/app.dart';
import 'package:vavaka/data/bookmark_store.dart';
import 'package:vavaka/data/prayer_repository.dart';
import 'package:vavaka/data/recent_store.dart';
import 'package:vavaka/data/reminders.dart';
import 'package:vavaka/theme.dart';
import 'package:vavaka/widgets/prayer_row.dart';

class _NoScheduler implements ReminderScheduler {
  @override
  void onOpenPrayer(void Function(String prayerId) open) {}

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> schedule(List<Reminder> reminders) async {}
}

Future<void> _loadFonts() async {
  Future<void> load(String family, Iterable<File> files) {
    final loader = FontLoader(family);
    for (final file in files) {
      loader.addFont(
        Future.value(ByteData.sublistView(file.readAsBytesSync())),
      );
    }
    return loader.load();
  }

  final fonts = Directory('assets/fonts').listSync().whereType<File>();
  for (final family in [uiFont, readingFont]) {
    await load(
      family,
      fonts.where(
        (f) =>
            f.uri.pathSegments.last.startsWith('$family-') &&
            f.path.endsWith('.ttf'),
      ),
    );
  }
  await load('MaterialIcons', [
    File(
      '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
    ),
  ]);
}

void main() {
  const out = '../store/play/images';
  const phone = (size: Size(1080, 1920), ratio: 2.625);
  const tablet = (size: Size(1920, 1080), ratio: 1.5);

  setUpAll(_loadFonts);
  setUp(rootBundle.clear);

  void shot(
    String name,
    ({Size size, double ratio}) device,
    String location, {
    ThemeMode theme = ThemeMode.light,
    String? search,
  }) {
    testWidgets(name, (tester) async {
      tester.view
        ..physicalSize = device.size
        ..devicePixelRatio = device.ratio;
      addTearDown(tester.view.reset);
      final repository = PrayerRepository();
      final titles = (await tester.runAsync(() async {
        final categories = await repository.loadCategories();
        return {
          for (final category in categories)
            for (final prayer in category.prayers) prayer.id: prayer.title,
        };
      }))!;
      Reminder reminder(int hour, int minute, String label, String id) =>
          Reminder(
            hour: hour,
            minute: minute,
            label: label,
            prayer: (id: id, title: titles[id]!),
          );
      // ignore: invalid_use_of_visible_for_testing_member, this is a test.
      SharedPreferences.setMockInitialValues({
        'theme_mode': theme.name,
        SharedPreferencesBookmarkStore.preferenceKey: [
          'ankizy-01',
          'fahasitranana-01',
          'firaisankina-02',
          'maraina-01',
          'takelak-i-ahmad-01',
        ],
        SharedPreferencesRecentStore.preferenceKey: ['maraina-01'],
        SharedPreferencesReminderStore.preferenceKey: [
          reminder(6, 0, 'Vavaka ny maraina', 'maraina-01').encode(),
          reminder(20, 0, 'Vavaka ny hariva', 'hariva-01').encode(),
        ],
      });
      await tester.pumpWidget(
        MyApp(
          repository: repository,
          reminderScheduler: _NoScheduler(),
          initialThemeMode: theme,
          initialLocation: location,
        ),
      );
      Future<void> settle() async {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 500)),
        );
        await tester.pumpAndSettle();
      }

      await settle();
      await settle(); // The reader loads its category name after the prayer.
      if (search != null) {
        await tester.enterText(find.byType(TextField), search);
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pump(); // Starts the search delay.
        await tester.pump(const Duration(seconds: 1));
        await settle();
        expect(find.byType(PrayerRow), findsWidgets);
      }
      await expectLater(
        find.byType(MyApp),
        matchesGoldenFile('$out/$name.png'),
      );
    });
  }

  shot('phone-1-categories', phone, '/');
  shot('phone-2-reader', phone, '/prayers/maraina-01');
  shot('phone-3-prayers', phone, '/categories/fiarovana');
  shot('phone-4-search', phone, '/search', search: 'fahazavana');
  shot('phone-5-reminders', phone, '/reminders');
  shot(
    'phone-6-reader-dark',
    phone,
    '/prayers/takelak-i-ahmad-01',
    theme: ThemeMode.dark,
  );
  shot('tablet-1-reader', tablet, '/?prayer=maraina-01');
  shot('tablet-2-prayers', tablet, '/categories/fiarovana?prayer=fiarovana-01');
  shot('tablet-3-saved', tablet, '/favorites?prayer=firaisankina-02');
  shot(
    'tablet-4-reader-dark',
    tablet,
    '/?prayer=takelak-i-ahmad-01',
    theme: ThemeMode.dark,
  );

  testWidgets('feature-graphic', (tester) async {
    tester.view
      ..physicalSize = const Size(1024, 500)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const background = Color(0xFF59343F); // The app icon's.
    final logo = MemoryImage(
      File('assets/icon/foreground.png').readAsBytesSync(),
    );
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ColoredBox(
          color: background,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                left: 470,
                top: -175,
                width: 850,
                height: 850,
                child: Image(image: logo),
              ),
              const Positioned(
                left: 96,
                top: 0,
                bottom: 0,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Vavaka',
                      style: TextStyle(
                        fontFamily: readingFont,
                        fontWeight: FontWeight.w600,
                        fontSize: 112,
                        height: 1.1,
                        color: Color(0xFFF4ECDA),
                      ),
                    ),
                    Text(
                      'Bahá’í',
                      style: TextStyle(
                        fontFamily: readingFont,
                        fontStyle: FontStyle.italic,
                        fontSize: 56,
                        height: 1.2,
                        color: Color(0xFFE5F967),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => precacheImage(logo, tester.element(find.byType(Image))),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(ColoredBox),
      matchesGoldenFile('$out/feature-graphic.png'),
    );
  });

  testWidgets('icon-512', (tester) async {
    tester.view
      ..physicalSize = const Size(512, 512)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final icon = MemoryImage(File('assets/icon/icon.png').readAsBytesSync());
    await tester.pumpWidget(
      Image(image: icon, filterQuality: FilterQuality.medium),
    );
    await tester.runAsync(
      () => precacheImage(icon, tester.element(find.byType(Image))),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(Image),
      matchesGoldenFile('$out/icon-512.png'),
    );
  });
}
