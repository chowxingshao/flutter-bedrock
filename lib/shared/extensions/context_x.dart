import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_text_styles.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter/material.dart';

/// Convenience accessors on [BuildContext] to cut boilerplate in widgets.
extension ContextX on BuildContext {
  /// Localised strings for the current locale: `context.l10n.appTitle`.
  AppLocalizations get l10n => AppLocalizations.of(this);

  ThemeData get theme => Theme.of(this);
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get textTheme => Theme.of(this).textTheme;

  /// Whether the OS "reduce motion" accessibility setting is on. Feed this
  /// through `AppMotion`'s resolvers rather than reading it directly at a
  /// call site, so every surface degrades the same way.
  bool get reduceMotion => MediaQuery.disableAnimationsOf(this);

  /// Semantic colour tokens for the active theme (`context.appColors.success`).
  /// Falls back to the light palette if the extension is somehow absent.
  AppColors get appColors =>
      Theme.of(this).extension<AppColors>() ?? AppColors.light;

  /// Semantic text styles for the active theme (`context.appText.titleLarge`).
  AppTextStyles get appText =>
      Theme.of(this).extension<AppTextStyles>() ??
      AppTextStyles.from(AppColors.light);

  /// Shows a simple snackbar with [message] (default theme styling).
  void showSnackBar(String message) {
    ScaffoldMessenger.of(this)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  /// Shows a success-styled snackbar (green).
  void showSuccessSnackBar(String message) => _coloredSnackBar(
    message,
    appColors.success,
    appColors.onSuccess,
    AppIcons.success,
  );

  /// Shows an error-styled snackbar (red).
  void showErrorSnackBar(String message) => _coloredSnackBar(
    message,
    appColors.error,
    appColors.onError,
    AppIcons.error,
  );

  /// Shows an info-styled snackbar (blue).
  void showInfoSnackBar(String message) => _coloredSnackBar(
    message,
    appColors.info,
    appColors.onInfo,
    AppIcons.info,
  );

  void _coloredSnackBar(
    String message,
    Color background,
    Color foreground,
    AppIconData icon,
  ) {
    ScaffoldMessenger.of(this)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: background,
          content: Row(
            children: [
              // Figma spec: 20px; using AppIconSize.sm (18)
              AppIcon(icon, color: foreground, size: AppIconSize.sm),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(message, style: TextStyle(color: foreground)),
              ),
            ],
          ),
        ),
      );
  }
}
