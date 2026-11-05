import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_shape.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button_style.dart';

/// Per-size geometry for [AppIconButton] (Figma `AppIconButton` · size): box +
/// glyph size vary per tier; small/large box reuse the shared [AppSizes] scale,
/// medium is the one component-specific tier ([AppSizes] has no 40 entry).
typedef IconButtonSizeSpec = ({double box, double icon});

/// Internal resolver: turns an [AppIconButton]'s `variant · tone · size` into a
/// Material [ButtonStyle]. Reuses [AppButtonStyle.resolve] for colour/overlay/
/// border (identical to [AppButton]'s) and overrides only the geometry that
/// differs for an icon-only button (always circular, square, zero-padded). Not
/// part of the widget's public API.
abstract final class AppIconButtonStyle {
  // Icon-button medium box (Figma) — component-specific; small/large reuse the
  // shared AppSizes.minTapTarget / controlHeight.
  static const double _boxMedium = 40;

  /// Box + glyph size per tier (Figma `size`).
  static IconButtonSizeSpec specFor(AppSize size) => switch (size) {
    AppSize.small => (box: AppSizes.minTapTarget, icon: AppIconSize.sm),
    AppSize.medium => (box: _boxMedium, icon: AppIconSize.sm),
    AppSize.large => (box: AppSizes.controlHeight, icon: AppIconSize.sm),
  };

  static ButtonStyle resolve({
    required AppButtonVariant variant,
    required AppTone tone,
    required AppSize size,
    required AppColors colors,
    required AppTextStyles texts,
    Color? foregroundColor,
  }) {
    final spec = specFor(size);

    // `shape` is passed arbitrarily since CircleBorder overrides it below
    // regardless.
    var style =
        AppButtonStyle.resolve(
          variant: variant,
          tone: tone,
          size: size,
          shape: AppShape.rounded,
          colors: colors,
          texts: texts,
        ).copyWith(
          shape: const WidgetStatePropertyAll(CircleBorder()),
          fixedSize: WidgetStatePropertyAll(Size.square(spec.box)),
          minimumSize: WidgetStatePropertyAll(Size.square(spec.box)),
          maximumSize: WidgetStatePropertyAll(Size.square(spec.box)),
          padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        );

    // A one-off colour (e.g. a neutral glyph outside the tone palette) wins
    // over the tone when set — mirrors AppButton's foregroundColor override.
    if (foregroundColor != null) {
      style = style.copyWith(
        foregroundColor: WidgetStatePropertyAll(foregroundColor),
        iconColor: WidgetStatePropertyAll(foregroundColor),
      );
    }

    return style;
  }
}
