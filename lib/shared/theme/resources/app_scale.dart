/// Scale factors for transform-driven motion (never a bare literal at the
/// call site).
abstract final class AppScale {
  /// How far an `AppScaffold` shrinks when the content behind an overlay
  /// (sheet/dialog/drawer) recedes. Mirrors the loading overlay's own
  /// press-in scale.
  static const double pushedBack = 0.94;

  /// `AppPressable` press targets. Bigger targets move *less*: the eye reads
  /// apparent travel, not absolute distance.
  static const double pressSubtle = 0.98; // ~350px card    → ~3.5px
  static const double press = 0.96; // ~160px button  → ~3.2px
  static const double pressStrong = 0.92; // ~40px icon btn  → ~1.6px

  /// `AppPop`'s peak before it settles back to 1.
  static const double pop = 1.2;

  /// `AppPulse`'s peak on each beat.
  static const double pulse = 1.12;

  /// Where `AppSwap`'s incoming child starts growing from.
  static const double swapIn = 0.8;

  /// Where a dialog card starts as it enters (`AppDialogLayout`). Its own
  /// name, not [pushedBack]: the two mean different things.
  static const double dialogIn = 0.94;
}
