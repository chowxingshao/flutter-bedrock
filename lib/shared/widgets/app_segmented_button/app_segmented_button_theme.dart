import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';
import 'package:flutter/material.dart';

/// [SegmentedButtonThemeData] for Material's stock `SegmentedButton` — used
/// directly by `leave_form_screen`'s mode toggle (multiple dates / a range).
/// The app's other single-select controls use `AppChoiceChips` instead (a
/// scrollable `ChoiceChip` row, themed by `AppChipTheme`, not this).
abstract final class AppSegmentedButtonTheme {
  static SegmentedButtonThemeData build(AppColors c, AppTextStyles t) =>
      SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          textStyle: t.labelLarge,
          backgroundColor: c.surface,
          foregroundColor: c.textSecondary,
          selectedBackgroundColor: c.primary,
          selectedForegroundColor: c.onPrimary,
          // No outer border or inter-segment dividers.
          side: BorderSide.none,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
        ),
      );
}
