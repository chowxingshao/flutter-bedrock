import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';

abstract final class AppScrollbarTheme {
  static ScrollbarThemeData build(AppColors c) => ScrollbarThemeData(
    thumbColor: WidgetStatePropertyAll(c.outline.withValues(alpha: 0.5)),
    thickness: const WidgetStatePropertyAll(6),
    radius: const Radius.circular(AppRadius.pill),
    thumbVisibility: const WidgetStatePropertyAll(false),
  );
}
