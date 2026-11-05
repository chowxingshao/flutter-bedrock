import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_radius.dart';
import 'package:flutter_bedrock/shared/widgets/app_card_tile/app_card_tile.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// The loading placeholder for [AppCardTile] — renders a real tile with
/// sample text under a [Skeletonizer], so its bones can never drift from the
/// tile's actual geometry. Toggle the same regions the real tile shows
/// ([hasLeading] at [leadingSize], [hasSubtitle], [hasDetail], [hasTrailing])
/// and the shimmer reads identically.
///
/// ```dart
/// // Placeholder for a DepartmentCard (icon · name):
/// AppCardTileSkeleton(hasLeading: true)
/// ```
class AppCardTileSkeleton extends StatelessWidget {
  const AppCardTileSkeleton({
    this.hasLeading = false,
    this.leadingSize = 40,
    this.hasSubtitle = false,
    this.hasDetail = false,
    this.hasTrailing = false,
    this.variant = AppCardVariant.outlined,
    this.backgroundColor,
    super.key,
  });

  /// Show a circular leading-icon/avatar placeholder.
  final bool hasLeading;

  /// Diameter of the [hasLeading] placeholder. Defaults to `40`; pass `24` to
  /// match an avatar-leading tile ([AppSize.small]).
  final double leadingSize;

  /// Show the secondary (subtitle) bar under the title.
  final bool hasSubtitle;

  /// Show a third, tertiary line under the subtitle — only meaningful when
  /// [hasSubtitle] is also true.
  final bool hasDetail;

  /// Show a short trailing placeholder at the row's end.
  final bool hasTrailing;

  /// The real tile's surface treatment. Defaults to [AppCardVariant.outlined]
  /// — [AppCardTile]'s own default.
  final AppCardVariant variant;

  /// The real tile's per-instance fill override, when it has one.
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(
      child: AppCardTile(
        variant: variant,
        backgroundColor: backgroundColor,
        leading: hasLeading ? Bone.circle(size: leadingSize) : null,
        title: 'Sample title text',
        subtitle: hasSubtitle ? 'Sample subtitle' : null,
        detail: hasDetail ? 'Sample detail line' : null,
        trailing: hasTrailing
            ? const Bone(
                width: 44,
                height: 12,
                borderRadius: BorderRadius.all(Radius.circular(AppRadius.sm)),
              )
            : null,
      ),
    );
  }
}
