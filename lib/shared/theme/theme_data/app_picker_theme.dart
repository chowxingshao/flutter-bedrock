import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';

abstract final class AppPickerTheme {
  static DatePickerThemeData datePicker(AppColors c, AppTextStyles t) =>
      DatePickerThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: c.primary,
        headerForegroundColor: c.onPrimary,
        elevation: AppElevation.modal,
        dayStyle: t.bodyLarge,
        todayBorder: BorderSide(color: c.primary),
      );

  static TimePickerThemeData timePicker(AppColors c, AppTextStyles t) =>
      TimePickerThemeData(
        backgroundColor: c.surface,
        dialBackgroundColor: c.surfaceVariant,
        dialHandColor: c.primary,
        hourMinuteColor: c.surfaceVariant,
        hourMinuteTextColor: c.textPrimary,
        entryModeIconColor: c.textSecondary,
        helpTextStyle: t.bodyLarge.copyWith(color: c.textSecondary),
      );
}
