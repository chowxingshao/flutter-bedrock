import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';

abstract final class AppProgressIndicatorTheme {
  static ProgressIndicatorThemeData build(AppColors c) =>
      ProgressIndicatorThemeData(
        color: c.primary,
        linearTrackColor: c.surfaceVariant,
        circularTrackColor: c.surfaceVariant,
        refreshBackgroundColor: c.surface,
      );
}
