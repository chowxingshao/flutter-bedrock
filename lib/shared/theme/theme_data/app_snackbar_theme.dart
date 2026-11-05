import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';
import 'package:flutter/material.dart';

abstract final class AppSnackBarTheme {
  static SnackBarThemeData build(AppColors c, AppTextStyles t) =>
      SnackBarThemeData(
        backgroundColor: c.inverseSurface,
        contentTextStyle: t.bodyLarge.copyWith(color: c.onInverseSurface),
        actionTextColor: c.primary,
        behavior: SnackBarBehavior.floating,
        elevation: AppElevation.medium,
        insetPadding: const EdgeInsets.all(AppSpacing.md),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      );
}
