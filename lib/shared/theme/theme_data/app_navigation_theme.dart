import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';

/// Themes for the navigation surfaces (bottom nav bar, M3 navigation bar/rail/
/// drawer, drawer, bottom app bar).
abstract final class AppNavigationTheme {
  static NavigationBarThemeData navigationBar(AppColors c, AppTextStyles t) =>
      NavigationBarThemeData(
        backgroundColor: c.surface,
        indicatorColor: c.primaryContainer,
        indicatorShape: const StadiumBorder(),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        surfaceTintColor: Colors.transparent,
        elevation: AppElevation.none,
        labelTextStyle: WidgetStatePropertyAll(
          t.labelMedium.copyWith(color: c.textSecondary),
        ),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: AppIconSize.md,
            color: states.contains(WidgetState.selected)
                ? c.onPrimaryContainer
                : c.textSecondary,
          ),
        ),
      );

  static BottomNavigationBarThemeData bottomNavigationBar(
    AppColors c,
    AppTextStyles t,
  ) => BottomNavigationBarThemeData(
    backgroundColor: Colors.transparent,
    selectedItemColor: c.primary,
    unselectedItemColor: c.textSecondary,
    selectedLabelStyle: t.bodyMedium.copyWith(color: c.textSecondary),
    unselectedLabelStyle: t.bodyMedium.copyWith(color: c.textSecondary),
    type: BottomNavigationBarType.fixed,
    elevation: AppElevation.medium,
    showSelectedLabels: true,
    showUnselectedLabels: true,
  );

  static NavigationRailThemeData navigationRail(AppColors c, AppTextStyles t) =>
      NavigationRailThemeData(
        backgroundColor: c.surface,
        indicatorColor: c.primaryContainer,
        selectedIconTheme: IconThemeData(color: c.onPrimaryContainer),
        unselectedIconTheme: IconThemeData(color: c.textSecondary),
        selectedLabelTextStyle: t.bodyLarge.copyWith(color: c.primary),
        unselectedLabelTextStyle: t.bodyLarge.copyWith(
          color: c.textSecondary,
        ),
        useIndicator: true,
      );

  static NavigationDrawerThemeData navigationDrawer(
    AppColors c,
    AppTextStyles t,
  ) => NavigationDrawerThemeData(
    backgroundColor: c.surface,
    surfaceTintColor: Colors.transparent,
    indicatorColor: c.primaryContainer,
    labelTextStyle: WidgetStatePropertyAll(t.bodyLarge),
  );

  static DrawerThemeData drawer(AppColors c) => DrawerThemeData(
    backgroundColor: c.surface,
    surfaceTintColor: Colors.transparent,
    scrimColor: c.scrim,
  );

  static BottomAppBarThemeData bottomAppBar(AppColors c) =>
      BottomAppBarThemeData(
        color: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: AppElevation.low,
        shadowColor: c.shadow,
      );
}
