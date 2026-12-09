import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/app_motion.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_scale.dart';

/// Swaps between children with a scale and fade whenever [value] changes:
/// an outlined heart turning filled, play/pause, a status icon.
///
/// ```dart
/// AppSwap(
///   value: isFavourite,
///   child: AppIcon(isFavourite ? favouriteIcon : favouriteOutlineIcon),
/// )
/// ```
///
/// The child is keyed by [value] for you, so a rebuild with the same value
/// updates in place and a new value swaps. For skeleton → content use
/// `AppContentTransition` instead. Under reduced motion it is a micro
/// cross-fade with no scale.
class AppSwap extends StatelessWidget {
  const AppSwap({required this.value, required this.child, super.key});

  /// Swaps when it changes (`==`).
  final Object? value;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduce = context.reduceMotion;
    final key = ValueKey<Object?>(value);
    return AnimatedSwitcher(
      duration: AppMotion.fade(context, AppDuration.normal),
      switchInCurve: AppCurve.enter,
      switchOutCurve: AppCurve.exit,
      transitionBuilder: (child, animation) {
        final faded = FadeTransition(opacity: animation, child: child);
        if (reduce || child.key != key) return faded;
        return ScaleTransition(
          scale: Tween<double>(
            begin: AppScale.swapIn,
            end: 1,
          ).animate(animation),
          child: faded,
        );
      },
      child: KeyedSubtree(key: key, child: child),
    );
  }
}
