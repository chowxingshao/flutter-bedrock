import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/app_motion.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';

/// The house dialog entrance/exit timing. Pass `AppDialogMotion.of(context)`
/// as `animationStyle:` to `showDialog` (both [showAppConfirmDialog] and
/// [showAppCustomDialog] do) so every dialog fades in on the same curve.
/// It is resolved per call against reduced motion: under reduced motion both
/// durations are zero and the dialog appears at once (and [AppDialogLayout]
/// drops its scale). [AppDialogLayout] layers its
/// own [ScaleTransition] from the route's animation on top of this; neither
/// Motor nor flutter_animate can drive it — the scale must run on the
/// route's enter *and* reverse-on-dismiss, which only `ModalRoute.animation`
/// provides.
///
/// Flutter's `DialogRoute` doesn't currently wire [AnimationStyle.reverseDuration]
/// into its actual dismiss timing (only `duration` and `reverseCurve` take
/// effect — `reverseTransitionDuration` isn't overridden), so a dismiss still
/// takes [AppDuration.moderate] rather than the faster reverse set here.
/// Harmless to set regardless, and correct if that's ever wired up upstream.
abstract final class AppDialogMotion {
  /// The house dialog timing, or zero durations under reduced motion.
  static AnimationStyle of(BuildContext context) => AnimationStyle(
    duration: AppMotion.duration(context, AppDuration.moderate),
    reverseDuration: AppMotion.duration(context, AppDuration.fast),
    curve: AppCurve.enter,
    reverseCurve: AppCurve.exit,
  );
}
