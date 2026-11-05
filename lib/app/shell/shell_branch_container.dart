import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/utils/app_haptics.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// The container for [MainShell]'s branch [Navigator]s — plugged into
/// [StatefulShellRoute] as its `navigatorContainerBuilder`, replacing the
/// `.indexedStack` convenience constructor's default.
///
/// Reproduces that default exactly (an [IndexedStack] with each non-active
/// branch [Offstage] and ticker-paused) so branch state, scroll position, and
/// pushed-route stacks all survive a tab switch unchanged — **except** the
/// branch driving [IndexedStack.index]/[Offstage]/[TickerMode] is [_painted],
/// not [currentIndex] directly. [_painted] trails [currentIndex] by one fade
/// cycle: the outgoing branch fades out (still painted, still ticking) before
/// [_painted] jumps to the new index, which then fades in — an out-then-in
/// fade, never a cross-fade of two simultaneously-ticking branches.
///
/// Plain [AnimationController] + [FadeTransition] — not Motor, not
/// flutter_animate. There's nothing to spring (no interruptible drag) or
/// reveal (this isn't a one-shot mount); it's a two-phase native fade
/// coupled directly to [IndexedStack]'s own active index, which neither
/// package has a hook into.
Widget shellBranchContainer(
  BuildContext context,
  StatefulNavigationShell navigationShell,
  List<Widget> children,
) {
  return ShellBranchContainer(
    currentIndex: navigationShell.currentIndex,
    children: children,
  );
}

class ShellBranchContainer extends StatefulWidget {
  const ShellBranchContainer({
    required this.currentIndex,
    required this.children,
    super.key,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<ShellBranchContainer> createState() => _ShellBranchContainerState();
}

class _ShellBranchContainerState extends State<ShellBranchContainer>
    with SingleTickerProviderStateMixin {
  /// The branch actually painted (onstage + ticking) right now — trails
  /// [ShellBranchContainer.currentIndex] during a transition; see class doc.
  late int _painted = widget.currentIndex;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppDuration.moderate, // fade IN (forward)
    reverseDuration: AppDuration.fast, // fade OUT (reverse)
    value: 1,
  );

  late final Animation<double> _opacity = CurvedAnimation(
    parent: _controller,
    curve: AppCurve.enter,
    reverseCurve: AppCurve.exit,
  );

  @override
  void initState() {
    super.initState();
    _controller.addStatusListener(_handleStatusChanged);
  }

  @override
  void didUpdateWidget(ShellBranchContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentIndex != oldWidget.currentIndex) {
      // Fires for *every* way a branch can change (bottom-nav tap, the
      // drawer's Moments entry, a deep link) — this container is the single
      // place that actually knows the active branch changed, so it's the
      // one place that should say so, not each navigation call site.
      AppHaptics.selection();
    }
    _sync();
  }

  /// Starts (or redirects) the fade toward [ShellBranchContainer.currentIndex]
  /// whenever it no longer matches [_painted]. Always reads the *current*
  /// [widget.currentIndex] rather than a captured target, so rapid switching
  /// (tap A, then B, then C before A's fade even finishes) settles on
  /// whichever branch is current when the fade-out completes, instead of
  /// visiting every intermediate tab.
  void _sync() {
    if (widget.currentIndex == _painted) return;
    if (context.reduceMotion) {
      setState(() => _painted = widget.currentIndex);
      _controller.value = 1;
      return;
    }
    if (_controller.status != AnimationStatus.reverse) {
      _controller.reverse();
    }
  }

  void _handleStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.dismissed) return;
    // Fully faded out — swap to whichever branch is current *now* and fade
    // it in. A no-op (fresh forward from 1) if nothing changed while
    // reversing.
    setState(() => _painted = widget.currentIndex);
    _controller.forward();
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_handleStatusChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stackItems = [
      for (var i = 0; i < widget.children.length; i++)
        Offstage(
          offstage: i != _painted,
          // Mandatory, not cosmetic: a paused TickerMode on every branch but
          // the painted one is what makes a repeating animation elsewhere in
          // the app (e.g. a shimmer) stop ticking off-screen — without it,
          // `pumpAndSettle` in a shell test would hang forever.
          child: TickerMode(enabled: i == _painted, child: widget.children[i]),
        ),
    ];

    return FadeTransition(
      opacity: _opacity,
      // Without this, the outgoing branch's semantics node can be pruned
      // mid-fade while its frame is still (partially) opaque on screen,
      // tripping `!semantics.parentDataDirty` during the transition.
      alwaysIncludeSemantics: true,
      child: IndexedStack(index: _painted, children: stackItems),
    );
  }
}
