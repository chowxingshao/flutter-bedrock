import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter/material.dart';

/// The house dialog entrance/exit timing — pass as `animationStyle:` to
/// `showDialog` (both [showAppConfirmDialog] and [showAppCustomDialog] do)
/// so every dialog fades in on the same curve. [AppDialogLayout] layers its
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
  static const AnimationStyle style = AnimationStyle(
    duration: AppDuration.moderate,
    reverseDuration: AppDuration.fast,
    curve: AppCurve.enter,
    reverseCurve: AppCurve.exit,
  );
}
