import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_border_width.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_avatar/app_avatar.dart';
import 'package:flutter_bedrock/shared/widgets/app_pressable/app_pressable.dart';

/// One person in an [AppAvatarGroup].
class AvatarGroupItem {
  const AvatarGroupItem({required this.name, this.imageUrl});

  final String name;

  /// Resolvable avatar URL, or null to fall back to initials.
  final String? imageUrl;
}

/// An overlapping row of small avatars capped with a "+N" bubble — the "who's
/// here" affordance for event attendees, calendar leave groups, etc. Optionally
/// tappable (e.g. to open a full roster sheet).
///
/// Figma `AvatarGroup`: small (24) avatars stepped by 16 (⅓ overlap), each with
/// a surface ring so overlaps stay distinct, then a `+N` bubble for the overflow.
class AppAvatarGroup extends StatelessWidget {
  const AppAvatarGroup({
    required this.avatars,
    required this.total,
    this.onTap,
    this.maxVisible = 5,
    super.key,
  });

  /// The people to show (already ordered); only the first [maxVisible] render.
  final List<AvatarGroupItem> avatars;

  /// The true total — when greater than what's shown, a `+N` bubble is appended.
  final int total;
  final VoidCallback? onTap;
  final int maxVisible;

  static const double _size = 24; // AppSize.small avatar diameter
  static const double _step = AppSpacing.md; // 16 — Figma overlap step

  @override
  Widget build(BuildContext context) {
    final shown = avatars.take(maxVisible).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    final extra = total - shown.length;
    final hasExtra = extra > 0;
    final circles = shown.length + (hasExtra ? 1 : 0);

    final stack = SizedBox(
      height: _size,
      width: (circles - 1) * _step + _size,
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            Positioned(
              left: i * _step,
              child: _Ring(
                child: AppAvatar(
                  name: shown[i].name,
                  imageUrl: shown[i].imageUrl,
                  size: AppSize.small,
                ),
              ),
            ),
          if (hasExtra)
            Positioned(
              left: shown.length * _step,
              child: _Ring(
                child: Container(
                  width: _size,
                  height: _size,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.appColors.surfaceContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '+$extra',
                    style: context.appText.labelSmall.copyWith(
                      color: context.appColors.textSecondary,
                      fontWeight: FontWeight.w600,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    if (onTap == null) return stack;

    return AppPressable(
      builder: (context, controller) => InkWell(
        statesController: controller,
        onTap: onTap,
        customBorder: const StadiumBorder(),
        enableFeedback: false,
        child: stack,
      ),
    );
  }
}

/// A surface ring around an avatar so overlapping avatars stay distinct.
class _Ring extends StatelessWidget {
  const _Ring({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: context.appColors.surface,
          width: AppBorderWidth.thick,
        ),
      ),
      child: child,
    );
  }
}
