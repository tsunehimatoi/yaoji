import 'package:flutter/material.dart';

enum AppThemePreset {
  deepSpace(Icons.auto_awesome_rounded),
  xuanPaper(Icons.menu_book_rounded),
  purpleCelestial(Icons.stars_rounded),
  jadeBamboo(Icons.eco_rounded),
  solarFlare(Icons.wb_sunny_rounded),
  monokai(Icons.terminal_rounded),
  nord(Icons.ac_unit_rounded),
  solarized(Icons.light_mode_rounded),
  tokyoNight(Icons.nights_stay_rounded),
  highContrast(Icons.contrast_rounded);

  const AppThemePreset(this.icon);
  final IconData icon;
}

class AppColors {
  static const night = Color(0xFF071421);
  static const nightElevated = Color(0xFF0D2234);
  static const nightCard = Color(0xFF112A3E);
  static const cream = Color(0xFFF5F0E6);
  static const ink = Color(0xFF17252D);
  static const sun = Color(0xFFFFC766);
  static const moon = Color(0xFFA6D7E8);
  static const teal = Color(0xFF64D2C8);
  static const warning = Color(0xFFFF9D69);
}

class AstroThemeExtension extends ThemeExtension<AstroThemeExtension> {
  const AstroThemeExtension({
    required this.sunColor,
    required this.moonColor,
    required this.accentGlow,
    required this.badgeColor,
    required this.cardBorder,
    required this.visualizerBg,
    required this.preset,
  });

  final Color sunColor;
  final Color moonColor;
  final Color accentGlow;
  final Color badgeColor;
  final Color cardBorder;
  final Color visualizerBg;
  final AppThemePreset preset;

  static AstroThemeExtension defaultFor(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    return AstroThemeExtension(
      sunColor: dark ? const Color(0xFFFFC766) : const Color(0xFFD97706),
      moonColor: dark ? const Color(0xFFA6D7E8) : const Color(0xFF357ABD),
      accentGlow: dark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
      badgeColor: dark ? const Color(0xFF112A3E) : const Color(0xFFE2E9F0),
      cardBorder: dark ? const Color(0xFF29475A) : const Color(0xFFCBD5E1),
      visualizerBg: dark ? const Color(0xFF050F1A) : const Color(0xFFE8EEF5),
      preset: AppThemePreset.deepSpace,
    );
  }

  @override
  AstroThemeExtension copyWith({
    Color? sunColor,
    Color? moonColor,
    Color? accentGlow,
    Color? badgeColor,
    Color? cardBorder,
    Color? visualizerBg,
    AppThemePreset? preset,
  }) {
    return AstroThemeExtension(
      sunColor: sunColor ?? this.sunColor,
      moonColor: moonColor ?? this.moonColor,
      accentGlow: accentGlow ?? this.accentGlow,
      badgeColor: badgeColor ?? this.badgeColor,
      cardBorder: cardBorder ?? this.cardBorder,
      visualizerBg: visualizerBg ?? this.visualizerBg,
      preset: preset ?? this.preset,
    );
  }

  @override
  AstroThemeExtension lerp(
    ThemeExtension<AstroThemeExtension>? other,
    double t,
  ) {
    if (other is! AstroThemeExtension) return this;
    return AstroThemeExtension(
      sunColor: Color.lerp(sunColor, other.sunColor, t)!,
      moonColor: Color.lerp(moonColor, other.moonColor, t)!,
      accentGlow: Color.lerp(accentGlow, other.accentGlow, t)!,
      badgeColor: Color.lerp(badgeColor, other.badgeColor, t)!,
      cardBorder: Color.lerp(cardBorder, other.cardBorder, t)!,
      visualizerBg: Color.lerp(visualizerBg, other.visualizerBg, t)!,
      preset: t < 0.5 ? preset : other.preset,
    );
  }
}

extension AstroThemeContext on BuildContext {
  AstroThemeExtension get astroTheme =>
      Theme.of(this).extension<AstroThemeExtension>() ??
      AstroThemeExtension.defaultFor(Theme.of(this).brightness);
}

class _ThemePalette {
  const _ThemePalette({
    required this.scaffold,
    required this.surface,
    required this.surfaceLow,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.surfaceContainerHighest,
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.secondary,
    required this.onSecondary,
    required this.secondaryContainer,
    required this.onSecondaryContainer,
    required this.tertiary,
    required this.onTertiary,
    required this.error,
    required this.onError,
    required this.errorContainer,
    required this.onErrorContainer,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.outline,
    required this.outlineVariant,
    required this.sun,
    required this.moon,
    required this.visualizer,
  });

