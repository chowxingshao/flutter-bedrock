import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_scale.dart';
import 'package:flutter_bedrock/shared/widgets/motion/triggered_motion.dart';

/// Pops [child] (a quick grow with an overshooting settle) each time
/// [trigger] changes: a favourite, a like, an add to cart.
///
/// ```dart
/// AppPop(
///   trigger: favouritesAdded, // only changes when one is added
///   child: AppSwap(value: isFavourite, child: AppIcon(icon)),
/// )
/// ```
///
/// Pass a value that changes only when the pop should play (a counter of
/// additions, not the toggled bool, if un-favouriting should not pop). Under
/// reduced motion the child stays at rest. Paint-time scale only.
class AppPop extends StatefulWidget {
  const AppPop({required this.trigger, required this.child, super.key});

  /// Replays the pop whenever it changes (`!=`). The first value never plays.
  final Object? trigger;
  final Widget child;

  @override
  State<AppPop> createState() => _AppPopState();
}

class _AppPopState extends State<AppPop>
    with SingleTickerProviderStateMixin, TriggeredMotion<AppPop> {
  static final Animatable<double> _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween<double>(
        begin: 1,
        end: AppScale.pop,
      ).chain(CurveTween(curve: AppCurve.enter)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween<double>(
        begin: AppScale.pop,
        end: 1,
      ).chain(CurveTween(curve: AppCurve.overshoot)),
      weight: 60,
    ),
  ]);

  @override
  Object? get trigger => widget.trigger;

  @override
  Duration get motionDuration => AppDuration.moderate;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    child: widget.child,
    builder: (context, child) =>
        Transform.scale(scale: _scale.evaluate(controller), child: child),
  );
}
