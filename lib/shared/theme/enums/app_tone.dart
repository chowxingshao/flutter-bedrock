import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter/widgets.dart';

/// Semantic tone / intent, mapped to the theme's colour roles.
///
/// Shared across every toned component (AppChip, the app dialogs, and future
/// badge / tonal-button uses) so a tone reads identically everywhere. This is
/// the one cross-cutting UI enum — component-specific enums (shape, variant,
/// type) stay in their own widget. Its home is `shared/theme/enums/` (one shared
/// enum per file); components that use it re-export it (e.g. `AppChip`).
enum AppTone {
  primary,
  secondary,
  tertiary,
  success,
  warning,
  info,
  error,
}

/// The resolved colour set for a tone against the current [AppColors]:
/// [color]/[onColor] for a **solid** fill, [container]/[onContainer] for a
/// **soft** (tinted) fill.
typedef ToneColors = ({
  Color color,
  Color onColor,
  Color container,
  Color onContainer,
});

/// Resolves an [AppTone] to concrete colours from the active [AppColors]. This
/// is the single place tone→colour mapping lives, so every toned component picks
/// colours identically and restyles centrally.
extension AppToneX on AppTone {
  ToneColors resolve(AppColors c) => switch (this) {
    AppTone.primary => (
      color: c.primary,
      onColor: c.onPrimary,
      container: c.primaryContainer,
      onContainer: c.onPrimaryContainer,
    ),
    AppTone.secondary => (
      color: c.secondary,
      onColor: c.onSecondary,
      container: c.secondaryContainer,
      onContainer: c.onSecondaryContainer,
    ),
    AppTone.tertiary => (
      color: c.tertiary,
      onColor: c.onTertiary,
      container: c.tertiaryContainer,
      onContainer: c.onTertiaryContainer,
    ),
    AppTone.success => (
      color: c.success,
      onColor: c.onSuccess,
      container: c.successContainer,
      onContainer: c.onSuccessContainer,
    ),
    AppTone.warning => (
      color: c.warning,
      onColor: c.onWarning,
      container: c.warningContainer,
      onContainer: c.onWarningContainer,
    ),
    AppTone.info => (
      color: c.info,
      onColor: c.onInfo,
      container: c.infoContainer,
      onContainer: c.onInfoContainer,
    ),
    AppTone.error => (
      color: c.error,
      onColor: c.onError,
      container: c.errorContainer,
      onContainer: c.onErrorContainer,
    ),
  };
}