  final Color scaffold;
  final Color surface;
  final Color surfaceLow;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color surfaceContainerHighest;
  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color secondary;
  final Color onSecondary;
  final Color secondaryContainer;
  final Color onSecondaryContainer;
  final Color tertiary;
  final Color onTertiary;
  final Color error;
  final Color onError;
  final Color errorContainer;
  final Color onErrorContainer;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color outline;
  final Color outlineVariant;
  final Color sun;
  final Color moon;
  final Color visualizer;
}

_ThemePalette _editorPalette({
  required bool dark,
  required Color scaffold,
  required Color surface,
  required Color primary,
  required Color secondary,
  required Color tertiary,
  required Color onSurface,
  required Color onSurfaceVariant,
  required Color outline,
  required Color sun,
  required Color moon,
  required Color visualizer,
}) {
  Color layer(double opacity) =>
      Color.alphaBlend(onSurface.withValues(alpha: opacity), surface);
  Color container(Color color, double opacity) =>
      Color.alphaBlend(color.withValues(alpha: opacity), surface);
  Color readableOn(Color color) =>
      color.computeLuminance() > 0.42 ? const Color(0xFF111111) : Colors.white;

  final primaryContainer = container(primary, dark ? 0.24 : 0.16);
  final secondaryContainer = container(secondary, dark ? 0.22 : 0.14);
  const darkError = Color(0xFFFF7B72);
  const lightError = Color(0xFFB42318);
  final error = dark ? darkError : lightError;
  final errorContainer = container(error, dark ? 0.24 : 0.12);

  return _ThemePalette(
    scaffold: scaffold,
    surface: surface,
    surfaceLow: layer(dark ? 0.025 : 0.018),
    surfaceContainer: layer(dark ? 0.055 : 0.035),
    surfaceContainerHigh: layer(dark ? 0.085 : 0.06),
    surfaceContainerHighest: layer(dark ? 0.12 : 0.09),
    primary: primary,
    onPrimary: readableOn(primary),
    primaryContainer: primaryContainer,
    onPrimaryContainer: onSurface,
    secondary: secondary,
    onSecondary: readableOn(secondary),
    secondaryContainer: secondaryContainer,
    onSecondaryContainer: onSurface,
    tertiary: tertiary,
    onTertiary: readableOn(tertiary),
    error: error,
    onError: readableOn(error),
    errorContainer: errorContainer,
    onErrorContainer: onSurface,
    onSurface: onSurface,
    onSurfaceVariant: onSurfaceVariant,
    outline: outline,
    outlineVariant: Color.alphaBlend(
      outline.withValues(alpha: dark ? 0.42 : 0.28),
      surface,
    ),
    sun: sun,
    moon: moon,
    visualizer: visualizer,
  );
}

