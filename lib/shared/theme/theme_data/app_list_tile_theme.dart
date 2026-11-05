import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';

abstract final class AppListTileTheme {
  static ListTileThemeData listTile(AppColors c, AppTextStyles t) =>
      ListTileThemeData(
        iconColor: c.textSecondary,
        textColor: c.textPrimary,
        titleTextStyle: t.labelLarge,
        subtitleTextStyle: t.bodyMedium.copyWith(color: c.textSecondary),
        leadingAndTrailingTextStyle: t.bodyLarge.copyWith(
          color: c.textSecondary,
        ),
        selectedColor: c.primary,
        selectedTileColor: c.primary.withValues(alpha: 0.08),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        horizontalTitleGap: AppSpacing.md,
        minVerticalPadding: AppSpacing.sm,
        minLeadingWidth: AppIconSize.md,
        //contentPadding: EdgeInsets.zero,
      );

  static ExpansionTileThemeData expansionTile(AppColors c) =>
      ExpansionTileThemeData(
        backgroundColor: c.surface,
        collapsedBackgroundColor: c.surface,
        textColor: c.primary,
        collapsedTextColor: c.textPrimary,
        iconColor: c.primary,
        collapsedIconColor: c.textSecondary,
      );
}
