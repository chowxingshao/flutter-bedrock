import 'package:flutter/material.dart';

/// Semantic colour tokens for one theme world, exposed as a [ThemeExtension]
/// so they are theme-scoped and animate (`lerp`) when the active world changes.
///
/// These complement Material's [ColorScheme] with roles it doesn't model
/// (state colours like [success]/[warning]/[info], explicit text roles, borders,
/// and chart accents). `AppTheme` keeps a `ColorScheme` in sync with these so
/// built-in widgets stay correct, while custom widgets read tokens via
/// `context.appColors`.
///
/// [light]/[dark] here are the two base palettes every world builds on (via
/// `copyWith` in `AppColorScheme`) — add a new selectable world there, not
/// here.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.brightness,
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
    required this.tertiaryContainer,
    required this.onTertiaryContainer,
    required this.background,
    required this.backgroundSecondary,
    required this.surface,
    required this.surfaceVariant,
    required this.surfaceContainer,
    required this.inverseSurface,
    required this.onInverseSurface,
    required this.textPrimary,
    required this.textSecondary,
    required this.textDisabled,
    required this.textInverse,
    required this.border,
    required this.divider,
    required this.outline,
    required this.shadow,
    required this.scrim,
    required this.barrier,
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.info,
    required this.onInfo,
    required this.infoContainer,
    required this.onInfoContainer,
    required this.error,
    required this.onError,
    required this.errorContainer,
    required this.onErrorContainer,
    required this.disabled,
    required this.shimmer,
    required this.chart1,
    required this.chart2,
    required this.chart3,
    required this.chart4,
    required this.chart5,
    required this.chart6,
  });

  /// Whether this palette is light or dark — used when deriving the
  /// Material [ColorScheme].
  final Brightness brightness;

  // ── Brand ─────────────────────────────────────────────────────────────────

  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;

  final Color secondary;
  final Color onSecondary;

  /// Soft [secondary]-tinted container surface + its foreground.
  final Color secondaryContainer;
  final Color onSecondaryContainer;

  final Color tertiary;
  final Color onTertiary;

  /// Soft [tertiary]-tinted container surface + its foreground.
  final Color tertiaryContainer;
  final Color onTertiaryContainer;

  // ── Surfaces ──────────────────────────────────────────────────────────────

  final Color background;

  /// The bottom stop of [brandGradient] — the page background dissolves into
  /// this near the bottom edge. Each `AppColorScheme` world sets its own value
  /// so it tracks that world's palette; the value here is the one used by the
  /// default `sage` world (this base palette, untouched).
  final Color backgroundSecondary;

  final Color surface;
  final Color surfaceVariant;
  final Color surfaceContainer;
  final Color inverseSurface;
  final Color onInverseSurface;

  // ── Text ──────────────────────────────────────────────────────────────────

  final Color textPrimary;
  final Color textSecondary;
  final Color textDisabled;
  final Color textInverse;

  // ── Borders & chrome ──────────────────────────────────────────────────────

  final Color border;
  final Color divider;
  final Color outline;
  final Color shadow;
  final Color scrim;

  /// Lighter translucent tint for a barrier meant to sit behind a
  /// [AppModalBlur]'d surface (dialogs, the loading overlay) — [scrim] is
  /// deliberately heavier and feeds Material's `ColorScheme.scrim` instead.
  final Color barrier;

  // ── Status ────────────────────────────────────────────────────────────────
  //
  // Each pair's `*Container`/`on*Container` is a soft status-tinted surface +
  // its foreground — the low-alpha fill behind status chips/banners, paired
  // with a solid on-colour for text.

  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;

  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color onWarningContainer;

  final Color info;
  final Color onInfo;
  final Color infoContainer;
  final Color onInfoContainer;

  final Color error;
  final Color onError;
  final Color errorContainer;
  final Color onErrorContainer;

  // ── State ─────────────────────────────────────────────────────────────────

  final Color disabled;

  /// Base colour for loading/skeleton shimmer placeholders.
  final Color shimmer;

  // ── Charts ────────────────────────────────────────────────────────────────
  //
  // Categorical accents for charts/tags.

  final Color chart1;
  final Color chart2;
  final Color chart3;
  final Color chart4;
  final Color chart5;
  final Color chart6;

  // ── Gradients ─────────────────────────────────────────────────────────────

  /// A soft brand backdrop: [background] fills the top and middle of the
  /// screen, dissolving into [backgroundSecondary] toward the bottom edge.
  ///
  /// Palette-derived, so it tracks the active variant's brand ramp and animates
  /// with the theme. Applied as the default page background by `AppScaffold`;
  /// read it directly via `context.appColors.brandGradient` if needed.
  Gradient get brandGradient => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [background, background, backgroundSecondary],
    stops: const [0.0, 0.50, 1.0],
  );

  // ── Palettes ──────────────────────────────────────────────────────────────

  /// **Neutral (mono)** light palette — white surfaces with a near-black
  /// accent, the default look.
  ///
  /// The brand ramp here is intentionally monochrome (near-black [primary] on
  /// white). Colour families (green, red, …) reskin only the brand ramp on top
  /// of this base — the neutral chrome (surfaces, text, borders, dividers) and
  /// semantic colours are shared, so switching families changes only the accent
  /// + gradient.
  static const AppColors light = AppColors(
    brightness: Brightness.light,
    // Brand ramp — green on white surfaces (Figma `Colors` · Light).
    primary: Color(0xFF2F7D54),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0x4D2F7D54),
    onPrimaryContainer: Color(0xFF2F7D54),
    secondary: Color(0xFFE7E9E7),
    onSecondary: Color(0xFF1A1D1C),
    secondaryContainer: Color(0x4DE7E9E7),
    onSecondaryContainer: Color(0xFF1A1D1C),
    tertiary: Color(0xFFD99A2B),
    onTertiary: Color(0xFF3A2705),
    tertiaryContainer: Color(0x4DD99A2B),
    onTertiaryContainer: Color(0xFFD99A2B),
    // Surfaces.
    background: Color(0xFFFBFCFA),
    backgroundSecondary: Color(0xFFF4F9F3),
    surface: Color(0xFFFFFFFF),
    // surfaceVariant is Flutter-only (not in the Figma `Colors` collection);
    // kept at its tuned value so existing usages don't regress.
    surfaceVariant: Color(0x8CFFFFFF),
    surfaceContainer: Color(0xB2F4F4F4),
    inverseSurface: Color(0xFF3A3939),
    onInverseSurface: Color(0xFFFFFFFF),
    // Text.
    textPrimary: Color(0xFF1A1D1C),
    textSecondary: Color(0xFF5A6160),
    textDisabled: Color(0xFF9CA3A1),
    textInverse: Color(0xFFF4F6F5),
    // Borders & chrome.
    border: Color(0xFFEEEFEE),
    divider: Color(0xFFECEEFD),
    outline: Color(0xFFBCC1BF),
    // shadow/scrim: Figma stores opaque black; Flutter bakes in the overlay
    // alpha, so the tuned translucent values are kept (not the raw Figma hex).
    shadow: Color(0x14111414),
    scrim: Color(0x99000000),
    barrier: Color(0x40000000),
    // Semantic.
    success: Color(0xFF43B876),
    onSuccess: Color(0xFF115C36),
    successContainer: Color(0x4D43B876),
    onSuccessContainer: Color(0xFF43B876),
    warning: Color(0xFFEFAE3C),
    onWarning: Color(0xFF7A3D00),
    warningContainer: Color(0x4DEFAE3C),
    onWarningContainer: Color(0xFFEFAE3C),
    info: Color(0xFF4C92DC),
    onInfo: Color(0xFF0D3E70),
    infoContainer: Color(0x4D4C92DC),
    onInfoContainer: Color(0xFF4C92DC),
    error: Color(0xFFE8615A),
    onError: Color(0xFF7A140A),
    errorContainer: Color(0x4DE8615A),
    onErrorContainer: Color(0xFFE8615A),
    disabled: Color(0xFFF3F3F3),
    shimmer: Color(0xFFEAECEB),
    // Charts — Figma base hues with Flutter's tuned alpha (translucent card
    // tints; opaque would read as bright blocks that swallow on-card text).
    chart1: Color(0x3A7BC47F), // Soft Green
    chart2: Color(0x6C6FB9F6), // Sky Blue
    chart3: Color(0x6BFFD166), // Sunny Yellow
    chart4: Color(0x66FF8A80), // Salmon
    chart5: Color(0x54B388EB), // Lavender
    chart6: Color(0x5C4DD0E1), // Aqua
  );

  /// **Neutral (mono)** dark palette — charcoal surfaces with a near-white
  /// accent, the default dark look.
  ///
  /// Mirrors the light palette's philosophy: neutral charcoal chrome
  /// (background #131519, a shade darker than the #23272D surface) with grey
  /// borders/dividers. The brand ramp is monochrome (near-white [primary] on
  /// charcoal); colour families reskin only that ramp on top.
  static const AppColors dark = AppColors(
    brightness: Brightness.dark,
    // Brand ramp — green on charcoal surfaces (Figma `Colors` · Dark).
    primary: Color(0xFF66C98E),
    onPrimary: Color(0xFF0F2417),
    primaryContainer: Color(0x4D66C98E),
    onPrimaryContainer: Color(0xFF66C98E),
    secondary: Color(0xFF5A5F58),
    onSecondary: Color(0xFFE3E6E5),
    secondaryContainer: Color(0x4D5A5F58),
    onSecondaryContainer: Color(0xFFE3E6E5),
    tertiary: Color(0xFFE6B85C),
    onTertiary: Color(0xFF3A2705),
    tertiaryContainer: Color(0x4DE6B85C),
    onTertiaryContainer: Color(0xFFE6B85C),
    // Surfaces.
    background: Color(0xFF23272D),
    backgroundSecondary: Color(0xFF252D28),
    surface: Color(0xFF2C3036),
    // surfaceVariant is Flutter-only (not in the Figma `Colors` collection);
    // kept at its tuned value so existing usages don't regress.
    surfaceVariant: Color(0xFF2E323A),
    surfaceContainer: Color(0xB2272B31),
    inverseSurface: Color(0xFFE3E5E5),
    onInverseSurface: Color(0xFF131519),
    // Text.
    textPrimary: Color(0xFFE3E6E5),
    textSecondary: Color(0xFFA5ABA9),
    textDisabled: Color(0xFF697170),
    textInverse: Color(0xFF121416),
    // Borders & chrome.
    border: Color(0xFF32363C),
    divider: Color(0xFF2F3339),
    outline: Color(0xFF5E646C),
    // shadow/scrim: Figma stores opaque black; Flutter bakes in the overlay
    // alpha, so the tuned translucent values are kept (not the raw Figma hex).
    shadow: Color(0x66000000),
    scrim: Color(0xCC000000),
    barrier: Color(0x66000000),
    // Semantic.
    success: Color(0xFF4FB07E),
    onSuccess: Color(0xFF0A3D2A),
    successContainer: Color(0x4D4FB07E),
    onSuccessContainer: Color(0xFF4FB07E),
    warning: Color(0xFFD79A45),
    onWarning: Color(0xFF5C3400),
    warningContainer: Color(0x4DD79A45),
    onWarningContainer: Color(0xFFD79A45),
    info: Color(0xFF5A93D2),
    onInfo: Color(0xFF0B3A66),
    infoContainer: Color(0x4D5A93D2),
    onInfoContainer: Color(0xFF5A93D2),
    error: Color(0xFFD85F55),
    onError: Color(0xFF6B140A),
    errorContainer: Color(0x4DD85F55),
    onErrorContainer: Color(0xFFD85F55),
    disabled: Color(0xFF363B42),
    shimmer: Color(0xFF383D43),
    // Charts — Figma base hues with Flutter's tuned alpha (translucent card
    // tints; opaque would read as bright blocks that swallow on-card text).
    chart1: Color(0x525AA46F), // Soft Green
    chart2: Color(0x525691CE), // Sky Blue
    chart3: Color(0x52C9A44E), // Sunny Yellow
    chart4: Color(0x52CF6E64), // Salmon
    chart5: Color(0x529375C4), // Lavender
    chart6: Color(0x5244A3B0), // Aqua
  );

  // ── Media overlays ────────────────────────────────────────────────────────
  //
  // Deliberately **not** ThemeExtension fields — real photo/video/QR-scan
  // content doesn't get lighter in light mode, so anything drawn directly on
  // top of it (a play-button glyph, a video letterbox, a scan overlay) must
  // stay legible regardless of the active theme. [textInverse]/[onInverseSurface]
  // don't fit here since those deliberately flip with light/dark.

  /// Foreground for icons/text drawn directly over real media content (a
  /// video's play button, the full-screen image viewer's controls, a QR-scan
  /// overlay's help text).
  static const Color onMedia = Color(0xFFFFFFFF);

  /// Backdrop for a video letterbox or a full-screen media/QR-scan viewer,
  /// behind the real photo/video content.
  static const Color mediaBackdrop = Color(0xFF000000);

  // The selectable theme worlds (accent + their own background/surface/
  // border/text) live in `AppColorScheme` (`theme/app_color_scheme.dart`),
  // each built from the palette below via `copyWith`.

  // ── ThemeExtension boilerplate ────────────────────────────────────────────

  @override
  AppColors copyWith({
    Brightness? brightness,
    Color? primary,
    Color? onPrimary,
    Color? primaryContainer,
    Color? onPrimaryContainer,
    Color? secondary,
    Color? onSecondary,
    Color? secondaryContainer,
    Color? onSecondaryContainer,
    Color? tertiary,
    Color? onTertiary,
    Color? tertiaryContainer,
    Color? onTertiaryContainer,
    Color? background,
    Color? backgroundSecondary,
    Color? surface,
    Color? surfaceVariant,
    Color? surfaceContainer,
    Color? inverseSurface,
    Color? onInverseSurface,
    Color? textPrimary,
    Color? textSecondary,
    Color? textDisabled,
    Color? textInverse,
    Color? border,
    Color? divider,
    Color? outline,
    Color? shadow,
    Color? scrim,
    Color? barrier,
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? onWarning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? info,
    Color? onInfo,
    Color? infoContainer,
    Color? onInfoContainer,
    Color? error,
    Color? onError,
    Color? errorContainer,
    Color? onErrorContainer,
    Color? disabled,
    Color? shimmer,
    Color? chart1,
    Color? chart2,
    Color? chart3,
    Color? chart4,
    Color? chart5,
    Color? chart6,
  }) {
    return AppColors(
      brightness: brightness ?? this.brightness,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      primaryContainer: primaryContainer ?? this.primaryContainer,
      onPrimaryContainer: onPrimaryContainer ?? this.onPrimaryContainer,
      secondary: secondary ?? this.secondary,
      onSecondary: onSecondary ?? this.onSecondary,
      secondaryContainer: secondaryContainer ?? this.secondaryContainer,
      onSecondaryContainer: onSecondaryContainer ?? this.onSecondaryContainer,
      tertiary: tertiary ?? this.tertiary,
      onTertiary: onTertiary ?? this.onTertiary,
      tertiaryContainer: tertiaryContainer ?? this.tertiaryContainer,
      onTertiaryContainer: onTertiaryContainer ?? this.onTertiaryContainer,
      background: background ?? this.background,
      backgroundSecondary: backgroundSecondary ?? this.backgroundSecondary,
      surface: surface ?? this.surface,
      surfaceVariant: surfaceVariant ?? this.surfaceVariant,
      surfaceContainer: surfaceContainer ?? this.surfaceContainer,
      inverseSurface: inverseSurface ?? this.inverseSurface,
      onInverseSurface: onInverseSurface ?? this.onInverseSurface,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textDisabled: textDisabled ?? this.textDisabled,
      textInverse: textInverse ?? this.textInverse,
      border: border ?? this.border,
      divider: divider ?? this.divider,
      outline: outline ?? this.outline,
      shadow: shadow ?? this.shadow,
      scrim: scrim ?? this.scrim,
      barrier: barrier ?? this.barrier,
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      info: info ?? this.info,
      onInfo: onInfo ?? this.onInfo,
      infoContainer: infoContainer ?? this.infoContainer,
      onInfoContainer: onInfoContainer ?? this.onInfoContainer,
      error: error ?? this.error,
      onError: onError ?? this.onError,
      errorContainer: errorContainer ?? this.errorContainer,
      onErrorContainer: onErrorContainer ?? this.onErrorContainer,
      disabled: disabled ?? this.disabled,
      shimmer: shimmer ?? this.shimmer,
      chart1: chart1 ?? this.chart1,
      chart2: chart2 ?? this.chart2,
      chart3: chart3 ?? this.chart3,
      chart4: chart4 ?? this.chart4,
      chart5: chart5 ?? this.chart5,
      chart6: chart6 ?? this.chart6,
    );
  }

  @override
  AppColors lerp(covariant ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      primaryContainer: Color.lerp(
        primaryContainer,
        other.primaryContainer,
        t,
      )!,
      onPrimaryContainer: Color.lerp(
        onPrimaryContainer,
        other.onPrimaryContainer,
        t,
      )!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      onSecondary: Color.lerp(onSecondary, other.onSecondary, t)!,
      secondaryContainer: Color.lerp(
        secondaryContainer,
        other.secondaryContainer,
        t,
      )!,
      onSecondaryContainer: Color.lerp(
        onSecondaryContainer,
        other.onSecondaryContainer,
        t,
      )!,
      tertiary: Color.lerp(tertiary, other.tertiary, t)!,
      onTertiary: Color.lerp(onTertiary, other.onTertiary, t)!,
      tertiaryContainer: Color.lerp(
        tertiaryContainer,
        other.tertiaryContainer,
        t,
      )!,
      onTertiaryContainer: Color.lerp(
        onTertiaryContainer,
        other.onTertiaryContainer,
        t,
      )!,
      background: Color.lerp(background, other.background, t)!,
      backgroundSecondary: Color.lerp(
        backgroundSecondary,
        other.backgroundSecondary,
        t,
      )!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceVariant: Color.lerp(surfaceVariant, other.surfaceVariant, t)!,
      surfaceContainer: Color.lerp(
        surfaceContainer,
        other.surfaceContainer,
        t,
      )!,
      inverseSurface: Color.lerp(inverseSurface, other.inverseSurface, t)!,
      onInverseSurface: Color.lerp(
        onInverseSurface,
        other.onInverseSurface,
        t,
      )!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textDisabled: Color.lerp(textDisabled, other.textDisabled, t)!,
      textInverse: Color.lerp(textInverse, other.textInverse, t)!,
      border: Color.lerp(border, other.border, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      outline: Color.lerp(outline, other.outline, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
      barrier: Color.lerp(barrier, other.barrier, t)!,
      success: Color.lerp(success, other.success, t)!,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t)!,
      successContainer: Color.lerp(
        successContainer,
        other.successContainer,
        t,
      )!,
      onSuccessContainer: Color.lerp(
        onSuccessContainer,
        other.onSuccessContainer,
        t,
      )!,
      warning: Color.lerp(warning, other.warning, t)!,
      onWarning: Color.lerp(onWarning, other.onWarning, t)!,
      warningContainer: Color.lerp(
        warningContainer,
        other.warningContainer,
        t,
      )!,
      onWarningContainer: Color.lerp(
        onWarningContainer,
        other.onWarningContainer,
        t,
      )!,
      info: Color.lerp(info, other.info, t)!,
      onInfo: Color.lerp(onInfo, other.onInfo, t)!,
      infoContainer: Color.lerp(infoContainer, other.infoContainer, t)!,
      onInfoContainer: Color.lerp(
        onInfoContainer,
        other.onInfoContainer,
        t,
      )!,
      error: Color.lerp(error, other.error, t)!,
      onError: Color.lerp(onError, other.onError, t)!,
      errorContainer: Color.lerp(errorContainer, other.errorContainer, t)!,
      onErrorContainer: Color.lerp(
        onErrorContainer,
        other.onErrorContainer,
        t,
      )!,
      disabled: Color.lerp(disabled, other.disabled, t)!,
      shimmer: Color.lerp(shimmer, other.shimmer, t)!,
      chart1: Color.lerp(chart1, other.chart1, t)!,
      chart2: Color.lerp(chart2, other.chart2, t)!,
      chart3: Color.lerp(chart3, other.chart3, t)!,
      chart4: Color.lerp(chart4, other.chart4, t)!,
      chart5: Color.lerp(chart5, other.chart5, t)!,
      chart6: Color.lerp(chart6, other.chart6, t)!,
    );
  }
}
