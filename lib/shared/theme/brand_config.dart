import 'package:flutter/material.dart';

/// Project branding, independent of user appearance preferences.
@immutable
class BrandConfig {
  const BrandConfig({
    this.primary = const Color(0xFF2563EB),
    this.fontFamily,
    this.radius = 12,
    this.borderWidth = 1,
    this.density = 1,
  }) : assert(radius >= 0, 'Radius must be nonnegative'),
       assert(borderWidth >= 0, 'Border width must be nonnegative'),
       assert(density > 0, 'Density must be positive');
  final Color primary;
  final String? fontFamily;
  final double radius;
  final double borderWidth;
  final double density;
}
