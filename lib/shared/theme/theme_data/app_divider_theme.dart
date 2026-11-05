import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter/material.dart';

abstract final class AppDividerTheme {
  static DividerThemeData build(AppColors c) => DividerThemeData(
    color: c.divider,
    thickness: AppBorderWidth.thin,
    space: AppSpacing.md,
  );
}
