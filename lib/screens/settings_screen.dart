import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';

import '../copy.dart';
import '../data/font_size_store.dart';
import '../data/reader_font.dart';
import '../theme.dart';
import '../widgets/reader_font_picker.dart';
import '../widgets/section_label.dart';
import '../widgets/vavaka_app_bar.dart';

/// Release builds pass the version from scripts/version.sh. The default, for local runs,
/// stays in sync with `version` in pubspec.yaml (guarded by a test).
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.0.0');

class SettingsScreen extends HookWidget {
  const SettingsScreen({
    super.key,
    required this.fontSizeStore,
    this.sharedFontSize,
    required this.readerFont,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final FontSizeStore fontSizeStore;
  final ValueNotifier<double?>? sharedFontSize;
  final ReaderFontChoice readerFont;
  final ValueListenable<ThemeMode> themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  Widget build(BuildContext context) {
    final localFontSize = useState<double?>(null);
    final fontSize = sharedFontSize ?? localFontSize;
    useValueListenable(fontSize);
    final font = useValueListenable(readerFont);
    useEffect(() {
      if (sharedFontSize != null) return null;
      var active = true;
      fontSizeStore.loadFontSize().then((value) {
        if (active) fontSize.value = value;
      });
      return () => active = false;
    }, [fontSizeStore, sharedFontSize]);
    final selectedThemeMode = useValueListenable(themeMode);
    final colors = VavakaColors.of(context);
    final rowStyle = VavakaText.callout.copyWith(color: colors.text);

    return VavakaScaffold(
      appBar: VavakaAppBar(
        title: const PageTitle(Copy.settings),
        actions: [
          IconButton(
            tooltip: 'Vita',
            onPressed: () => Navigator.maybePop(context),
            icon: Icon(
              Icons.check,
              color: colors.text,
              size: navigationIconSize(context, appBarIconSize),
            ),
          ),
        ],
      ),
      body: (context) => fontSize.value == null || font == null
          ? const SizedBox.shrink()
          : ListView(
              padding: EdgeInsets.only(
                left: MediaQuery.paddingOf(context).left,
                top: 16 + MediaQuery.paddingOf(context).top,
                right: MediaQuery.paddingOf(context).right,
                bottom: MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                const _SectionHeader('Fisehoana', top: 0),
                Material(
                  color: colors.surface,
                  child: Column(
                    children: [
                      _ThemeSwitcher(
                        selected: selectedThemeMode,
                        onChanged: onThemeModeChanged,
                      ),
                      const Divider(height: 1, indent: 8, endIndent: 8),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Haben’ny soratry ny vavaka',
                                style: rowStyle,
                              ),
                            ),
                            Text(
                              fontSize.value!.round().toString(),
                              style: VavakaText.footnote.copyWith(
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Slider(
                        value: fontSize.value!,
                        min: FontSizeStore.minimumFontSize,
                        max: FontSizeStore.maximumFontSize,
                        divisions:
                            (FontSizeStore.maximumFontSize -
                                    FontSizeStore.minimumFontSize)
                                .round(),
                        label: fontSize.value!.round().toString(),
                        onChanged: (value) {
                          if (value == fontSize.value) return;
                          fontSize.value = value;
                          fontSizeStore.saveFontSize(value);
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        // As wide as the theme switcher.
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480),
                          child: SizedBox(
                            width: double.infinity,
                            child: ReaderFontPicker(readerFont),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                        child: Text(
                          'Ry Andriamanitro!',
                          style: TextStyle(
                            fontFamily: font.family,
                            fontSize: fontSize.value!,
                            color: colors.readerText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const _SectionHeader('App', top: 24),
                Material(
                  color: colors.surface,
                  child: Column(
                    children: [
                      // The policy covers the installed apps: a website's
                      // host also sees its visitors' requests.
                      if (!kIsWeb) ...[
                        ListTile(
                          title: Text(Copy.privacyPolicy, style: rowStyle),
                          trailing: Icon(
                            Icons.chevron_right,
                            color: colors.textSecondary,
                          ),
                          onTap: () => context.go('/settings/privacy'),
                        ),
                        const Divider(height: 1, indent: 8, endIndent: 8),
                      ],
                      ListTile(
                        title: Text('Dikan-teny', style: rowStyle),
                        trailing: Text(
                          appVersion,
                          style: VavakaText.footnote.copyWith(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _ThemeSwitcher extends StatelessWidget {
  const _ThemeSwitcher({required this.selected, required this.onChanged});

  final ThemeMode selected;
  final ValueChanged<ThemeMode> onChanged;

  static const _options = [
    (ThemeMode.system, 'Araka ny fitaovana', Icons.smartphone_outlined),
    (ThemeMode.light, 'Mazava', Icons.light_mode_outlined),
    (ThemeMode.dark, 'Maizina', Icons.dark_mode_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);

    Widget segment(ThemeMode mode, String label, IconData icon) {
      final active = mode == selected;
      return Expanded(
        flex: mode == ThemeMode.system ? 5 : 3,
        child: Semantics(
          button: true,
          selected: active,
          inMutuallyExclusiveGroup: true,
          // Eases the selection, not the colors, so it stays in step with the
          // theme's own fade.
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: active ? 1 : 0),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : kThemeAnimationDuration,
            builder: (context, t, _) {
              final foreground = Color.lerp(colors.text, colors.background, t);
              return Ink(
                color: Color.lerp(colors.surfaceRaised, colors.accentText, t),
                child: InkWell(
                  onTap: () => onChanged(mode),
                  child: Container(
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(6),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        Icon(icon, size: 18, color: foreground),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: VavakaText.footnote.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, minHeight: 48),
          child: Material(
            color: colors.surfaceRaised,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (mode, label, icon) in _options) ...[
                    if (mode != ThemeMode.system)
                      VerticalDivider(width: 1, color: colors.dividerStrong),
                    segment(mode, label, icon),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text, {required this.top});

  final String text;
  final double top;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, top, 16, 8),
      child: SectionLabel(text),
    );
  }
}
