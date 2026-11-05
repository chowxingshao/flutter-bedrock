import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/app_motion.dart';
import 'package:flutter_bedrock/shared/utils/app_haptics.dart';
import 'package:flutter/material.dart';
import 'package:motor/motor.dart';

/// How hard a press reads. Bigger targets move *less* — the eye reads
/// apparent travel, not absolute distance, so a small icon button needs a
/// bigger fractional scale than a full card to register the same way.
enum AppPressIntensity { subtle, moderate, strong }

// No resource token covers a press-scale factor — named locally. The
// *spring* itself is shared (`AppMotion.press`); only these targets differ.
const double _scaleSubtle = 0.98; // ~350px card    → ~3.5px
const double _scaleModerate = 0.96; // ~160px button  → ~3.2px
const double _scaleStrong = 0.92; // ~40px icon btn  → ~1.6px

double _targetFor(AppPressIntensity intensity) => switch (intensity) {
  AppPressIntensity.subtle => _scaleSubtle,
  AppPressIntensity.moderate => _scaleModerate,
  AppPressIntensity.strong => _scaleStrong,
};

/// Adds a spring press-scale to an already-tappable subtree, driven by the
/// child's own [WidgetState.pressed] — so the scale starts on pointer-**down**
/// with the same timing as the ink beside it, and preserves velocity if
/// re-pressed mid-release (Motor's [SingleMotionBuilder] retargets from the
/// current animated value, not from a fixed start).
///
/// Two ways to use it:
/// - The default constructor hands you a [WidgetStatesController] to wire
///   into a widget you build yourself (a button, a custom tappable) via that
///   widget's own `statesController` parameter.
/// - [AppPressable.ink] builds the [InkWell] for you — the common list-row /
///   grid-cell case — and fires [AppHaptics.longPress] for you when
///   [onLongPress] is set (so callers don't have to remember to).
///
/// **Never wrap the child in a `GestureDetector`** — a second recognizer
/// would lose the gesture arena to whatever `InkWell`/button already owns the
/// tap, so a press shorter than the arena's resolution deadline would animate
/// nothing. Press state comes from the *same* recognizer as the ink, via the
/// shared [WidgetStatesController].
class AppPressable extends StatefulWidget {
  const AppPressable({
    required Widget Function(
      BuildContext context,
      WidgetStatesController controller,
    )
    this.builder,
    this.intensity = AppPressIntensity.moderate,
    this.enabled = true,
    this.alignment = Alignment.center,
    super.key,
  }) : child = null,
       onTap = null,
       onLongPress = null,
       borderRadius = null,
       customBorder = null;

  /// Builds the [InkWell] for you; the common list-row / grid-cell case.
  const AppPressable.ink({
    required Widget this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius,
    this.customBorder,
    this.intensity = AppPressIntensity.subtle,
    this.enabled = true,
    this.alignment = Alignment.center,
    super.key,
  }) : builder = null;

  /// Builds the tappable subtree, given the [WidgetStatesController] to wire
  /// into it. Only set by the default constructor.
  final Widget Function(
    BuildContext context,
    WidgetStatesController controller,
  )?
  builder;

  /// Only set by [AppPressable.ink].
  final Widget? child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius? borderRadius;
  final ShapeBorder? customBorder;

  final AppPressIntensity intensity;
  final bool enabled;

  /// Where the scale grows from/shrinks to. Defaults to the centre; a badge
  /// overhanging one edge may want that edge instead.
  final Alignment alignment;

  @override
  State<AppPressable> createState() => _AppPressableState();
}

class _AppPressableState extends State<AppPressable> {
  final WidgetStatesController _controller = WidgetStatesController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final built = widget.builder != null
        ? widget.builder!(context, _controller)
        : InkWell(
            statesController: _controller,
            onTap: widget.enabled ? widget.onTap : null,
            onLongPress: widget.enabled && widget.onLongPress != null
                ? () {
                    AppHaptics.longPress();
                    widget.onLongPress!();
                  }
                : null,
            borderRadius: widget.borderRadius,
            customBorder: widget.customBorder,
            // This InkWell is owned by the primitive — see AppHaptics' handover
            // convention — and fires its own haptic above, explicitly.
            enableFeedback: false,
            child: widget.child,
          );

    return _PressScale(
      controller: _controller,
      intensity: widget.intensity,
      alignment: widget.alignment,
      child: built,
    );
  }
}

/// Listens to the shared [WidgetStatesController] and renders the press
/// scale — split from [AppPressable] so a press/release only ever rebuilds
/// this small widget, never the (possibly expensive) subtree it wraps: the
/// same `child` instance passes straight through to [SingleMotionBuilder]
/// every time.
class _PressScale extends StatefulWidget {
  const _PressScale({
    required this.controller,
    required this.intensity,
    required this.alignment,
    required this.child,
  });

  final WidgetStatesController controller;
  final AppPressIntensity intensity;
  final Alignment alignment;
  final Widget child;

  @override
  State<_PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<_PressScale> {
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_handleStatesChanged);
  }

  @override
  void didUpdateWidget(_PressScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleStatesChanged);
      widget.controller.addListener(_handleStatesChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_handleStatesChanged);
    super.dispose();
  }

  void _handleStatesChanged() {
    final pressed = widget.controller.value.contains(WidgetState.pressed);
    if (pressed != _pressed) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    // No scale at all under reduced motion — a zero-length scale would still
    // snap-shrink-snap on every press, which is *more* motion than none.
    if (context.reduceMotion) return widget.child;

    return SingleMotionBuilder(
      motion: AppMotion.press,
      value: _pressed ? _targetFor(widget.intensity) : 1.0,
      child: widget.child,
      builder: (_, scale, child) => Transform.scale(
        scale: scale,
        alignment: widget.alignment,
        child: child,
      ),
    );
  }
}
