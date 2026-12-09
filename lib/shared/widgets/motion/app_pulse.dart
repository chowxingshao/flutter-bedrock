import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_scale.dart';

/// Gently pulses [child] (scale breathing) while [active], to draw the eye
/// to a badge, an unread dot or a "new" marker.
///
/// ```dart
/// AppPulse(active: hasUnread, child: AppBadge(...))
/// ```
///
/// * At most [repeats] beats (default 3), then it rests; `null` pulses until
///   [active] turns false. Turning [active] off mid-beat eases back to rest;
///   turning it on again restarts the count.
/// * Scale only, no opacity: one beat takes 1.2 s, far under the
///   three-flashes-a-second limit.
/// * Never carry meaning by motion alone: the child needs its own semantics
///   label. Under reduced motion it stays still.
/// * Tests: an endless pulse never settles, so pump a duration rather than
///   `pumpAndSettle`; a finite one settles.
class AppPulse extends StatefulWidget {
  const AppPulse({
    required this.active,
    required this.child,
    this.repeats = 3,
    super.key,
  }) : assert(repeats == null || repeats > 0, 'repeats must be positive');

  final bool active;
  final Widget child;

  /// How many beats to play each time [active] turns on; `null` = no limit.
  final int? repeats;

  @override
  State<AppPulse> createState() => _AppPulseState();
}

class _AppPulseState extends State<AppPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curve;
  late final Animation<double> _scale;
  int _beats = 0;
  bool _reduce = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: AppDuration.slow)
      ..addStatusListener(_onStatus);
    _curve = CurvedAnimation(parent: _controller, curve: AppCurve.swap);
    _scale = Tween<double>(begin: 1, end: AppScale.pulse).animate(_curve);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = context.reduceMotion;
    if (_reduce) {
      _controller
        ..stop()
        ..value = 0;
    } else if (!_started && widget.active) {
      _start();
    }
    _started = true;
  }

  @override
  void didUpdateWidget(AppPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _start();
    } else if (!widget.active && oldWidget.active && _controller.value > 0) {
      _controller.reverse();
    }
  }

  void _start() {
    _beats = 0;
    if (_reduce) return;
    _controller.forward();
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _controller.reverse();
    } else if (status == AnimationStatus.dismissed) {
      if (!widget.active || _reduce) return;
      _beats++;
      final repeats = widget.repeats;
      if (repeats == null || _beats < repeats) _controller.forward();
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _scale,
    child: widget.child,
    builder: (context, child) =>
        Transform.scale(scale: _scale.value, child: child),
  );
}
