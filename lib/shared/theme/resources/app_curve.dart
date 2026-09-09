import 'package:flutter/animation.dart';

/// Animation curves for theme transitions, reveals, and micro-interactions.
///
/// Backs the native transitions, the Motor `CurvedMotion` presets (see
/// `AppMotion`), and the `flutter_animate` reveal effect chains — one curve
/// vocabulary shared by all three motion engines.
abstract final class AppCurve {
  /// Enters, settles, slides, counts, reveals. The house default.
  static const Curve enter = Curves.easeOutCubic;

  /// Exits / dismisses.
  static const Curve exit = Curves.easeInCubic;

  /// A symmetric swap (e.g. a crossfade's shared curve where in/out aren't split).
  static const Curve swap = Curves.easeInOut;

  /// A single celebration overshoot (e.g. the moments heart burst). Not for
  /// general enter/settle motion.
  static const Curve overshoot = Curves.easeOutBack;
}
