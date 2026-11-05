import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';

abstract final class AppTabBarTheme {
  static TabBarThemeData build(AppColors c, AppTextStyles t) => TabBarThemeData(
    labelColor: c.primary,
    unselectedLabelColor: c.textSecondary,
    labelStyle: t.titleMedium,
    unselectedLabelStyle: t.bodyLarge,
    indicatorColor: c.primary,
    indicatorSize: TabBarIndicatorSize.label,
    dividerColor: Colors.transparent,
  );
}
