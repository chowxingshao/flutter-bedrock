import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How "pushed back" the content behind an overlay (sheet/dialog/drawer)
/// should render — 0 (flat) to 1 (fully receded). Two independent inputs feed
/// it, combined via `max` at the consumer ([AppScaffold]):
///
/// * [depthTarget] — a discrete open/close signal from modal routes (via
///   [PushBackRouteObserver]) and the drawer (via [setDrawerOpen]). Meant to
///   be *animated* by the listener (Motor), so it settles rather than snaps.
/// * [dragExtent] — a continuous 0..1 signal fed live by an expandable bottom
///   sheet's [DraggableScrollableSheet] extent (via [updateDragExtent]).
///   Meant to be applied immediately, with no easing, so the background
///   tracks the finger 1:1 while dragging.
///
/// [alignment] carries a **direction** alongside that depth: which
/// `Transform.scale` anchor the content should recede toward, set by
/// whichever trigger pushed — a bottom sheet recedes upward (`topCenter`, the
/// sheet rises from the bottom), a dialog recedes symmetrically (`center`,
/// it has no edge to recede from), a drawer recedes toward the side it didn't
/// slide in from (`centerRight`, since the drawer opens from the left).
class PushBackController extends ChangeNotifier {
  int _depth = 0;
  double _dragExtent = 0;
  Alignment _alignment = Alignment.topCenter;

  /// 1 once any modal/drawer is open, 0 once all of them have closed.
  double get depthTarget => _depth > 0 ? 1 : 0;

  /// Live drag extent from an expandable bottom sheet, already normalized
  /// 0 (dismissed) to 1 (fully open).
  double get dragExtent => _dragExtent;

  /// The `Transform.scale` anchor the receding content should use — set by
  /// whichever trigger most recently pushed. Meaningless while
  /// [depthTarget]/[dragExtent] are both 0 (nothing is receding).
  Alignment get alignment => _alignment;

  void _pushModal(Alignment alignment) {
    _depth++;
    // Always notify (not just on the flat→pushed edge): a second modal
    // pushed on top of an already-open one can still change the intended
    // recede direction, even though depthTarget itself stays at 1.
    _alignment = alignment;
    notifyListeners();
  }

  void _popModal() {
    if (_depth == 0) return;
    _depth--;
    if (_depth == 0) notifyListeners();
  }

  /// Feeds `Scaffold.onDrawerChanged`. The drawer always recedes the content
  /// toward the right (it opens from the left).
  void setDrawerOpen({required bool isOpen}) =>
      isOpen ? _pushModal(Alignment.centerRight) : _popModal();

  /// Feeds a live [DraggableScrollableSheet] extent, normalizing [raw]
  /// between [minExtent] and [maxExtent] into 0..1.
  void updateDragExtent(
    double raw, {
    required double minExtent,
    required double maxExtent,
  }) {
    final t = maxExtent > minExtent
        ? ((raw - minExtent) / (maxExtent - minExtent)).clamp(0.0, 1.0)
        : 0.0;
    if (t == _dragExtent) return;
    _dragExtent = t;
    notifyListeners();
  }

  /// Zeroes the drag signal once a sheet closes, so a stale extent can't
  /// keep the background pushed back after the sheet is gone.
  void resetDrag() {
    if (_dragExtent == 0) return;
    _dragExtent = 0;
    notifyListeners();
  }
}

/// App-lifetime [PushBackController].
final pushBackControllerProvider = Provider<PushBackController>((ref) {
  final controller = PushBackController();
  ref.onDispose(controller.dispose);
  return controller;
});

/// Feeds [PushBackController] from root-navigator modal routes (bottom
/// sheets and dialogs) so any sheet/dialog — not just [showAppBottomSheet]'s
/// drag gesture — recedes the content behind it.
class PushBackRouteObserver extends NavigatorObserver {
  PushBackRouteObserver(this._controller);

  final PushBackController _controller;

  bool _isModal(Route<dynamic> route) =>
      route is ModalBottomSheetRoute ||
      route is DialogRoute ||
      route is RawDialogRoute;

  /// A bottom sheet rises from the bottom, so the content behind it recedes
  /// upward; a dialog has no edge to recede from, so it recedes symmetrically.
  Alignment _alignmentFor(Route<dynamic> route) =>
      route is ModalBottomSheetRoute ? Alignment.topCenter : Alignment.center;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isModal(route)) _controller._pushModal(_alignmentFor(route));
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isModal(route)) _controller._popModal();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_isModal(route)) _controller._popModal();
  }
}
