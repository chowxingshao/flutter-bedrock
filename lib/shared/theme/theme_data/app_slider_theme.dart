import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';

abstract final class AppSliderTheme {
  static SliderThemeData build(AppColors c) => SliderThemeData(
    activeTrackColor: c.primary,
    inactiveTrackColor: c.surfaceVariant,
    thumbColor: c.primary,
    overlayColor: c.primary.withValues(alpha: 0.12),
    valueIndicatorColor: c.inverseSurface,
    activeTickMarkColor: c.onPrimary,
    inactiveTickMarkColor: c.outline,
  );
}
