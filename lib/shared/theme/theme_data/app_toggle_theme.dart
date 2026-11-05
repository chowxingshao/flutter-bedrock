import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter/material.dart';

/// Themes for the boolean selection controls (checkbox, radio, switch).
abstract final class AppToggleTheme {
  static CheckboxThemeData checkbox(AppColors c) => CheckboxThemeData(
    fillColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? c.primary
          : Colors.transparent,
    ),
    checkColor: WidgetStatePropertyAll(c.onPrimary),
    side: BorderSide(color: c.outline, width: AppBorderWidth.regular),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.sm),
    ),
  );

  static RadioThemeData radio(AppColors c) => RadioThemeData(
    fillColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected) ? c.primary : c.outline,
    ),
  );

  // Figma AppSwitch: white thumb; solid green (primary) track when on, solid
  // grey (outline) when off; muted (container/disabled) when disabled; no track
  // outline ring.
  static SwitchThemeData switchTheme(AppColors c) => SwitchThemeData(
    thumbColor: WidgetStatePropertyAll(c.surface),
    trackColor: WidgetStateProperty.resolveWith((states) {
      final on = states.contains(WidgetState.selected);
      if (states.contains(WidgetState.disabled)) {
        return on ? c.primaryContainer : c.disabled;
      }
      return on ? c.primary : c.outline;
    }),
    trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
  );
}
