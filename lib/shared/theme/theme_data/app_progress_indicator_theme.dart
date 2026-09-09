import 'package:app_template/shared/theme/resources/app_colors.dart';
import 'package:flutter/material.dart';

abstract final class AppProgressIndicatorTheme {
  static ProgressIndicatorThemeData build(AppColors c) =>
      ProgressIndicatorThemeData(
        color: c.primary,
        linearTrackColor: c.surfaceVariant,
        circularTrackColor: c.surfaceVariant,
        refreshBackgroundColor: c.surface,
      );
}
