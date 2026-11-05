import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_radius.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';
import 'package:flutter/material.dart';

/// Central geometry/typography for Material [Chip]s (and the [AppChip] wrapper):
/// shape and the `AppSize.small` baseline padding/label font — [AppChip]
/// overrides padding/label/icon per its `size` (medium/large), and applies the
/// per-tone colours per instance. Colocated with the widget; registered
/// centrally in `AppTheme`.
abstract final class AppChipTheme {
  static ChipThemeData build(AppColors c, AppTextStyles t) => ChipThemeData(
    backgroundColor: c.surfaceContainer,
    selectedColor: c.primaryContainer,
    disabledColor: c.disabled,
    checkmarkColor: c.onPrimaryContainer,
    // Don't let M3's elevation tint muddy an AppChip's flat per-tone fill.
    surfaceTintColor: Colors.transparent,
    labelStyle: t.bodyMedium,
    secondaryLabelStyle: t.bodyMedium.copyWith(color: c.onPrimaryContainer),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.xs,
      vertical: AppSpacing.xs,
    ),
    side: BorderSide(color: c.border),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
  );
}
