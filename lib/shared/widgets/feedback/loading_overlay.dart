import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/app_motion.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_loading_indicator.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_modal_blur.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:motor/motor.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'loading_overlay.g.dart';

/// App-wide loading state, exposed as a simple `bool` (is anything loading?).
///
/// Uses a reference count so overlapping async operations behave correctly:
/// each `show()` must be paired with a `hide()`, and the overlay only
/// disappears once the last one completes. Call from controllers:
///
/// ```dart
/// ref.read(loadingControllerProvider.notifier).show();
/// try { await work(); } finally {
///   ref.read(loadingControllerProvider.notifier).hide();
/// }
/// ```
@Riverpod(keepAlive: true)
class LoadingController extends _$LoadingController {
  int _count = 0;

  @override
  bool build() => false;

  void show() {
    _count++;
    state = _count > 0;
  }

  void hide() {
    if (_count > 0) _count--;
    state = _count > 0;
  }
}

/// Wraps [child] and renders a modal, blocking progress indicator on top
/// whenever [LoadingController] reports activity. Mounted once at the app root.
class LoadingOverlay extends ConsumerWidget {
  const LoadingOverlay({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoading = ref.watch(loadingControllerProvider);

    return Stack(
      children: [
        child,
        _LoadingOverlayRamp(active: isLoading),
      ],
    );
  }
}

/// Ramps the overlay in/out (backdrop sigma + indicator scale + barrier tint)
/// instead of hard-cutting, staying mounted through the exit ramp so it can
/// animate out before leaving the tree.
///
/// [flutter_animate]'s `BlurEffect` blurs its *child*, not the backdrop behind
/// it (it's `ImageFiltered`, not `BackdropFilter`), so it can't drive this —
/// this stays on Motor. The mount/unmount lifecycle is hand-written rather
/// than an always-mounted animated blur: a permanently-mounted full-bleed
/// `BackdropFilter` costs a save-layer every frame, even while idle.
class _LoadingOverlayRamp extends StatefulWidget {
  const _LoadingOverlayRamp({required this.active});

  final bool active;

  @override
  State<_LoadingOverlayRamp> createState() => _LoadingOverlayRampState();
}

class _LoadingOverlayRampState extends State<_LoadingOverlayRamp> {
  late bool _visible = widget.active;

  @override
  void didUpdateWidget(_LoadingOverlayRamp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !_visible) setState(() => _visible = true);
  }

  /// Unmounts once the exit ramp settles at 0 — not on [didUpdateWidget],
  /// so the overlay stays on screen for the ramp instead of vanishing the
  /// instant [LoadingController] reports idle. Motor's [MotionController]
  /// reports [AnimationStatus.dismissed] (not `completed`) when animating
  /// back to its very first initial value — which 0 is here, since the
  /// entrance ramp starts from 0 (`from: 0` below) — so both terminal
  /// statuses count as "settled".
  void _handleStatusChanged(AnimationStatus status) {
    final settled =
        status == AnimationStatus.completed ||
        status == AnimationStatus.dismissed;
    if (settled && !widget.active && _visible) {
      setState(() => _visible = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();

    final colors = context.appColors;

    return SingleMotionBuilder(
      motion: AppMotion.resolve(context, AppMotion.count),
      value: widget.active ? 1.0 : 0.0,
      from: 0,
      onAnimationStatusChanged: _handleStatusChanged,
      builder: (context, t, _) => Stack(
        children: [
          AppModalBlur(
            sigma: t * AppBlur.modal,
            child: ModalBarrier(
              dismissible: false,
              color: colors.barrier.withValues(alpha: colors.barrier.a * t),
            ),
          ),
          Transform.scale(
            scale: 0.92 + (0.08 * t),
            child: const AppLoadingIndicator(),
          ),
        ],
      ),
    );
  }
}
