/// Animation durations for theme transitions and micro-interactions.
abstract final class AppDuration {
  static const Duration micro = Duration(milliseconds: 100);
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 250);
  static const Duration moderate = Duration(milliseconds: 400);
  static const Duration slow = Duration(milliseconds: 600);

  /// The lag between items of a staggered entrance (`AppReveal.list`). An
  /// interval, not a whole animation; shorter than [micro] on purpose.
  static const Duration stagger = Duration(milliseconds: 60);
}
