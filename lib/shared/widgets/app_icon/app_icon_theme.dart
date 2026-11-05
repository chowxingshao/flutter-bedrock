import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter/material.dart';

abstract final class AppIconTheme {
  static IconThemeData primary(AppColors c) =>
      IconThemeData(color: c.textPrimary, size: AppIconSize.md);

  static IconThemeData onPrimary(AppColors c) =>
      IconThemeData(color: c.onPrimary, size: AppIconSize.md);
}
