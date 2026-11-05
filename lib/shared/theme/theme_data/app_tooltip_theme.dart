import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';
import 'package:flutter/material.dart';

abstract final class AppTooltipTheme {
  static TooltipThemeData build(AppColors c, AppTextStyles t) =>
      TooltipThemeData(
        textStyle: t.labelSmall.copyWith(color: c.onInverseSurface),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: c.inverseSurface,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      );
}
