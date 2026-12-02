import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/online_status_scope.dart';

/// A slim warning strip shown while [OnlineStatusScope] reports offline.
///
/// `AppScaffold` places it under the app bar; screens opt out with
/// `showOfflineBanner: false`. The [Semantics] live region is always in the
/// tree (empty while online) so screen readers announce the message when it
/// appears. Growth is animated with the house motion tokens and is instant
/// under reduced motion.
class AppOfflineBanner extends StatelessWidget {
  const AppOfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final online = OnlineStatusScope.isOnlineOf(context);
    final tone = AppTone.warning.resolve(context.appColors);

    final strip = online
        ? const SizedBox(width: double.infinity)
        : SafeArea(
            bottom: false,
            child: ColoredBox(
              color: tone.container,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    AppIcon(AppIcons.offline, color: tone.onContainer),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        context.l10n.offlineBannerMessage,
                        style: context.appText.bodyMedium.copyWith(
                          color: tone.onContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );

    return Semantics(
      container: true,
      liveRegion: true,
      // Reduced motion: no AnimatedSize at all, so the strip appears in the
      // very first frame.
      child: context.reduceMotion
          ? strip
          : AnimatedSize(
              duration: AppDuration.normal,
              curve: AppCurve.enter,
              alignment: Alignment.topCenter,
              child: strip,
            ),
    );
  }
}