_ThemePalette _paletteFor(AppThemePreset preset, {required bool dark}) {
  switch (preset) {
    case AppThemePreset.deepSpace:
      // VS Code Dark+ / Light+: neutral editor chrome and a crisp blue focus.
      return dark
          ? const _ThemePalette(
              scaffold: Color(0xFF0D0D0D),
              surface: Color(0xFF121212),
              surfaceLow: Color(0xFF161616),
              surfaceContainer: Color(0xFF1B1B1B),
              surfaceContainerHigh: Color(0xFF222222),
              surfaceContainerHighest: Color(0xFF2A2A2A),
              primary: Color(0xFF4FC1FF),
              onPrimary: Color(0xFF00344A),
              primaryContainer: Color(0xFF003E5C),
              onPrimaryContainer: Color(0xFFBDEAFF),
              secondary: Color(0xFFC586C0),
              onSecondary: Color(0xFF3A1136),
              secondaryContainer: Color(0xFF563151),
              onSecondaryContainer: Color(0xFFFFD7FA),
              tertiary: Color(0xFF4EC9B0),
              onTertiary: Color(0xFF00382F),
              error: Color(0xFFF48771),
              onError: Color(0xFF4A0A00),
              errorContainer: Color(0xFF5A1D16),
              onErrorContainer: Color(0xFFFFDAD3),
              onSurface: Color(0xFFD4D4D4),
              onSurfaceVariant: Color(0xFFA9A9A9),
              outline: Color(0xFF6A6A6A),
              outlineVariant: Color(0xFF363636),
              sun: Color(0xFFDCDCAA),
              moon: Color(0xFF9CDCFE),
              visualizer: Color(0xFF080808),
            )
          : const _ThemePalette(
              scaffold: Color(0xFFF3F3F3),
              surface: Color(0xFFFFFFFF),
              surfaceLow: Color(0xFFF8F8F8),
              surfaceContainer: Color(0xFFF3F3F3),
              surfaceContainerHigh: Color(0xFFEDEDED),
              surfaceContainerHighest: Color(0xFFE5E5E5),
              primary: Color(0xFF0066B8),
              onPrimary: Color(0xFFFFFFFF),
              primaryContainer: Color(0xFFD6EBFF),
              onPrimaryContainer: Color(0xFF003B63),
              secondary: Color(0xFF7A3E75),
              onSecondary: Color(0xFFFFFFFF),
              secondaryContainer: Color(0xFFF8D8F4),
              onSecondaryContainer: Color(0xFF30102D),
              tertiary: Color(0xFF16825D),
              onTertiary: Color(0xFFFFFFFF),
              error: Color(0xFFA1260D),
              onError: Color(0xFFFFFFFF),
              errorContainer: Color(0xFFFFDAD2),
              onErrorContainer: Color(0xFF3D0700),
              onSurface: Color(0xFF1F1F1F),
              onSurfaceVariant: Color(0xFF616161),
              outline: Color(0xFF767676),
              outlineVariant: Color(0xFFD4D4D4),
              sun: Color(0xFF9A6700),
              moon: Color(0xFF0451A5),
              visualizer: Color(0xFFE8E8E8),
            );

    case AppThemePreset.xuanPaper:
      return dark
          ? const _ThemePalette(
              scaffold: Color(0xFF171513),
              surface: Color(0xFF1D1A17),
              surfaceLow: Color(0xFF211E1A),
              surfaceContainer: Color(0xFF28241F),
              surfaceContainerHigh: Color(0xFF312C26),
              surfaceContainerHighest: Color(0xFF3A342D),
              primary: Color(0xFFF08C73),
              onPrimary: Color(0xFF4C1208),
              primaryContainer: Color(0xFF672418),
              onPrimaryContainer: Color(0xFFFFDBD2),
              secondary: Color(0xFF9CB7C6),
              onSecondary: Color(0xFF0B3442),
              secondaryContainer: Color(0xFF244653),
              onSecondaryContainer: Color(0xFFD1ECFA),
              tertiary: Color(0xFFA8C7A0),
              onTertiary: Color(0xFF173817),
              error: Color(0xFFFFB4A8),
              onError: Color(0xFF690003),
              errorContainer: Color(0xFF7E2D27),
              onErrorContainer: Color(0xFFFFDAD4),
              onSurface: Color(0xFFEAE1D5),
              onSurfaceVariant: Color(0xFFC1B5A6),
              outline: Color(0xFF8C8174),
              outlineVariant: Color(0xFF4B443B),
              sun: Color(0xFFE8B86D),
              moon: Color(0xFFAFC6D7),
              visualizer: Color(0xFF100E0C),
            )
          : const _ThemePalette(
              scaffold: Color(0xFFF3EDE2),
              surface: Color(0xFFFFFCF6),
              surfaceLow: Color(0xFFFAF5EC),
              surfaceContainer: Color(0xFFF6F0E6),
              surfaceContainerHigh: Color(0xFFEDE4D6),
              surfaceContainerHighest: Color(0xFFE4D8C8),
              primary: Color(0xFFAA3F2B),
              onPrimary: Color(0xFFFFFFFF),
              primaryContainer: Color(0xFFFFDAD1),
              onPrimaryContainer: Color(0xFF3E0600),
              secondary: Color(0xFF496779),
              onSecondary: Color(0xFFFFFFFF),
              secondaryContainer: Color(0xFFCEE7F4),
              onSecondaryContainer: Color(0xFF102F3D),
              tertiary: Color(0xFF476644),
              onTertiary: Color(0xFFFFFFFF),
              error: Color(0xFFBA1A1A),
              onError: Color(0xFFFFFFFF),
              errorContainer: Color(0xFFFFDAD6),
              onErrorContainer: Color(0xFF410002),
              onSurface: Color(0xFF28231E),
              onSurfaceVariant: Color(0xFF665E54),
              outline: Color(0xFF7E7468),
              outlineVariant: Color(0xFFD3C8B9),
              sun: Color(0xFF9B6500),
              moon: Color(0xFF496779),
              visualizer: Color(0xFFE9E0D2),
            );

    case AppThemePreset.purpleCelestial:
      // Dracula's ink, comment purple, cyan, green and warm yellow.
      return dark
          ? const _ThemePalette(
              scaffold: Color(0xFF21222C),
              surface: Color(0xFF282A36),
              surfaceLow: Color(0xFF2C2E3B),
              surfaceContainer: Color(0xFF30323F),
              surfaceContainerHigh: Color(0xFF383A4A),
              surfaceContainerHighest: Color(0xFF44475A),
              primary: Color(0xFFBD93F9),
              onPrimary: Color(0xFF2D124A),
              primaryContainer: Color(0xFF4D356A),
              onPrimaryContainer: Color(0xFFE8D8FF),
              secondary: Color(0xFF8BE9FD),
              onSecondary: Color(0xFF00363D),
              secondaryContainer: Color(0xFF124B54),
              onSecondaryContainer: Color(0xFFB8F2FF),
              tertiary: Color(0xFF50FA7B),
              onTertiary: Color(0xFF003916),
              error: Color(0xFFFF6E7B),
              onError: Color(0xFF51000E),
              errorContainer: Color(0xFF6C1521),
              onErrorContainer: Color(0xFFFFD9DC),
              onSurface: Color(0xFFF8F8F2),
              onSurfaceVariant: Color(0xFFC7C7D1),
              outline: Color(0xFF8B8D9F),
              outlineVariant: Color(0xFF44475A),
              sun: Color(0xFFF1FA8C),
              moon: Color(0xFF8BE9FD),
              visualizer: Color(0xFF191A22),
            )
          : const _ThemePalette(
              scaffold: Color(0xFFF3F1F7),
              surface: Color(0xFFFFFBFF),
              surfaceLow: Color(0xFFFAF7FC),
              surfaceContainer: Color(0xFFF4F0F8),
              surfaceContainerHigh: Color(0xFFECE7F1),
              surfaceContainerHighest: Color(0xFFE3DDEA),
              primary: Color(0xFF6F42A7),
              onPrimary: Color(0xFFFFFFFF),
              primaryContainer: Color(0xFFEAD7FF),
              onPrimaryContainer: Color(0xFF2B0052),
              secondary: Color(0xFF006878),
              onSecondary: Color(0xFFFFFFFF),
              secondaryContainer: Color(0xFFA9EDFA),
              onSecondaryContainer: Color(0xFF002026),
              tertiary: Color(0xFF16733A),
              onTertiary: Color(0xFFFFFFFF),
              error: Color(0xFFB3263E),
              onError: Color(0xFFFFFFFF),
              errorContainer: Color(0xFFFFD9DE),
              onErrorContainer: Color(0xFF40000B),
              onSurface: Color(0xFF24212A),
              onSurfaceVariant: Color(0xFF655F6B),
              outline: Color(0xFF7B7481),
              outlineVariant: Color(0xFFD0C8D6),
              sun: Color(0xFF936B00),
              moon: Color(0xFF00677A),
              visualizer: Color(0xFFE9E3EF),
            );

    case AppThemePreset.jadeBamboo:
      return dark
          ? const _ThemePalette(
              scaffold: Color(0xFF0D1713),
              surface: Color(0xFF111C17),
              surfaceLow: Color(0xFF15221C),
              surfaceContainer: Color(0xFF192820),
              surfaceContainerHigh: Color(0xFF21342A),
              surfaceContainerHighest: Color(0xFF2A4034),
              primary: Color(0xFF6EDC9A),
              onPrimary: Color(0xFF00391D),
              primaryContainer: Color(0xFF15552F),
              onPrimaryContainer: Color(0xFFABF6C5),
              secondary: Color(0xFFA8C7A0),
              onSecondary: Color(0xFF173817),
              secondaryContainer: Color(0xFF2D4F2C),
              onSecondaryContainer: Color(0xFFC3E3BA),
              tertiary: Color(0xFF7CD5CF),
              onTertiary: Color(0xFF003735),
              error: Color(0xFFFFB4AB),
              onError: Color(0xFF690005),
              errorContainer: Color(0xFF7D2C27),
              onErrorContainer: Color(0xFFFFDAD6),
              onSurface: Color(0xFFDDE9E0),
              onSurfaceVariant: Color(0xFFB4C2B8),
              outline: Color(0xFF829188),
              outlineVariant: Color(0xFF3B4B41),
              sun: Color(0xFFE4CC62),
              moon: Color(0xFF91DDD7),
              visualizer: Color(0xFF08100D),
            )
          : const _ThemePalette(
              scaffold: Color(0xFFF1F7F2),
              surface: Color(0xFFFCFFFC),
              surfaceLow: Color(0xFFF7FBF7),
              surfaceContainer: Color(0xFFF0F6F1),
              surfaceContainerHigh: Color(0xFFE5EEE7),
              surfaceContainerHighest: Color(0xFFD9E6DC),
              primary: Color(0xFF126C3B),
              onPrimary: Color(0xFFFFFFFF),
              primaryContainer: Color(0xFFAAF4C3),
              onPrimaryContainer: Color(0xFF00210E),
              secondary: Color(0xFF476644),
              onSecondary: Color(0xFFFFFFFF),
              secondaryContainer: Color(0xFFC9EBC2),
              onSecondaryContainer: Color(0xFF062108),
              tertiary: Color(0xFF006A66),
              onTertiary: Color(0xFFFFFFFF),
              error: Color(0xFFBA1A1A),
              onError: Color(0xFFFFFFFF),
              errorContainer: Color(0xFFFFDAD6),
              onErrorContainer: Color(0xFF410002),
              onSurface: Color(0xFF19221B),
              onSurfaceVariant: Color(0xFF59645B),
              outline: Color(0xFF6F7A71),
              outlineVariant: Color(0xFFC2CEC4),
              sun: Color(0xFF8B7200),
              moon: Color(0xFF00716C),
              visualizer: Color(0xFFE4EDE6),
            );

    case AppThemePreset.solarFlare:
      return dark
          ? const _ThemePalette(
              scaffold: Color(0xFF190F12),
              surface: Color(0xFF211417),
              surfaceLow: Color(0xFF27181C),
              surfaceContainer: Color(0xFF2E1C20),
              surfaceContainerHigh: Color(0xFF3A2328),
              surfaceContainerHighest: Color(0xFF482B31),
              primary: Color(0xFFFF9A62),
              onPrimary: Color(0xFF521F00),
              primaryContainer: Color(0xFF733000),
              onPrimaryContainer: Color(0xFFFFDBCA),
              secondary: Color(0xFFFF8398),
              onSecondary: Color(0xFF500018),
              secondaryContainer: Color(0xFF701329),
              onSecondaryContainer: Color(0xFFFFD9DF),
              tertiary: Color(0xFFFFD166),
              onTertiary: Color(0xFF3D3000),
              error: Color(0xFFFFB4AB),
              onError: Color(0xFF690005),
              errorContainer: Color(0xFF85262A),
              onErrorContainer: Color(0xFFFFDAD6),
              onSurface: Color(0xFFF5DDE1),
              onSurfaceVariant: Color(0xFFD2B8BD),
              outline: Color(0xFF9B7F84),
              outlineVariant: Color(0xFF594047),
              sun: Color(0xFFFFA45F),
              moon: Color(0xFFFFD976),
              visualizer: Color(0xFF11090B),
            )
          : const _ThemePalette(
              scaffold: Color(0xFFFFF4F1),
              surface: Color(0xFFFFFBFF),
              surfaceLow: Color(0xFFFFF8F7),
              surfaceContainer: Color(0xFFFFF0ED),
              surfaceContainerHigh: Color(0xFFFFE5E1),
              surfaceContainerHighest: Color(0xFFF9DAD7),
              primary: Color(0xFFA83A00),
              onPrimary: Color(0xFFFFFFFF),
              primaryContainer: Color(0xFFFFDBCA),
              onPrimaryContainer: Color(0xFF381000),
              secondary: Color(0xFFA42545),
              onSecondary: Color(0xFFFFFFFF),
              secondaryContainer: Color(0xFFFFD9DF),
              onSecondaryContainer: Color(0xFF3F0012),
              tertiary: Color(0xFF745B00),
              onTertiary: Color(0xFFFFFFFF),
              error: Color(0xFFBA1A1A),
              onError: Color(0xFFFFFFFF),
              errorContainer: Color(0xFFFFDAD6),
              onErrorContainer: Color(0xFF410002),
              onSurface: Color(0xFF281719),
              onSurfaceVariant: Color(0xFF6A575A),
              outline: Color(0xFF826F72),
              outlineVariant: Color(0xFFD8C1C4),
              sun: Color(0xFFB54700),
              moon: Color(0xFF806500),
              visualizer: Color(0xFFF8E4E0),
            );

    case AppThemePreset.monokai:
      // Monokai: chartreuse, cyan and orange over warm charcoal.
      return dark
          ? _editorPalette(
              dark: true,
              scaffold: const Color(0xFF1E1F1C),
              surface: const Color(0xFF272822),
              primary: const Color(0xFFA6E22E),
              secondary: const Color(0xFF66D9EF),
              tertiary: const Color(0xFFFD971F),
              onSurface: const Color(0xFFF8F8F2),
              onSurfaceVariant: const Color(0xFFCFCFC2),
              outline: const Color(0xFF8F908A),
              sun: const Color(0xFFE6DB74),
              moon: const Color(0xFF66D9EF),
              visualizer: const Color(0xFF171814),
            )
          : _editorPalette(
              dark: false,
              scaffold: const Color(0xFFF1F0EB),
              surface: const Color(0xFFFAF9F5),
              primary: const Color(0xFF4F7300),
              secondary: const Color(0xFF007A8A),
              tertiary: const Color(0xFFA64600),
              onSurface: const Color(0xFF24251F),
              onSurfaceVariant: const Color(0xFF5E6058),
              outline: const Color(0xFF74766E),
              sun: const Color(0xFF8A6D00),
              moon: const Color(0xFF007A8A),
              visualizer: const Color(0xFFE7E6E0),
            );

    case AppThemePreset.nord:
      // Nord: polar night surfaces with frost blue and aurora accents.
      return dark
          ? _editorPalette(
              dark: true,
              scaffold: const Color(0xFF242933),
              surface: const Color(0xFF2E3440),
              primary: const Color(0xFF88C0D0),
              secondary: const Color(0xFFB48EAD),
              tertiary: const Color(0xFFA3BE8C),
              onSurface: const Color(0xFFECEFF4),
              onSurfaceVariant: const Color(0xFFD8DEE9),
              outline: const Color(0xFF7C8799),
              sun: const Color(0xFFEBCB8B),
              moon: const Color(0xFF81A1C1),
              visualizer: const Color(0xFF1D2129),
            )
          : _editorPalette(
              dark: false,
              scaffold: const Color(0xFFE5E9F0),
              surface: const Color(0xFFF7F9FC),
              primary: const Color(0xFF39758A),
              secondary: const Color(0xFF775E7A),
              tertiary: const Color(0xFF4E6C45),
              onSurface: const Color(0xFF2E3440),
              onSurfaceVariant: const Color(0xFF596273),
              outline: const Color(0xFF70798A),
              sun: const Color(0xFF8C6500),
              moon: const Color(0xFF486A8A),
              visualizer: const Color(0xFFDCE2EA),
            );

    case AppThemePreset.solarized:
      // Solarized: low-contrast blue-green surfaces and calibrated accents.
      return dark
          ? _editorPalette(
              dark: true,
              scaffold: const Color(0xFF00252E),
              surface: const Color(0xFF002B36),
              primary: const Color(0xFF2AA198),
              secondary: const Color(0xFF268BD2),
              tertiary: const Color(0xFFB58900),
              onSurface: const Color(0xFFEEE8D5),
              onSurfaceVariant: const Color(0xFF93A1A1),
              outline: const Color(0xFF839496),
              sun: const Color(0xFFB58900),
              moon: const Color(0xFF6CACE4),
              visualizer: const Color(0xFF001C23),
            )
          : _editorPalette(
              dark: false,
              scaffold: const Color(0xFFEEE8D5),
              surface: const Color(0xFFFDF6E3),
              primary: const Color(0xFF007A71),
              secondary: const Color(0xFF006EB8),
              tertiary: const Color(0xFF8A6900),
              onSurface: const Color(0xFF073642),
              onSurfaceVariant: const Color(0xFF586E75),
              outline: const Color(0xFF657B83),
              sun: const Color(0xFF8A6900),
              moon: const Color(0xFF006EB8),
              visualizer: const Color(0xFFE5DECA),
            );

    case AppThemePreset.tokyoNight:
      // Tokyo Night: deep indigo with neon blue, violet and cyan.
      return dark
          ? _editorPalette(
              dark: true,
              scaffold: const Color(0xFF16161E),
              surface: const Color(0xFF1A1B26),
              primary: const Color(0xFF7AA2F7),
              secondary: const Color(0xFFBB9AF7),
              tertiary: const Color(0xFF7DCFFF),
              onSurface: const Color(0xFFC0CAF5),
              onSurfaceVariant: const Color(0xFF9AA5CE),
              outline: const Color(0xFF737DA5),
              sun: const Color(0xFFE0AF68),
              moon: const Color(0xFF7DCFFF),
              visualizer: const Color(0xFF101018),
            )
          : _editorPalette(
              dark: false,
              scaffold: const Color(0xFFD5D6DB),
              surface: const Color(0xFFE9E9ED),
              primary: const Color(0xFF34548A),
              secondary: const Color(0xFF5A4A78),
              tertiary: const Color(0xFF166775),
              onSurface: const Color(0xFF343B58),
              onSurfaceVariant: const Color(0xFF565A6E),
              outline: const Color(0xFF6D7080),
              sun: const Color(0xFF8C6200),
              moon: const Color(0xFF166775),
              visualizer: const Color(0xFFCCCDD3),
            );

    case AppThemePreset.highContrast:
      // Inspired by VS Code's high-contrast themes: hard edges and no ambiguity.
      return dark
          ? _editorPalette(
              dark: true,
              scaffold: Colors.black,
              surface: const Color(0xFF070707),
              primary: const Color(0xFF00FFFF),
              secondary: const Color(0xFFFFFF00),
              tertiary: const Color(0xFF00FF66),
              onSurface: Colors.white,
              onSurfaceVariant: const Color(0xFFE6E6E6),
              outline: Colors.white,
              sun: const Color(0xFFFFFF00),
              moon: const Color(0xFF00FFFF),
              visualizer: Colors.black,
            )
          : _editorPalette(
              dark: false,
              scaffold: Colors.white,
              surface: const Color(0xFFFAFAFA),
              primary: const Color(0xFF0037DA),
              secondary: const Color(0xFF6B2FB8),
              tertiary: const Color(0xFF007A33),
              onSurface: Colors.black,
              onSurfaceVariant: const Color(0xFF292929),
              outline: Colors.black,
              sun: const Color(0xFF7A5A00),
              moon: const Color(0xFF0037DA),
              visualizer: Colors.white,
            );
  }
}

