import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_shape.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';

/// Central styling for form inputs (Figma text-input system): fill, thin
/// `border` → `primary` when focused / `error` on error, M3 label/hint/helper
/// type, and the shared content padding. The default corner is
/// [AppRadius.md] (rounded); the pill shape is applied per-instance via
/// [AppInputTheme.applyShape].
///
/// This is the **shared theme for the whole `forms/` group** — every input
/// widget (`AppTextField`, `AppDropdownField`, the pickers) reads
/// `InputDecorationTheme`, so the builder lives at the group parent (here) and
/// is registered centrally in `AppTheme.build`, rather than in `theme_data/` or
/// inside any one field's folder.
abstract final class AppInputTheme {
  /// The field corner radius for a given [shape] — the forms family's local
  /// mapping of the shared, radius-free [AppShape] (rounded fields use
  /// [AppRadius.md]; pill fields use [AppRadius.pill]).
  static double radiusFor(AppShape shape) =>
      shape == AppShape.pill ? AppRadius.pill : AppRadius.md;

  /// One outlined border at [radius] (defaults to the rounded corner).
  static OutlineInputBorder outline(
    Color color, {
    double width = AppBorderWidth.thin,
    double radius = AppRadius.md,
  }) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(radius),
    borderSide: BorderSide(color: color, width: width),
  );

  /// Re-applies the field borders at the [shape]'s radius. Rounded fields use
  /// the theme default (no-op); pill fields override all six border states.
  static InputDecoration applyShape(
    InputDecoration base,
    AppColors c,
    AppShape shape,
  ) {
    if (shape == AppShape.rounded) return base;
    final r = radiusFor(shape);
    return base.copyWith(
      border: outline(c.border, radius: r),
      enabledBorder: outline(c.border, radius: r),
      focusedBorder: outline(c.primary, radius: r),
      errorBorder: outline(c.error, radius: r),
      focusedErrorBorder: outline(c.error, radius: r),
      disabledBorder: outline(Colors.transparent, radius: r),
    );
  }

  /// The ambient [InputDecorationTheme] with the [shape]'s corner radius — for
  /// widgets built on [DropdownMenu] (which take an `inputDecorationTheme`, not
  /// an `InputDecoration`). Rounded returns the theme unchanged.
  static InputDecorationThemeData shaped(
    BuildContext context,
    AppColors c,
    AppShape shape,
  ) {
    final base = Theme.of(context).inputDecorationTheme;
    if (shape == AppShape.rounded) return base;
    final r = radiusFor(shape);
    return base.copyWith(
      border: outline(c.border, radius: r),
      enabledBorder: outline(c.border, radius: r),
      focusedBorder: outline(c.primary, radius: r),
      errorBorder: outline(c.error, radius: r),
      focusedErrorBorder: outline(c.error, radius: r),
      disabledBorder: outline(Colors.transparent, radius: r),
    );
  }

  static InputDecorationTheme build(AppColors c, AppTextStyles t) {
    return InputDecorationTheme(
      filled: true,
      // Disabled/read-only fields read muted; active fields sit on the surface.
      fillColor: WidgetStateColor.resolveWith(
        (states) =>
            states.contains(WidgetState.disabled) ? c.disabled : c.surface,
      ),
      labelStyle: t.labelLarge.copyWith(color: c.textSecondary),
      hintStyle: t.bodyLarge.copyWith(color: c.textSecondary),
      errorStyle: t.bodySmall.copyWith(color: c.error),
      helperStyle: t.bodySmall.copyWith(color: c.textSecondary),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      border: outline(c.border),
      enabledBorder: outline(c.border),
      focusedBorder: outline(c.primary),
      errorBorder: outline(c.error),
      focusedErrorBorder: outline(c.error),
      disabledBorder: outline(Colors.transparent),
      prefixIconColor: c.textSecondary,
      suffixIconColor: c.textSecondary,
      // Full interactive-sized icon slots, with no maxWidth so a suffix (e.g. a
      // dropdown arrow) isn't clamped to the glyph width.
      prefixIconConstraints: const BoxConstraints(
        minWidth: AppSizes.controlHeight,
        minHeight: AppSizes.controlHeight,
      ),
      suffixIconConstraints: const BoxConstraints(
        minWidth: AppSizes.controlHeight,
        minHeight: AppSizes.controlHeight,
      ),
    );
  }

  /// The [DropdownMenuThemeData] for [AppDropdownField] (its only consumer) —
  /// lives here, not `app_menu/`, because it reuses this group's field
  /// decoration rather than the standalone menu surface theme.
  static DropdownMenuThemeData dropdownMenu(AppColors c, AppTextStyles t) =>
      DropdownMenuThemeData(
        textStyle: t.bodyLarge,
        menuStyle: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(c.surface),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          elevation: const WidgetStatePropertyAll(AppElevation.medium),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.md),
              side: BorderSide(color: c.border),
            ),
          ),
        ),
        // Reuse the shared input decoration so a DropdownMenu's field matches
        // AppTextField / AppDatePicker exactly.
        inputDecorationTheme: build(c, t),
      );
}
