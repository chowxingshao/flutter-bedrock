import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';

/// The shared state of a one-shot motion that replays whenever its widget's
/// [trigger] changes (`AppShake`, `AppPop`).
///
/// * Never plays on the first build: the first trigger is the baseline.
/// * A change (`!=`) plays from the start, restarting a play in progress.
/// * Under reduced motion it never plays, and a play in progress stops at
///   rest (controller value 0) as soon as reduced motion turns on.
///
/// Mix in after [SingleTickerProviderStateMixin]. The controller runs 0 → 1;
/// the widget maps that progress so both 0 and 1 are the rest state.
mixin TriggeredMotion<T extends StatefulWidget> on State<T>, TickerProvider {
  /// The value whose change replays the motion (read from the widget).
  Object? get trigger;

  /// How long one play takes.
  Duration get motionDuration;

  late final AnimationController controller;
  Object? _lastTrigger;

  @override
  void initState() {
    super.initState();
    controller = AnimationController(vsync: this, duration: motionDuration);
    _lastTrigger = trigger;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion && controller.isAnimating) controller.reset();
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = trigger;
    if (next == _lastTrigger) return;
    _lastTrigger = next;
    if (context.reduceMotion) {
      controller.reset();
    } else {
      controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}
