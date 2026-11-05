import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_size.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_icon_size.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';

/// Per-size geometry for an [AppChip] (Figma `size`): [AppChipTheme] can only
/// express one size (the shape/border/fill stay theme-driven), so padding,
/// label style, and icon size scale per instance instead — mirrors
/// [AppButtonStyle].
typedef ChipSizeSpec = ({
  TextStyle labelStyle,
  EdgeInsetsGeometry padding,
  EdgeInsetsGeometry labelPadding,
  double iconSize,
});

/// Internal resolver: turns an [AppChip]'s `size` into its [ChipSizeSpec].
/// Not part of the widget's public API — mirrors [AppButtonStyle].
abstract final class AppChipStyle {
  /// [size]'s padding/label style/icon size. `small` reproduces the pre-size
  /// look exactly (the theme's `xs`/`xs` padding, `bodyMedium`, `xs` icon, and
  /// Material's default `sm`-horizontal label padding).
  static ChipSizeSpec specFor(AppSize size, AppTextStyles t) => switch (size) {
    AppSize.small => (
      labelStyle: t.labelSmall,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs,
      ),
      labelPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      iconSize: AppIconSize.xs,
    ),
    AppSize.medium => (
      labelStyle: t.labelMedium,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      labelPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      iconSize: AppIconSize.sm,
    ),
    AppSize.large => (
      labelStyle: t.labelLarge,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      labelPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      iconSize: AppIconSize.md,
    ),
  };
}
