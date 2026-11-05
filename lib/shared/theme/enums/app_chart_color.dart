import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';

/// One of the six categorical chart/tag accents (`AppColors.chart1`…`chart6`).
///
/// Shared across every component that needs a varied, non-semantic colour per
/// item (avatars, decorative cards, calendar dots, …) so the same six-colour
/// cycle is used everywhere instead of each call site re-declaring its own
/// palette list. Its home is `shared/theme/enums/` (one shared enum per file),
/// alongside [AppTone] (for semantic/status colour) and `AppShape`.
enum AppChartColor { chart1, chart2, chart3, chart4, chart5, chart6 }

extension AppChartColorX on AppChartColor {
  /// The raw categorical tint — translucent by design.
  Color resolve(AppColors c) => switch (this) {
    AppChartColor.chart1 => c.chart1,
    AppChartColor.chart2 => c.chart2,
    AppChartColor.chart3 => c.chart3,
    AppChartColor.chart4 => c.chart4,
    AppChartColor.chart5 => c.chart5,
    AppChartColor.chart6 => c.chart6,
  };

  /// The tint blended opaque over [AppColors.surface], for a solid fill
  /// (initials over a see-through circle are unreadable).
  Color fill(AppColors c) => Color.alphaBlend(resolve(c), c.surface);
}
