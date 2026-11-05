import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';

abstract final class AppBannerTheme {
  static MaterialBannerThemeData build(AppColors c, AppTextStyles t) =>
      MaterialBannerThemeData(
        backgroundColor: c.error,
        surfaceTintColor: Colors.transparent,
        contentTextStyle: t.bodyLarge,
        elevation: AppElevation.none,
        padding: const EdgeInsets.all(AppSpacing.md),
      );
}
