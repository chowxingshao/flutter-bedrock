import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';

/// Base themes for every button flavour, sharing one rounded, full-height shape.
///
/// These set the app-wide defaults for **raw** Material buttons. [AppButton] and
/// [AppIconButton] override the per-instance variant/tone/size/shape on top of
/// these via their own `_style` resolver. Colocated with the widget
/// (`app_button/`); registered centrally in `AppTheme.build`.
abstract final class AppButtonTheme {
  static RoundedRectangleBorder get _shape =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg));

  static const Size _minSize = Size.fromHeight(AppSizes.controlHeight);

  // No resource token covers a highlight-overlay alpha — named locally.
  static const double _highlightAlpha = 0.1;

  static FilledButtonThemeData filled(AppColors c, AppTextStyles t) =>
      FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: _minSize,
          textStyle: t.labelLarge,
          shape: _shape,
          backgroundColor: c.primary,
          foregroundColor: c.onPrimary,
          disabledBackgroundColor: c.disabled,
          disabledForegroundColor: c.textDisabled,
        ),
      );

  static ElevatedButtonThemeData elevated(AppColors c, AppTextStyles t) =>
      ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: _minSize,
          textStyle: t.labelLarge,
          shape: _shape,
          elevation: AppElevation.low,
          backgroundColor: c.surface,
          foregroundColor: c.primary,
          shadowColor: c.shadow,
        ),
      );

  static OutlinedButtonThemeData outlined(AppColors c, AppTextStyles t) =>
      OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: _minSize,
          textStyle: t.labelLarge.copyWith(color: c.primary),
          shape: _shape,
          foregroundColor: c.primary,
          side: BorderSide(color: c.primary),
        ),
      );

  static TextButtonThemeData text(AppColors c, AppTextStyles t) =>
      TextButtonThemeData(
        style: TextButton.styleFrom(
          textStyle: t.labelLarge.copyWith(color: c.primary),
          foregroundColor: c.primary,
        ),
      );

  static IconButtonThemeData icon(AppColors c, AppTextStyles t) =>
      IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: c.textPrimary,
          highlightColor: c.primary.withValues(alpha: _highlightAlpha),
        ),
      );

  static FloatingActionButtonThemeData fab(AppColors c, AppTextStyles t) =>
      FloatingActionButtonThemeData(
        backgroundColor: c.surface,
        foregroundColor: c.textPrimary,
        elevation: AppElevation.medium,
        focusElevation: AppElevation.high,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      );
}
