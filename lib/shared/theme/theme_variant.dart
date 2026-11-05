import 'package:flutter_bedrock/shared/theme/app_color_scheme.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';
import 'package:flutter/material.dart';

/// The app-wide font. Any Google Fonts family name works (e.g. 'Inter',
/// 'Nunito', 'Roboto'); set to `null` for the platform default. Change this one
/// line to restyle every text in the app. A world can override it per skin.
//
// Nullable by design so it can be flipped to `null` for the platform font.
// ignore: unnecessary_nullable_for_final_variable_declarations
const String? kAppFontFamily = 'Montserrat'; // Figma design system font.
// 'Elms Sans'
// 'Fredoka'
// 'Geomini'

/// A complete description of one theme world: palette + type scale.
/// `AppTheme.build` turns this into a [ThemeData]. There is no separate
/// light/dark axis — each [AppColorScheme] world already carries its own
/// brightness (see [AppColorScheme.colors]).
@immutable
class AppThemeSpec {
  AppThemeSpec({required this.colors, String? fontFamily})
    : texts = AppTextStyles.from(colors, fontFamily: fontFamily);

  /// Registry: maps a colour world to its concrete spec. Defaults to [sage]
  /// (the template's default) and the shipped default font so existing call
  /// sites (and tests) stay unchanged.
  factory AppThemeSpec.of([
    AppColorScheme scheme = AppColorScheme.sage,
    String? fontFamily = kAppFontFamily,
  ]) => AppThemeSpec(colors: scheme.colors, fontFamily: fontFamily);

  final AppColors colors;
  final AppTextStyles texts;

  Brightness get brightness => colors.brightness;
}
