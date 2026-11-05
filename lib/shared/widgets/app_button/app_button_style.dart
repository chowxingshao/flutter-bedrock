import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_shape.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';

/// Per-size geometry for a button (Figma `AppButton` · size): height + horizontal
/// padding vary per size (from [AppSizes] / [AppSpacing]); the corner radius
/// ([AppRadius.md]) and glyph size ([AppIconSize.sm]) are constant across sizes.
typedef ButtonSizeSpec = ({
  double height,
  double hPadding,
  double radius,
  double iconSize,
});

/// Internal resolver: turns an [AppButton]'s `variant · tone · size · shape` into
/// a Material [ButtonStyle]. Colours come from the shared [AppTone]; the disabled
/// state falls back to the muted `disabled` / `textDisabled` tokens. Shared by
/// [AppButton] and [AppIconButton]; not part of either widget's public API.
abstract final class AppButtonStyle {
  // Button heights per size (Figma `AppButton` · size) — component-specific, so
  // they live here rather than in the shared `AppSizes` scale. Small reuses the
  // shared [AppSizes.minTapTarget] (32); medium/large are button-only tiers.
  static const double _heightSmall = AppSizes.minTapTarget;
  static const double _heightMedium = 50;
  static const double _heightLarge = 68;

  // No resource token covers a press-overlay alpha — named locally. Pressed
  // is dimmer than hover/focus: AppPressable's scale is now the primary press
  // feedback, so a full-strength ink overlay on top of it reads busy.
  static const double _overlayAlpha = 0.08;
  static const double _pressedOverlayAlpha = 0.04;

  /// Figma per-size geometry. Heights: small 32 · medium 50 · large 68.
  static ButtonSizeSpec specFor(AppSize size) => switch (size) {
    AppSize.small => (
      height: _heightSmall,
      hPadding: AppSpacing.md,
      radius: AppRadius.md,
      iconSize: AppIconSize.sm,
    ),
    AppSize.medium => (
      height: _heightMedium,
      hPadding: AppSpacing.md,
      radius: AppRadius.md,
      iconSize: AppIconSize.sm,
    ),
    AppSize.large => (
      height: _heightLarge,
      hPadding: AppSpacing.lg,
      radius: AppRadius.md,
      iconSize: AppIconSize.sm,
    ),
  };

  /// Label type per size: `labelMedium` (small) · `labelLarge` (medium/large).
  static TextStyle labelStyle(AppSize size, AppTextStyles t) =>
      size == AppSize.small ? t.labelMedium : t.labelLarge;

  static ButtonStyle resolve({
    required AppButtonVariant variant,
    required AppTone tone,
    required AppSize size,
    required AppShape shape,
    required AppColors colors,
    required AppTextStyles texts,
    double radius = AppRadius.md,
    double borderWidth = 1,
    double density = 1,
  }) {
    final spec = specFor(size);
    final c = tone.resolve(colors);

    // Enabled fill / foreground / border per variant.
    final (
      Color enabledBg,
      Color enabledFg,
      BorderSide? enabledSide,
    ) = switch (variant) {
      AppButtonVariant.filled => (c.color, c.onColor, null),
      AppButtonVariant.tonal => (c.container, c.onContainer, null),
      AppButtonVariant.outlined => (
        Colors.transparent,
        c.color,
        BorderSide(color: c.color, width: borderWidth),
      ),
      AppButtonVariant.text => (Colors.transparent, c.color, null),
    };
    final hasFill =
        variant == AppButtonVariant.filled || variant == AppButtonVariant.tonal;

    Color background(Set<WidgetState> states) =>
        states.contains(WidgetState.disabled)
        ? (hasFill ? colors.disabled : Colors.transparent)
        : enabledBg;
    Color foreground(Set<WidgetState> states) =>
        states.contains(WidgetState.disabled) ? colors.textDisabled : enabledFg;

    final shapeBorder = shape == AppShape.pill
        ? const StadiumBorder()
        : RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(radius),
          );

    return ButtonStyle(
      backgroundColor: WidgetStateProperty.resolveWith(background),
      foregroundColor: WidgetStateProperty.resolveWith(foreground),
      iconColor: WidgetStateProperty.resolveWith(foreground),
      overlayColor: WidgetStateProperty.resolveWith(
        (states) => enabledFg.withValues(
          alpha: states.contains(WidgetState.pressed)
              ? _pressedOverlayAlpha
              : _overlayAlpha,
        ),
      ),
      side: enabledSide == null
          ? null
          : WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? BorderSide(color: colors.disabled)
                  : enabledSide,
            ),
      elevation: const WidgetStatePropertyAll(AppElevation.none),
      shape: WidgetStatePropertyAll(shapeBorder),
      textStyle: WidgetStatePropertyAll(labelStyle(size, texts)),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: spec.hPadding),
      ),
      minimumSize: WidgetStatePropertyAll(
        Size(48, (spec.height * density).clamp(48, 120)),
      ),
      maximumSize: const WidgetStatePropertyAll(
        Size.infinite,
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
      // The platform's own tap feedback is handed over to AppHaptics (see
      // shared/utils/app_haptics.dart) so every button doesn't double-buzz.
      enableFeedback: false,
    );
  }
}
