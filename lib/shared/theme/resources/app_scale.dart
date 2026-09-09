/// Scale factors for transform-driven motion (never a bare literal at the
/// call site).
abstract final class AppScale {
  /// How far an `AppScaffold` shrinks when the content behind an overlay
  /// (sheet/dialog/drawer) recedes. Mirrors the loading overlay's own
  /// press-in scale.
  static const double pushedBack = 0.94;
}
