import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';

/// Semantic text styles for one theme variant, exposed as a [ThemeExtension].
///
/// The canonical scale is the **Material-3 type scale** migrated from Figma
/// (`display` / `headline` / `title` / `body` / `label` Ã— `large` / `medium` /
/// `small`), with platform fonts by default. Colours track the active theme (built from an
/// [AppColors] palette via [AppTextStyles.from]); a per-skin [fontFamily] can be
/// supplied. `AppTheme` projects these onto Material's [TextTheme] 1:1 so
/// built-in widgets pick up the same type.
///
@immutable
class AppTextStyles extends ThemeExtension<AppTextStyles> {
  const AppTextStyles({
    // Material-3 scale (canonical).
    required this.displayLarge,
    required this.displayMedium,
    required this.displaySmall,
    required this.headlineLarge,
    required this.headlineMedium,
    required this.headlineSmall,
    required this.titleLarge,
    required this.titleMedium,
    required this.titleSmall,
    required this.bodyLarge,
    required this.bodyMedium,
    required this.bodySmall,
    required this.labelLarge,
    required this.labelMedium,
    required this.labelSmall,
  });

  /// Builds the type scale from [colors]. [fontFamily] is an optional bundled font family;
  /// pass `null` for the platform default font.
  factory AppTextStyles.from(AppColors colors, {String? fontFamily}) {
    TextStyle style(
      double size,
      FontWeight weight,
      Color color, {
      double height = 1.3,
      double? letterSpacing = 0.1,
    }) {
      if (fontFamily == null) {
        return TextStyle(
          fontSize: size,
          fontWeight: weight,
          color: color,
          height: height,
          letterSpacing: letterSpacing,
        );
      }
      return TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
      );
    }

    // Material-3 scale â€” Figma metrics (letterSpacing 0; line-height as a
    // multiple of font size). Colour defaults to [textPrimary]; callers tint
    // with `.copyWith(color:)` where a muted/secondary tone is needed.
    final tp = colors.textPrimary;
    return AppTextStyles(
      displayLarge: style(
        34,
        FontWeight.w700,
        tp,
        height: 1.15,
        letterSpacing: 0,
      ),
      displayMedium: style(
        30,
        FontWeight.w700,
        tp,
        height: 1.15,
        letterSpacing: 0,
      ),
      displaySmall: style(
        26,
        FontWeight.w700,
        tp,
        height: 1.2,
        letterSpacing: 0,
      ),
      headlineLarge: style(
        24,
        FontWeight.w700,
        tp,
        height: 1.2,
        letterSpacing: 0,
      ),
      headlineMedium: style(
        22,
        FontWeight.w700,
        tp,
        height: 1.2,
        letterSpacing: 0,
      ),
      headlineSmall: style(
        20,
        FontWeight.w600,
        tp,
        height: 1.2,
        letterSpacing: 0,
      ),
      titleLarge: style(
        18,
        FontWeight.w600,
        tp,
        height: 1.25,
        letterSpacing: 0,
      ),
      titleMedium: style(16, FontWeight.w600, tp, letterSpacing: 0),
      titleSmall: style(14, FontWeight.w600, tp, letterSpacing: 0),
      bodyLarge: style(16, FontWeight.w400, tp, height: 1.45, letterSpacing: 0),
      bodyMedium: style(
        14,
        FontWeight.w400,
        tp,
        height: 1.45,
        letterSpacing: 0,
      ),
      bodySmall: style(12, FontWeight.w400, tp, height: 1.4, letterSpacing: 0),
      labelLarge: style(14, FontWeight.w500, tp, letterSpacing: 0),
      labelMedium: style(12, FontWeight.w500, tp, letterSpacing: 0),
      labelSmall: style(11, FontWeight.w500, tp, letterSpacing: 0),
    );
  }

  // â”€â”€ Material-3 scale (canonical) â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€â”€
  final TextStyle displayLarge;
  final TextStyle displayMedium;
  final TextStyle displaySmall;
  final TextStyle headlineLarge;
  final TextStyle headlineMedium;
  final TextStyle headlineSmall;
  final TextStyle titleLarge;
  final TextStyle titleMedium;
  final TextStyle titleSmall;
  final TextStyle bodyLarge;
  final TextStyle bodyMedium;
  final TextStyle bodySmall;
  final TextStyle labelLarge;
  final TextStyle labelMedium;
  final TextStyle labelSmall;

  @override
  AppTextStyles copyWith({
    TextStyle? displayLarge,
    TextStyle? displayMedium,
    TextStyle? displaySmall,
    TextStyle? headlineLarge,
    TextStyle? headlineMedium,
    TextStyle? headlineSmall,
    TextStyle? titleLarge,
    TextStyle? titleMedium,
    TextStyle? titleSmall,
    TextStyle? bodyLarge,
    TextStyle? bodyMedium,
    TextStyle? bodySmall,
    TextStyle? labelLarge,
    TextStyle? labelMedium,
    TextStyle? labelSmall,
  }) {
    return AppTextStyles(
      displayLarge: displayLarge ?? this.displayLarge,
      displayMedium: displayMedium ?? this.displayMedium,
      displaySmall: displaySmall ?? this.displaySmall,
      headlineLarge: headlineLarge ?? this.headlineLarge,
      headlineMedium: headlineMedium ?? this.headlineMedium,
      headlineSmall: headlineSmall ?? this.headlineSmall,
      titleLarge: titleLarge ?? this.titleLarge,
      titleMedium: titleMedium ?? this.titleMedium,
      titleSmall: titleSmall ?? this.titleSmall,
      bodyLarge: bodyLarge ?? this.bodyLarge,
      bodyMedium: bodyMedium ?? this.bodyMedium,
      bodySmall: bodySmall ?? this.bodySmall,
      labelLarge: labelLarge ?? this.labelLarge,
      labelMedium: labelMedium ?? this.labelMedium,
      labelSmall: labelSmall ?? this.labelSmall,
    );
  }

  @override
  AppTextStyles lerp(covariant ThemeExtension<AppTextStyles>? other, double t) {
    if (other is! AppTextStyles) return this;
    return AppTextStyles(
      displayLarge: TextStyle.lerp(displayLarge, other.displayLarge, t)!,
      displayMedium: TextStyle.lerp(displayMedium, other.displayMedium, t)!,
      displaySmall: TextStyle.lerp(displaySmall, other.displaySmall, t)!,
      headlineLarge: TextStyle.lerp(headlineLarge, other.headlineLarge, t)!,
      headlineMedium: TextStyle.lerp(headlineMedium, other.headlineMedium, t)!,
      headlineSmall: TextStyle.lerp(headlineSmall, other.headlineSmall, t)!,
      titleLarge: TextStyle.lerp(titleLarge, other.titleLarge, t)!,
      titleMedium: TextStyle.lerp(titleMedium, other.titleMedium, t)!,
      titleSmall: TextStyle.lerp(titleSmall, other.titleSmall, t)!,
      bodyLarge: TextStyle.lerp(bodyLarge, other.bodyLarge, t)!,
      bodyMedium: TextStyle.lerp(bodyMedium, other.bodyMedium, t)!,
      bodySmall: TextStyle.lerp(bodySmall, other.bodySmall, t)!,
      labelLarge: TextStyle.lerp(labelLarge, other.labelLarge, t)!,
      labelMedium: TextStyle.lerp(labelMedium, other.labelMedium, t)!,
      labelSmall: TextStyle.lerp(labelSmall, other.labelSmall, t)!,
    );
  }
}
