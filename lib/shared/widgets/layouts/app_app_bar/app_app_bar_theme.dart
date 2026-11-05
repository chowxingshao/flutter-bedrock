import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_elevation.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_icon_size.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Chrome for the app bar. The bar is **transparent** (no fill, no elevation)
/// so the app's full-page background gradient shows through behind it; the
/// `AppAppBar` widget only supplies content (title/leading/actions), never these
/// visual properties.
abstract final class AppAppBarTheme {
  static AppBarTheme build(AppColors c, AppTextStyles t) => AppBarTheme(
    centerTitle: true,
    backgroundColor: Colors.transparent,
    foregroundColor: c.textPrimary,
    surfaceTintColor: Colors.transparent,
    elevation: AppElevation.none,
    scrolledUnderElevation: AppElevation.none,
    titleTextStyle: t.titleLarge,
    iconTheme: IconThemeData(color: c.textPrimary, size: AppIconSize.md),
    actionsIconTheme: IconThemeData(color: c.textPrimary, size: AppIconSize.md),
    // Status-bar icon brightness follows the real theme (the transparent bar
    // would otherwise be misread as "light").
    systemOverlayStyle: c.brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark,
  );
}
