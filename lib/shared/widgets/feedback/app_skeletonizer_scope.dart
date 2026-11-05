import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Scopes every `Skeletonizer` under [child] to one shared look: a shimmer
/// sweep in the theme's `shimmer`/`surface` tokens (reproducing the retired
/// `AppShimmer`), swapped to a static fill when the OS "reduce motion"
/// setting is on. Leaves `ignoreContainers` at its package default (`false`)
/// — `AppCard`/`Container` fills get boned too, alongside their text/icon/box
/// contents, for one uniform shimmering shape rather than a static card
/// frame around moving content.
///
/// Wired once, app-wide, in `app.dart`'s `MaterialApp.router` `builder:`.
class AppSkeletonizerScope extends StatelessWidget {
  const AppSkeletonizerScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final effect = context.reduceMotion
        ? SolidColorEffect(color: colors.shimmer)
        : ShimmerEffect(
            baseColor: colors.shimmer,
            highlightColor: colors.surface.withValues(alpha: 0.55),
            duration: AppDuration.slow,
          );
    return SkeletonizerConfig(
      data: SkeletonizerConfigData(
        effect: effect,
        textBorderRadius: const TextBoneBorderRadius(
          BorderRadius.all(Radius.circular(AppRadius.sm)),
        ),
      ),
      child: child,
    );
  }
}
