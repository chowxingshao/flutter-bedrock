import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/brand_config.dart';

@immutable
class AppDesignTokens extends ThemeExtension<AppDesignTokens> {
  const AppDesignTokens({
    this.radius = 12,
    this.borderWidth = 1,
    this.density = 1,
  });
  factory AppDesignTokens.from(BrandConfig brand) => AppDesignTokens(
    radius: brand.radius,
    borderWidth: brand.borderWidth,
    density: brand.density,
  );
  factory AppDesignTokens.of(BuildContext context) =>
      Theme.of(context).extension<AppDesignTokens>() ?? const AppDesignTokens();
  final double radius;
  final double borderWidth;
  final double density;
  @override
  AppDesignTokens copyWith({
    double? radius,
    double? borderWidth,
    double? density,
  }) => AppDesignTokens(
    radius: radius ?? this.radius,
    borderWidth: borderWidth ?? this.borderWidth,
    density: density ?? this.density,
  );
  @override
  AppDesignTokens lerp(covariant AppDesignTokens? other, double t) =>
      other == null
      ? this
      : AppDesignTokens(
          radius: radius + (other.radius - radius) * t,
          borderWidth: borderWidth + (other.borderWidth - borderWidth) * t,
          density: density + (other.density - density) * t,
        );
}
