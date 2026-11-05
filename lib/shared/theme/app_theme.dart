import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/app_color_scheme.dart';
import 'package:flutter_bedrock/shared/theme/app_design_tokens.dart';
import 'package:flutter_bedrock/shared/theme/brand_config.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';
import 'package:flutter_bedrock/shared/theme/theme_data/app_bottom_sheet_theme.dart';
import 'package:flutter_bedrock/shared/theme/theme_data/app_divider_theme.dart';
import 'package:flutter_bedrock/shared/theme/theme_data/app_list_tile_theme.dart';
import 'package:flutter_bedrock/shared/theme/theme_data/app_navigation_theme.dart';
import 'package:flutter_bedrock/shared/theme/theme_data/app_page_transitions_theme.dart';
import 'package:flutter_bedrock/shared/theme/theme_data/app_picker_theme.dart';
import 'package:flutter_bedrock/shared/theme/theme_data/app_progress_indicator_theme.dart';
import 'package:flutter_bedrock/shared/theme/theme_data/app_scrollbar_theme.dart';
import 'package:flutter_bedrock/shared/theme/theme_data/app_slider_theme.dart';
import 'package:flutter_bedrock/shared/theme/theme_data/app_snackbar_theme.dart';
import 'package:flutter_bedrock/shared/theme/theme_data/app_tab_bar_theme.dart';
import 'package:flutter_bedrock/shared/theme/theme_data/app_toggle_theme.dart';
import 'package:flutter_bedrock/shared/theme/theme_data/app_tooltip_theme.dart';
import 'package:flutter_bedrock/shared/theme/theme_variant.dart';
import 'package:flutter_bedrock/shared/widgets/app_badge/app_badge_theme.dart';
import 'package:flutter_bedrock/shared/widgets/app_banner/app_banner_theme.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button_theme.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card_theme.dart';
import 'package:flutter_bedrock/shared/widgets/app_chip/app_chip_theme.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon_theme.dart';
import 'package:flutter_bedrock/shared/widgets/app_menu/app_menu_theme.dart';
import 'package:flutter_bedrock/shared/widgets/app_search/app_search_theme.dart';
import 'package:flutter_bedrock/shared/widgets/app_segmented_button/app_segmented_button_theme.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_input_theme.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_app_bar/app_app_bar_theme.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_dialog_theme.dart';

