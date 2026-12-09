import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/theme/app_motion.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/widgets/motion/triggered_motion.dart';

/// Shakes [child] side to side and settles it back, each time [trigger]
/// changes: a failed sign-in, a wrong PIN, a rejected action.
///
/// ```dart
/// AppShake(trigger: state.failedAttempts, child: form)
/// ```
///
/// * Pass a value that changes once per event. When the same event can repeat
///   (two failed sign-ins in a row), use a counter, not a bool.
/// * Never carry meaning by motion alone: always show the error text too.
///   Under reduced motion the shake does nothing.
/// * A paint-time translate: layout, hit-testing and the child's state are
///   unaffected.
class AppShake extends StatefulWidget {
  const AppShake({required this.trigger, required this.child, super.key});

  /// Replays the shake whenever it changes (`!=`). The first value never plays.
  final Object? trigger;
  final Widget child;

  @override
  State<AppShake> createState() => _AppShakeState();
}

class _AppShakeState extends State<AppShake>
    with SingleTickerProviderStateMixin, TriggeredMotion<AppShake> {
  /// +d, -d, +d/2, -d/2, rest, as fractions of the distance.
  static final Animatable<double> _offset = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 0, end: 1), weight: 1),
    TweenSequenceItem(tween: Tween(begin: 1, end: -1), weight: 2),
    TweenSequenceItem(tween: Tween(begin: -1, end: 0.5), weight: 2),
    TweenSequenceItem(tween: Tween(begin: 0.5, end: -0.5), weight: 2),
    TweenSequenceItem(tween: Tween(begin: -0.5, end: 0), weight: 1),
  ]);

  @override
  Object? get trigger => widget.trigger;

  @override
  Duration get motionDuration => AppDuration.moderate;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    child: widget.child,
    builder: (context, child) => Transform.translate(
      offset: Offset(_offset.evaluate(controller) * AppMotion.shakeDistance, 0),
      child: child,
    ),
  );
}