ThemeData buildTheme({
  required bool dark,
  AppThemePreset preset = AppThemePreset.deepSpace,
}) {
  final palette = _paletteFor(preset, dark: dark);
  // Deep Space is deliberately achromatic; the other presets keep their own
  // atmospheric surfaces as well as their accent colors.
  final neutral = palette;

  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: palette.primary,
        brightness: dark ? Brightness.dark : Brightness.light,
        surface: neutral.surface,
      ).copyWith(
        primary: palette.primary,
        onPrimary: palette.onPrimary,
        primaryContainer: palette.primaryContainer,
        onPrimaryContainer: palette.onPrimaryContainer,
        secondary: palette.secondary,
        onSecondary: palette.onSecondary,
        secondaryContainer: palette.secondaryContainer,
        onSecondaryContainer: palette.onSecondaryContainer,
        tertiary: palette.tertiary,
        onTertiary: palette.onTertiary,
        error: palette.error,
        onError: palette.onError,
        errorContainer: palette.errorContainer,
        onErrorContainer: palette.onErrorContainer,
        surface: neutral.surface,
        surfaceDim: neutral.scaffold,
        surfaceBright: neutral.surfaceContainerHighest,
        surfaceContainerLowest: neutral.surface,
        surfaceContainerLow: neutral.surfaceLow,
        surfaceContainer: neutral.surfaceContainer,
        surfaceContainerHigh: neutral.surfaceContainerHigh,
        surfaceContainerHighest: neutral.surfaceContainerHighest,
        onSurface: neutral.onSurface,
        onSurfaceVariant: neutral.onSurfaceVariant,
        outline: neutral.outline,
        outlineVariant: neutral.outlineVariant,
        inverseSurface: neutral.onSurface,
        onInverseSurface: neutral.surface,
        inversePrimary: palette.primaryContainer,
        shadow: const Color(0xFF000000),
        scrim: const Color(0xFF000000),
      );

  final astroExt = AstroThemeExtension(
    sunColor: palette.sun,
    moonColor: palette.moon,
    accentGlow: palette.primary.withValues(alpha: dark ? 0.32 : 0.2),
    badgeColor: neutral.surfaceContainerHigh,
    cardBorder: neutral.outlineVariant,
    visualizerBg: neutral.visualizer,
    preset: preset,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: neutral.scaffold,
    canvasColor: neutral.scaffold,
    disabledColor: neutral.onSurface.withValues(alpha: 0.38),
    focusColor: palette.primary.withValues(alpha: 0.18),
    hoverColor: palette.primary.withValues(alpha: 0.08),
    highlightColor: palette.primary.withValues(alpha: 0.12),
    splashColor: palette.primary.withValues(alpha: 0.12),
    extensions: [astroExt],
    fontFamilyFallback: const [
      'Microsoft YaHei',
      'PingFang SC',
      'Noto Sans CJK SC',
    ],
    textTheme: const TextTheme(
      displayLarge: TextStyle(fontWeight: FontWeight.w300, letterSpacing: -2),
      displayMedium: TextStyle(fontWeight: FontWeight.w300, letterSpacing: -1),
      headlineLarge: TextStyle(fontWeight: FontWeight.w500),
      headlineMedium: TextStyle(fontWeight: FontWeight.w500),
      titleLarge: TextStyle(fontWeight: FontWeight.w600),
      titleMedium: TextStyle(fontWeight: FontWeight.w600),
      bodyLarge: TextStyle(height: 1.45),
      bodyMedium: TextStyle(height: 1.45),
    ),
    cardTheme: CardThemeData(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: neutral.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: neutral.outlineVariant),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 64,
      backgroundColor: neutral.surfaceContainer,
      indicatorColor: palette.primaryContainer,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? palette.primary
              : neutral.onSurfaceVariant,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? palette.primary
              : neutral.onSurfaceVariant,
        ),
      ),
    ),
    navigationRailTheme: NavigationRailThemeData(
      minWidth: 62,
      labelType: NavigationRailLabelType.all,
      backgroundColor: neutral.surfaceContainer,
      indicatorColor: palette.primaryContainer,
      selectedIconTheme: IconThemeData(color: palette.primary),
      unselectedIconTheme: IconThemeData(color: neutral.onSurfaceVariant),
      selectedLabelTextStyle: TextStyle(
        color: palette.primary,
        fontWeight: FontWeight.w700,
      ),
      unselectedLabelTextStyle: TextStyle(color: neutral.onSurfaceVariant),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: neutral.surfaceContainerHigh,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: neutral.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: neutral.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: palette.primary, width: 1.6),
      ),
      hintStyle: TextStyle(color: neutral.onSurfaceVariant),
    ),
    listTileTheme: const ListTileThemeData(
      dense: true,
      minVerticalPadding: 6,
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    ),
    dividerTheme: DividerThemeData(color: neutral.outlineVariant, space: 1),
    appBarTheme: AppBarTheme(
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: neutral.scaffold,
      foregroundColor: neutral.onSurface,
      surfaceTintColor: Colors.transparent,
    ),
    dialogTheme: DialogThemeData(
      elevation: 12,
      backgroundColor: neutral.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    popupMenuTheme: PopupMenuThemeData(
      elevation: 8,
      color: neutral.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: neutral.outlineVariant),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: neutral.onSurface,
        borderRadius: BorderRadius.circular(6),
      ),
      textStyle: TextStyle(color: neutral.surface, fontSize: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? neutral.onSurface.withValues(alpha: 0.12)
              : palette.primary,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? neutral.onSurface.withValues(alpha: 0.38)
              : palette.onPrimary,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        foregroundColor: WidgetStatePropertyAll(palette.primary),
        side: WidgetStateProperty.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.disabled)
                ? neutral.outlineVariant
                : states.contains(WidgetState.focused)
                ? palette.primary
                : neutral.outline,
          ),
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.onPrimary
            : neutral.onSurfaceVariant,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.primary
            : neutral.surfaceContainerHighest,
      ),
      trackOutlineColor: WidgetStatePropertyAll(neutral.outline),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.primary
            : Colors.transparent,
      ),
      checkColor: WidgetStatePropertyAll(palette.onPrimary),
      side: BorderSide(color: neutral.outline, width: 1.4),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: neutral.surfaceContainerHigh,
      selectedColor: palette.primaryContainer,
      secondarySelectedColor: palette.primaryContainer,
      disabledColor: neutral.onSurface.withValues(alpha: 0.08),
      side: BorderSide(color: neutral.outlineVariant),
      labelStyle: TextStyle(color: neutral.onSurface),
      secondaryLabelStyle: TextStyle(color: palette.onPrimaryContainer),
      brightness: dark ? Brightness.dark : Brightness.light,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
  );
}
