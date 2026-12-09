import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:motor/motor.dart';

/// The single motion vocabulary, spanning both motion engines plus the
/// native-transition surfaces neither owns.
///
/// * **Motor** (`press`/`count` + [resolve]) drives *response* motion — press
///   feedback, animated counters/bars — anything that must retarget mid-flight
///   with velocity preserved when its target changes.
/// * **flutter_animate** globals (set once at startup, see `bootstrap.dart`)
///   drive *reveal* motion — entrance/stagger effects played once on mount.
///   The convention for consuming them is `AppReveal`, never an ad-hoc
///   `.animate()` call, since flutter_animate has no OS reduced-motion
///   awareness — see [AppReveal]'s own short-circuit.
/// * **Native controllers** drive *on-demand timed effects* fired after
///   mount (`AppShake`, `AppPop`, `AppPulse`, `AppExpand`), and
///   `AnimatedSwitcher` drives `AppSwap`. Count-up (`AppCountUp`) is Motor.
/// * The `duration`/`fade`/`offset`/`curve` resolvers back the
///   route/backdrop/intrinsic-measure transitions neither package can reach
///   (e.g. [AppContentTransition], the shell tab fade-through).
abstract final class AppMotion {
  // ── Motor presets ──
  //
  // `static final`, not `static const`: a `Motion` is resolved fresh through
  // [resolve] per build (never shared as a canonicalized const instance) so
  // a hot-reloaded tuning change is picked up without a full restart.

  /// Press feedback: a snappy, low-bounce, velocity-preserving spring.
  //
  // Must stay `final`, not `const` (see class doc) — ignore is deliberate.
  // ignore: prefer_const_constructors
  static final Motion press = CupertinoMotion.snappy();

  /// Odometer-style counting: fixed timeline, no bounce (a bouncy count reads
  /// 13→13.4→13, which looks like a glitch, not a count).
  // ignore: prefer_const_constructors
  static final Motion count = CurvedMotion(
    AppDuration.moderate,
    AppCurve.enter,
  );

  /// Resolves [m] against the OS reduced-motion setting: a real motion, or a
  /// motion that holds at its current value and jumps straight to target.
  ///
  /// With `from:` on mount, `NoMotion` holds the start value, so a widget that
  /// must show the target under reduced motion renders it directly instead
  /// (see `AppCountUp`).
  static Motion resolve(BuildContext c, Motion m) =>
      c.reduceMotion ? const NoMotion() : m;

  // ── flutter_animate reveal presets ──
  //
  // Durations/curves only — the effect chain itself lives in `AppReveal`, not
  // here, so there is exactly one place that composes `.fadeIn().slideY()`.

  /// Fade+rise duration for a single [AppReveal].
  static const Duration revealIn = AppDuration.moderate;

  /// Per-item interval for a staggered [AppReveal.list].
  static const Duration stagger = AppDuration.stagger;

  // ── on-demand effects ──

  /// How far `AppShake` travels each side of rest, in logical pixels.
  static const double shakeDistance = 8;

  // ── native-transition resolvers ──
  //
  // Reduced motion means "skip the animation", not "animate at zero opacity"
  // — `fade` floors at `AppDuration.micro` rather than `Duration.zero` so a
  // switcher's outgoing child doesn't invisibly linger a frame.

  /// A native transition's duration, or [Duration.zero] under reduced motion.
  static Duration duration(BuildContext c, Duration v) =>
      c.reduceMotion ? Duration.zero : v;

  /// A crossfade's duration, or [AppDuration.micro] under reduced motion —
  /// never zeroed, so the two children still swap instead of double-painting.
  static Duration fade(BuildContext c, Duration v) =>
      c.reduceMotion ? AppDuration.micro : v;

  /// A slide/translate offset, or [Offset.zero] under reduced motion.
  static Offset offset(BuildContext c, Offset v) =>
      c.reduceMotion ? Offset.zero : v;

  /// A native transition's curve, or [AppCurve.enter] under reduced motion
  /// (irrelevant once duration is zeroed, but keeps call sites uniform).
  static Curve curve(BuildContext c, Curve v) =>
      c.reduceMotion ? AppCurve.enter : v;
}