/// Assembles a complete [ThemeData] for a theme world.
///
/// A Material [ColorScheme] is derived from the semantic [AppColors] (so
/// built-in widgets and `Theme.of(context).colorScheme` stay correct), the
/// [AppColors]/[AppTextStyles] are registered as extensions (read via
/// `context.appColors` / `context.appText`), and every component sub-theme is
/// wired from the tokens.
abstract final class AppTheme {
  /// Builds light and dark variants of the same project brand.
  static ThemeData forBrightness(
    Brightness brightness, {
    BrandConfig brand = const BrandConfig(),
  }) {
    final material = ColorScheme.fromSeed(
      seedColor: brand.primary,
      brightness: brightness,
    );
    final base = brightness == Brightness.dark
        ? AppColors.dark
        : AppColors.light;
    final colors = base.copyWith(
      primary: material.primary,
      onPrimary: material.onPrimary,
      primaryContainer: material.primaryContainer,
      onPrimaryContainer: material.onPrimaryContainer,
      background: material.surface,
      surface: material.surface,
      surfaceVariant: material.surfaceContainerHighest,
      surfaceContainer: material.surfaceContainer,
      border: material.outlineVariant,
      divider: material.outlineVariant,
      outline: material.outline,
      textPrimary: material.onSurface,
      textSecondary: material.onSurfaceVariant,
    );
    final theme = build(
      AppThemeSpec(colors: colors, fontFamily: brand.fontFamily),
    );
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(brand.radius),
    );
    OutlineInputBorder border(Color color, [double? width]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(brand.radius),
          borderSide: BorderSide(
            color: color,
            width: width ?? brand.borderWidth,
          ),
        );
    final style = ButtonStyle(
      shape: WidgetStatePropertyAll(shape),
      minimumSize: WidgetStatePropertyAll(
        Size(48, (48 * brand.density).clamp(48, 96)),
      ),
      tapTargetSize: MaterialTapTargetSize.padded,
    );
    return theme.copyWith(
      extensions: [...theme.extensions.values, AppDesignTokens.from(brand)],
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      cardTheme: theme.cardTheme.copyWith(shape: shape),
      dialogTheme: theme.dialogTheme.copyWith(shape: shape),
      bottomSheetTheme: theme.bottomSheetTheme.copyWith(shape: shape),
      filledButtonTheme: FilledButtonThemeData(
        style: theme.filledButtonTheme.style?.merge(style),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: theme.elevatedButtonTheme.style?.merge(style),
      ),
      textButtonTheme: TextButtonThemeData(
        style: theme.textButtonTheme.style?.merge(style),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: theme.outlinedButtonTheme.style
            ?.merge(style)
            .copyWith(
              side: WidgetStatePropertyAll(
                BorderSide(color: colors.outline, width: brand.borderWidth),
              ),
            ),
      ),
      floatingActionButtonTheme: theme.floatingActionButtonTheme.copyWith(
        shape: shape,
      ),
      inputDecorationTheme: theme.inputDecorationTheme.copyWith(
        border: border(colors.border),
        enabledBorder: border(colors.border),
        focusedBorder: border(colors.primary, brand.borderWidth + 1),
        errorBorder: border(colors.error),
        focusedErrorBorder: border(colors.error, brand.borderWidth + 1),
        disabledBorder: border(colors.disabled),
      ),
    );
  }

  static ThemeData of([
    AppColorScheme scheme = AppColorScheme.sage,
    String? fontFamily = kAppFontFamily,
  ]) => build(AppThemeSpec.of(scheme, fontFamily));

  static ThemeData build(AppThemeSpec spec) {
    final c = spec.colors;
    final t = spec.texts;

    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: c.primary,
          brightness: spec.brightness,
        ).copyWith(
          primary: c.primary,
          onPrimary: c.onPrimary,
          primaryContainer: c.primaryContainer,
          onPrimaryContainer: c.onPrimaryContainer,
          secondary: c.secondary,
          onSecondary: c.onSecondary,
          tertiary: c.tertiary,
          onTertiary: c.onTertiary,
          error: c.error,
          onError: c.onError,
          surface: c.surface,
          onSurface: c.textPrimary,
          onSurfaceVariant: c.textSecondary,
          outline: c.outline,
          outlineVariant: c.border,
          shadow: c.shadow,
          scrim: c.scrim,
          inverseSurface: c.inverseSurface,
          onInverseSurface: c.onInverseSurface,
        );

    final base = ThemeData(
      useMaterial3: true,
      brightness: spec.brightness,
      colorScheme: colorScheme,
      // Apply the variant's font to widgets that don't read a TextTheme slot.
      fontFamily: t.bodyLarge.fontFamily,
    );

    return base.copyWith(
      scaffoldBackgroundColor: c.background,
      canvasColor: c.surface,
      dividerColor: c.divider,
      shadowColor: c.shadow,
      textTheme: _textTheme(base.textTheme, t),
      extensions: [c, t],

      // Top-level chrome.
      appBarTheme: AppAppBarTheme.build(c, t),
      bottomAppBarTheme: AppNavigationTheme.bottomAppBar(c),
      iconTheme: AppIconTheme.primary(c),
      pageTransitionsTheme: AppPageTransitionsTheme.build,
      scrollbarTheme: AppScrollbarTheme.build(c),
      dividerTheme: AppDividerTheme.build(c),

      // Surfaces.
      cardTheme: AppCardTheme.build(c),
      dialogTheme: AppDialogTheme.build(c, t),
      bottomSheetTheme: AppBottomSheetTheme.build(c),
      drawerTheme: AppNavigationTheme.drawer(c),

      // Feedback.
      snackBarTheme: AppSnackBarTheme.build(c, t),
      bannerTheme: AppBannerTheme.build(c, t),
      tooltipTheme: AppTooltipTheme.build(c, t),
      badgeTheme: AppBadgeTheme.build(c, t),
      progressIndicatorTheme: AppProgressIndicatorTheme.build(c),

      // Buttons.
      filledButtonTheme: AppButtonTheme.filled(c, t),
      elevatedButtonTheme: AppButtonTheme.elevated(c, t),
      outlinedButtonTheme: AppButtonTheme.outlined(c, t),
      textButtonTheme: AppButtonTheme.text(c, t),
      iconButtonTheme: AppButtonTheme.icon(c, t),
      floatingActionButtonTheme: AppButtonTheme.fab(c, t),
      segmentedButtonTheme: AppSegmentedButtonTheme.build(c, t),

      // Inputs & selection controls.
      inputDecorationTheme: AppInputTheme.build(c, t),
      chipTheme: AppChipTheme.build(c, t),
      checkboxTheme: AppToggleTheme.checkbox(c),
      radioTheme: AppToggleTheme.radio(c),
      switchTheme: AppToggleTheme.switchTheme(c),
      sliderTheme: AppSliderTheme.build(c),

      // Lists & expansion.
      listTileTheme: AppListTileTheme.listTile(c, t),
      expansionTileTheme: AppListTileTheme.expansionTile(c),

      // Navigation.
      tabBarTheme: AppTabBarTheme.build(c, t),
      navigationBarTheme: AppNavigationTheme.navigationBar(c, t),
      bottomNavigationBarTheme: AppNavigationTheme.bottomNavigationBar(c, t),
      navigationRailTheme: AppNavigationTheme.navigationRail(c, t),
      navigationDrawerTheme: AppNavigationTheme.navigationDrawer(c, t),

      // Menus.
      popupMenuTheme: AppMenuTheme.popupMenu(c, t),
      menuTheme: AppMenuTheme.menu(c),
      menuBarTheme: AppMenuTheme.menuBar(c),
      menuButtonTheme: AppMenuTheme.menuButton(c, t),
      dropdownMenuTheme: AppInputTheme.dropdownMenu(c, t),

      // Search & pickers.
      searchBarTheme: AppSearchTheme.searchBar(c, t),
      searchViewTheme: AppSearchTheme.searchView(c, t),
      datePickerTheme: AppPickerTheme.datePicker(c, t),
      timePickerTheme: AppPickerTheme.timePicker(c, t),
    );
  }

  /// Projects the semantic [AppTextStyles] onto Material's [TextTheme] so
  /// built-in widgets render with the app's type scale.
  static TextTheme _textTheme(TextTheme base, AppTextStyles t) => base.copyWith(
    displayLarge: t.displayLarge,
    displayMedium: t.displayMedium,
    displaySmall: t.displaySmall,
    headlineLarge: t.headlineLarge,
    headlineMedium: t.headlineMedium,
    headlineSmall: t.headlineSmall,
    titleLarge: t.titleLarge,
    titleMedium: t.titleMedium,
    titleSmall: t.titleSmall,
    bodyLarge: t.bodyLarge,
    bodyMedium: t.bodyMedium,
    bodySmall: t.bodySmall,
    labelLarge: t.labelLarge,
    labelMedium: t.labelMedium,
    labelSmall: t.labelSmall,
  );
}
