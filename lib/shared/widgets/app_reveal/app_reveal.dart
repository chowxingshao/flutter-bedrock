import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/app_motion.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// Reveals a subtree on mount: a fade + a small rise, house-timed. Fire and
/// forget — plays once to completion and stays put across rebuilds. For
/// *response* motion (press, counters) that must retarget mid-flight, use
/// Motor (`AppPressable`, `AppAnimatedNumber`) instead — this is `flutter_animate`'s
/// home, for a fixed timeline played once on a trigger.
///
/// ```dart
/// // A hero section fading and rising into place.
/// AppReveal(child: DashboardHeader())
///
/// // A finite stack of sections/rows cascading in one after another.
/// AppReveal.list(children: [statsRow, requestsCard, historyCard])
/// ```
///
/// **Not inside a `ListView.builder` row** — a recycled element re-reveals on
/// scroll-in (the same recycling hazard as `AppAnimatedNumber`). Use it on
/// finite/above-the-fold content, or on the children of a bounded
/// `Column`/`Wrap`.
class AppReveal extends StatelessWidget {
  /// Reveals a single [child].
  const AppReveal({
    required Widget this.child,
    this.delay = Duration.zero,
    super.key,
  }) : children = null,
       interval = AppMotion.stagger,
       crossAxisAlignment = CrossAxisAlignment.stretch,
       mainAxisSize = MainAxisSize.min;

  /// Reveals a finite list of [children] in a [Column], each lagging the
  /// previous by [interval] — a staggered cascade.
  const AppReveal.list({
    required List<Widget> this.children,
    this.interval = AppMotion.stagger,
    this.delay = Duration.zero,
    this.crossAxisAlignment = CrossAxisAlignment.stretch,
    this.mainAxisSize = MainAxisSize.min,
    super.key,
  }) : child = null;

  final Widget? child;
  final List<Widget>? children;

  /// How long to wait after mount before playing.
  final Duration delay;

  /// Per-item lag, [AppReveal.list] only.
  final Duration interval;

  /// Passed through to the [Column] built by [AppReveal.list].
  final CrossAxisAlignment crossAxisAlignment;
  final MainAxisSize mainAxisSize;

  @override
  Widget build(BuildContext context) {
    // flutter_animate has no OS reduced-motion awareness (it plays under
    // Reduce Motion unless something short-circuits it) — this is that
    // short-circuit. Same layout shape (a plain Column for `.list`) as the
    // animated path, so reduced motion never changes what's on screen, only
    // whether it moves.
    if (context.reduceMotion) {
      return child ??
          Column(
            crossAxisAlignment: crossAxisAlignment,
            mainAxisSize: mainAxisSize,
            children: children!,
          );
    }

    if (child != null) {
      // slideY inherits fadeIn's duration/curve when left unspecified.
      return child!
          .animate(delay: delay)
          .fadeIn(duration: AppMotion.revealIn, curve: AppCurve.enter)
          .slideY(begin: 0.06, end: 0);
    }

    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: mainAxisSize,
      children: children!
          .animate(delay: delay, interval: interval)
          .fadeIn(duration: AppMotion.revealIn, curve: AppCurve.enter)
          .slideY(begin: 0.06, end: 0),
    );
  }
}
