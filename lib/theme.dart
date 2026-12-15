import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'widgets/history_transitions.dart';

/// Vavaka design tokens from the Figma "Foundations" frame.
@immutable
class VavakaColors extends ThemeExtension<VavakaColors> {
  const VavakaColors({
    required this.background,
    required this.surface,
    required this.surfaceRaised,
    required this.text,
    required this.readerText,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentText,
    required this.divider,
    required this.dividerStrong,
    required this.border,
    required this.tabSelected,
    required this.tabSelectedBackground,
  });

  static const light = VavakaColors(
    background: Color(0xFFF4ECDA),
    surface: Color(0xFFFBF6EA),
    surfaceRaised: Color(0xFFEFE3CC),
    text: Color(0xFF2A1B16),
    readerText: Color(0xFF1C1A29),
    textSecondary: Color(0xFF6E5B4C),
    textMuted: Color(0xFF807061),
    accent: Color(0xFFA9781F),
    accentText: Color(0xFF805B18),
    divider: Color(0xFFE4D6BD),
    dividerStrong: Color(0xFFD3C09F),
    border: Color(0xFFC9C4BC),
    // Darker than the Figma #8B5E3C so labels reach 4.5:1 on the highlight,
    // even with list text showing faintly through the tab bar.
    tabSelected: Color(0xFF6B4528),
    tabSelectedBackground: Color(0x1F8B5E3C),
  );

  static const dark = VavakaColors(
    background: Color(0xFF140E12),
    surface: Color(0xFF1E151B),
    surfaceRaised: Color(0xFF2A1F27),
    text: Color(0xFFF3EBDC),
    readerText: Color(0xFFDACEBA),
    textSecondary: Color(0xFFA99B8A),
    textMuted: Color(0xFF7A6C60),
    accent: Color(0xFFE3B24A),
    accentText: Color(0xFFE3B24A),
    divider: Color(0xFF2C2127),
    dividerStrong: Color(0xFF3A2C34),
    border: Color(0xFF3A2C34),
    tabSelected: Color(0xFFE3B24A),
    tabSelectedBackground: Color(0x1FE3B24A),
  );

  final Color background;
  final Color surface;
  final Color surfaceRaised;
  final Color text;
  final Color readerText;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;

  /// [accent] for text and buttons: dark enough for 4.5:1 (WCAG AA).
  final Color accentText;
  final Color divider;
  final Color dividerStrong;
  final Color border;
  final Color tabSelected;
  final Color tabSelectedBackground;

  static VavakaColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<VavakaColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  VavakaColors copyWith() => this;

  /// Blends every color, so they all fade with the rest of the theme.
  @override
  VavakaColors lerp(VavakaColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return VavakaColors(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      surfaceRaised: mix(surfaceRaised, other.surfaceRaised),
      text: mix(text, other.text),
      readerText: mix(readerText, other.readerText),
      textSecondary: mix(textSecondary, other.textSecondary),
      textMuted: mix(textMuted, other.textMuted),
      accent: mix(accent, other.accent),
      accentText: mix(accentText, other.accentText),
      divider: mix(divider, other.divider),
      dividerStrong: mix(dividerStrong, other.dividerStrong),
      border: mix(border, other.border),
      tabSelected: mix(tabSelected, other.tabSelected),
      tabSelectedBackground: mix(
        tabSelectedBackground,
        other.tabSelectedBackground,
      ),
    );
  }
}

const readingFont = 'Spectral';
const uiFont = 'HankenGrotesk';

/// Tall enough for two-line titles.
const appBarHeight = 64.0;

/// App bar glyphs, before the text size setting.
const appBarIconSize = 26.0;

ThemeData buildVavakaTheme(Brightness brightness) {
  final colors = brightness == Brightness.dark
      ? VavakaColors.dark
      : VavakaColors.light;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: colors.accent,
        brightness: brightness,
      ).copyWith(
        primary: colors.accentText,
        onPrimary: colors.background,
        surface: colors.background,
        onSurface: colors.text,
        onSurfaceVariant: colors.textSecondary,
        outline: colors.divider,
        outlineVariant: colors.divider,
      );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: uiFont,
    scaffoldBackgroundColor: colors.background,
    // Desktop (and desktop browsers) default to compact, 40 px controls;
    // keep touch-size targets everywhere.
    visualDensity: VisualDensity.standard,
    pageTransitionsTheme: kIsWeb
        ? PageTransitionsTheme(
            builders: {
              for (final MapEntry(:key, :value)
                  in const PageTransitionsTheme().builders.entries)
                key: HistoryAwareTransitionsBuilder(value),
            },
          )
        : null,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    // Every icon gets the same circle, easy to hit (WCAG 2.5.5). Text
    // labels can outgrow it at large text sizes.
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size.square(44)),
    ),
    extensions: [colors],
    dividerTheme: DividerThemeData(color: colors.divider, thickness: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      foregroundColor: colors.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      toolbarHeight: appBarHeight,
      titleTextStyle: VavakaText.barTitle.copyWith(color: colors.text),
      shape: Border(bottom: BorderSide(color: colors.border, width: 0.5)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.surface,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.black.withValues(alpha: 0.12),
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.divider),
      ),
      menuPadding: EdgeInsets.zero,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStatePropertyAll(colors.background),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? colors.accent
            : colors.surfaceRaised,
      ),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: colors.accent,
      inactiveTrackColor: colors.surfaceRaised,
      thumbColor: colors.text,
      activeTickMarkColor: Colors.transparent,
      inactiveTickMarkColor: Colors.transparent,
      trackHeight: 4,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Text styles from the Figma "Typography" frame. Colors come from
/// [VavakaColors] at the call site.
abstract final class VavakaText {
  static const title = TextStyle(
    fontFamily: readingFont,
    fontSize: 22,
    fontWeight: FontWeight.w600,
    height: 28 / 22,
  );
  static const rowTitle = TextStyle(
    fontFamily: readingFont,
    fontSize: 19,
    fontWeight: FontWeight.w500,
    height: 1.3,
  );
  static const attribution = TextStyle(
    fontFamily: readingFont,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    fontStyle: FontStyle.italic,
  );
  static const barTitle = TextStyle(
    fontFamily: uiFont,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 1.2,
  );
  static const barLabel = TextStyle(
    fontFamily: uiFont,
    fontSize: 17,
    fontWeight: FontWeight.w500,
    height: 1.2,
  );
  static const listItem = TextStyle(
    fontFamily: uiFont,
    fontSize: 18,
    height: 24 / 18,
  );
  static const callout = TextStyle(
    fontFamily: uiFont,
    fontSize: 15,
    height: 22 / 15,
  );
  static const action = TextStyle(
    fontFamily: uiFont,
    fontSize: 14,
    fontWeight: FontWeight.w500,
  );
  static const footnote = TextStyle(
    fontFamily: uiFont,
    fontSize: 13,
    height: 19 / 13,
  );
  static const caption = TextStyle(
    fontFamily: uiFont,
    fontSize: 12,
    fontWeight: FontWeight.w500,
  );
  static const overline = TextStyle(
    fontFamily: uiFont,
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.88,
  );
}

/// macOS, Windows or Linux, in the browser too: read from further away
/// than a phone.
bool get isDesktop =>
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.windows ||
    defaultTargetPlatform == TargetPlatform.linux;

/// Keep navigation glyphs within a 48 px target with 8 px padding.
double navigationIconSize(BuildContext context, double size) =>
    MediaQuery.textScalerOf(context).scale(size).clamp(size, 32.0);
