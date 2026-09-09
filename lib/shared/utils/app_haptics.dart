import 'dart:async';

import 'package:flutter/services.dart';

/// Haptic feedback for interactions the platform's own tap/long-press
/// feedback doesn't already cover (see the `enableFeedback: false` handover
/// on `AppButtonStyle` and the shared `InkWell`s this app owns).
///
/// Deliberately **no `tap()`** — a plain tap is exactly what the platform
/// feedback already covers, and giving [AppPressable] a haptic parameter
/// would let every adoption site inherit a buzz it never asked for. Reduce
/// Motion does **not** suppress these: it's a *motion* setting, not a haptics
/// one, and for a user who wanted less on-screen movement, a haptic is often
/// the only confirmation left that an action landed.
///
/// Every method is fire-and-forget — call sites don't `await` these.
abstract final class AppHaptics {
  /// A value changed among discrete options: a segment switched, a filter
  /// chip toggled, a switch/checkbox flipped, a bottom-nav destination
  /// changed, a theme/accent/language picked.
  static void selection() => unawaited(HapticFeedback.selectionClick());

  /// A long-press we own (one not already routed through the platform's own
  /// `InkWell`/button feedback), and double-tap-to-like.
  static void longPress() => unawaited(HapticFeedback.mediumImpact());

  /// A destructive action was armed (e.g. a confirm dialog's destructive
  /// button became enabled), not yet committed.
  static void warning() => unawaited(HapticFeedback.warningNotification());

  /// An action completed successfully. iOS-first — silent on Android below
  /// API 30 — so always pair with a visible `context.showSuccessSnackBar`,
  /// never rely on this alone.
  static void success() => unawaited(HapticFeedback.successNotification());

  /// An action failed. Same platform caveat as [success] — pair with
  /// `context.showErrorSnackBar`.
  static void error() => unawaited(HapticFeedback.errorNotification());
}
