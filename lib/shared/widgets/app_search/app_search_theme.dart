import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';
import 'package:flutter/material.dart';

abstract final class AppSearchTheme {
  static SearchBarThemeData searchBar(AppColors c, AppTextStyles t) =>
      SearchBarThemeData(
        backgroundColor: WidgetStatePropertyAll(c.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(AppElevation.none),
        // The app's standard control height, so the search bar lines up with
        // buttons and fields — Material's default (56) reads oversized here.
        constraints: const BoxConstraints(minHeight: AppSizes.controlHeight),
        side: WidgetStatePropertyAll(
          BorderSide(color: c.border, width: AppBorderWidth.regular),
        ),
        textStyle: WidgetStatePropertyAll(t.bodyLarge),
        hintStyle: WidgetStatePropertyAll(
          t.bodyLarge.copyWith(color: c.textSecondary),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
        ),
      );

  static SearchViewThemeData searchView(AppColors c, AppTextStyles t) =>
      SearchViewThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        dividerColor: c.divider,
        headerHintStyle: t.bodyMedium.copyWith(color: c.textSecondary),
        headerTextStyle: t.bodyLarge,
        elevation: AppElevation.medium,
      );
}
