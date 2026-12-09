import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';

/// Expands and collapses [child] vertically: show more, inline detail,
/// an optional section. For a list tile that expands, use `AppExpansionTile`.
///
/// ```dart
/// AppExpand(expanded: showDetails, child: details)
/// ```
///
/// * Starts in its [expanded] state without animating.
/// * The child's state is kept while collapsed. Once fully collapsed it is
///   offstage, its tickers are off, and it is out of focus traversal and
///   semantics, as `ExpansionTile` handles a closed tile.
/// * Under reduced motion it snaps, and a running animation jumps to its end
///   when reduced motion turns on.
class AppExpand extends StatefulWidget {
  const AppExpand({
    required this.expanded,
    required this.child,
    this.alignment = AlignmentDirectional.topStart,
    super.key,
  });

  final bool expanded;
  final Widget child;

  /// Where the child sits while the height is clipped.
  final AlignmentGeometry alignment;

  @override
  State<AppExpand> createState() => _AppExpandState();
}

class _AppExpandState extends State<AppExpand>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _height;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppDuration.normal,
      value: widget.expanded ? 1 : 0,
    );
    _height = CurvedAnimation(parent: _controller, curve: AppCurve.swap);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reduced motion turned on mid-animation: show the end state at once.
    if (context.reduceMotion && _controller.isAnimating) {
      _controller.value = widget.expanded ? 1 : 0;
    }
  }

  @override
  void didUpdateWidget(AppExpand oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded == oldWidget.expanded) return;
    if (context.reduceMotion) {
      _controller.value = widget.expanded ? 1 : 0;
    } else if (widget.expanded) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _height.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _height,
    child: widget.child,
    builder: (context, child) {
      final closed = _controller.isDismissed;
      return ClipRect(
        child: Align(
          alignment: widget.alignment,
          heightFactor: _height.value,
          child: Offstage(
            offstage: closed,
            child: TickerMode(
              enabled: !closed,
              child: ExcludeFocus(
                excluding: closed,
                child: ExcludeSemantics(excluding: closed, child: child),
              ),
            ),
          ),
        ),
      );
    },
  );
}
