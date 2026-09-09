import 'package:app_template/shared/theme/enums/app_size.dart';
import 'package:app_template/shared/theme/resources/app_dimens.dart';

/// Per-size geometry for an [AppIconWithContainer] (Figma `size`): the
/// container box and its icon glyph scale together from one tier instead of
/// being set independently — mirrors [AppButtonStyle]/[AppChipStyle].
typedef IconContainerSizeSpec = ({double containerSize, double iconSize});

/// Internal resolver: turns an [AppIconWithContainer]'s `size` into its
/// [IconContainerSizeSpec]. Not part of the widget's public API.
abstract final class AppIconWithContainerStyle {
  // Figma doesn't name this tier's box; reproduces the widget's former
  // default look (a 24px glyph padded by 8px on each side).
  static const double _mediumContainerSize =
      AppIconSize.md + AppSpacing.sm * 2;

  static IconContainerSizeSpec specFor(AppSize size) => switch (size) {
    AppSize.small => (
      containerSize: AppSizes.minTapTarget,
      iconSize: AppIconSize.sm,
    ),
    AppSize.medium => (
      containerSize: _mediumContainerSize,
      iconSize: AppIconSize.md,
    ),
    AppSize.large => (
      containerSize: AppIconSize.xl,
      iconSize: AppIconSize.md
    ),
  };
}
