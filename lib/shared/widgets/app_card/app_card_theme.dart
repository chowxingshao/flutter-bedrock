import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter/material.dart';

abstract final class AppCardTheme {
  static CardThemeData build(AppColors c) => CardThemeData(
    color: c.surface,
    surfaceTintColor: Colors.transparent,
    shadowColor: c.shadow,
    elevation: AppElevation.high,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      side: BorderSide(color: c.border),
    ),
    margin: EdgeInsets.zero,
  );
}
