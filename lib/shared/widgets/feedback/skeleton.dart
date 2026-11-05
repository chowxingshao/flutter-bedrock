import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_list_view.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// The default first-load placeholder: a shimmering column of card-shaped
/// blocks. Wired into [AppAsyncView]'s loading state, so any list screen
/// skeleton-loads for free. Screens wanting a bespoke skeleton can pass
/// `AppAsyncView.loadingBuilder` — usually
/// the real card rendered with sample data under a `Skeletonizer`, so it can't
/// drift from the card it stands for; this generic fallback has no real card
/// to render, so it bones plain [Bone] blocks instead under
/// [Skeletonizer.zone] (inherits the app-wide shimmer config from
/// `_Skeletonized` in `app.dart`).
class AppListSkeleton extends StatelessWidget {
  const AppListSkeleton({
    this.itemCount = 6,
    this.itemHeight = _defaultItemHeight,
    super.key,
  });

  // No resource token matches this row height — named locally.
  static const double _defaultItemHeight = 96;

  final int itemCount;
  final double itemHeight;

  @override
  Widget build(BuildContext context) {
    return Skeletonizer.zone(
      child: AppListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        itemCount: itemCount,
        itemBuilder: (_, _) => Bone(
          height: itemHeight,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
    );
  }
}
