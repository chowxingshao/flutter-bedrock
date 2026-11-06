import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';

/// Resolved semantic palette and optional local typography for a theme build.
@immutable
class AppThemeSpec {
  AppThemeSpec({required this.colors, String? fontFamily})
    : texts = AppTextStyles.from(colors, fontFamily: fontFamily);
  final AppColors colors;
  final AppTextStyles texts;
  Brightness get brightness => colors.brightness;
}
