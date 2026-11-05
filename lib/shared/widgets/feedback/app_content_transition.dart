import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/app_motion.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter/material.dart';

// The incoming child holds fully transparent for this fraction of its own
// duration before it starts fading in, so the (shorter) outgoing child is
// mostly gone before the incoming appears — a true sequential fade-*through*
// instead of a cross-dissolve. AppDuration.fast / AppDuration.moderate.
const double _incomingHold = 0.375;
const Duration _incomingDuration = AppDuration.slow;
const Duration _outgoingDuration = AppDuration.slow;

/// Cross-fades between [child] states as they change — typically a loading
/// **skeleton** easing into the loaded content (and back). A thin wrapper over
/// [AnimatedSwitcher] tuned as a true fade-**through**: the outgoing state
/// fades out first, and the incoming state only starts fading in once the
/// outgoing is mostly gone, rather than the two cross-dissolving.
///
/// The switch triggers whenever the child's runtime type or key changes (e.g.
/// a `_FooSkeleton` → the real `_FooCard`), so it "just works" wrapped around an
/// `AsyncValue.when(...)`. Size differences snap; pair with same-size skeletons
/// (as the dashboard cards do) for a jump-free hand-off.
///
/// This widget only owns the **swap** — the arriving content's own entrance
/// (fade+rise, stagger) is [AppReveal]'s job, not a translate here.
class AppContentTransition extends StatelessWidget {
  const AppContentTransition({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.fade(context, _incomingDuration),
      reverseDuration: AppMotion.fade(context, _outgoingDuration),
      switchInCurve: context.reduceMotion
          ? AppCurve.enter
          : const Interval(_incomingHold, 1, curve: AppCurve.enter),
      switchOutCurve: AppMotion.curve(context, AppCurve.exit),
      layoutBuilder: (currentChild, previousChildren) => Stack(
        alignment: Alignment.topCenter,
        children: [
          ...previousChildren,
          ?currentChild,
        ],
      ),
      child: child,
    );
  }
}
