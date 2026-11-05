import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';

/// Themes for menu surfaces (popup menu, M3 menu/menu bar/menu button). The
/// dropdown-field menu lives in `forms/app_input_theme.dart` instead — it
/// shares the field's `InputDecorationTheme`, not this group.
abstract final class AppMenuTheme {
  static MenuStyle _menuStyle(AppColors c) => MenuStyle(
    backgroundColor: WidgetStatePropertyAll(c.surface),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
    elevation: const WidgetStatePropertyAll(AppElevation.medium),
    shape: WidgetStatePropertyAll(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: c.border),
      ),
    ),
  );

  static PopupMenuThemeData popupMenu(AppColors c, AppTextStyles t) =>
      PopupMenuThemeData(
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        textStyle: t.bodyLarge,
        elevation: AppElevation.medium,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(color: c.border),
        ),
      );

  static MenuThemeData menu(AppColors c) => MenuThemeData(style: _menuStyle(c));

  static MenuBarThemeData menuBar(AppColors c) =>
      MenuBarThemeData(style: _menuStyle(c));

  static MenuButtonThemeData menuButton(AppColors c, AppTextStyles t) =>
      MenuButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(t.bodyLarge),
          foregroundColor: WidgetStatePropertyAll(c.textPrimary),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: AppSpacing.md),
          ),
        ),
      );
}
