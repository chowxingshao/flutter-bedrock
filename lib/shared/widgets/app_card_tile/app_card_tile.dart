import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter/material.dart';

// Re-export AppCard's pieces — every AppCardTile call site reaches for
// AppCardLeading (the leading slot) and often AppCardVariant too.
export 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';

/// The repeated card-list structure (Figma's list-row cards: department,
/// office location, venue, public holiday, work schedule, form, …): a
/// [leading] slot, a title/subtitle/detail text column, and a [trailing] slot
/// — laid out to match `AppCardTileSkeleton` exactly (leading → `md` gap →
/// `Expanded` title column → `sm` gap → trailing), so the two stay in
/// lockstep.
///
/// This wraps an [AppCard] rather than extending it — it fixes the header
/// composition (title/subtitle/detail typography, gaps) that a plain
/// [AppCard] leaves free-form. Pass an [AppCardLeading], an [AppAvatar], or
/// any widget as [leading]; [trailing] is typically a chip, an [AppMenu], or
/// a `Row` of both.
///
/// ```dart
/// AppCardTile(
///   leading: AppCardLeading(AppIcons.department),
///   title: department.name,
///   trailing: AppMenu(items: [editItem, deleteItem]),
///   onTap: () => context.push(...),
/// )
/// ```
class AppCardTile extends StatelessWidget {
  const AppCardTile({
    required this.title,
    this.leading,
    this.subtitle,
    this.detail,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.variant = AppCardVariant.outlined,
    this.backgroundColor,
    this.titleMaxLines = 1,
    super.key,
  });

  final Widget? leading;

  /// The card's title, `titleMedium`.
  final String title;

  /// The card's subtitle, `bodyMedium` + `textSecondary`.
  final String? subtitle;

  /// An optional tertiary line under [subtitle] (e.g. a geofence address, a
  /// grace-period note), `bodySmall` + `textSecondary`.
  final String? detail;

  final Widget? trailing;

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// The card's surface treatment. Defaults to [AppCardVariant.outlined] —
  /// the list-row look.
  final AppCardVariant variant;

  final Color? backgroundColor;

  final int titleMaxLines;

  @override
  Widget build(BuildContext context) {
    final text = context.appText;
    final colors = context.appColors;
    final secondaryStyle = text.bodyMedium.copyWith(
      color: colors.textSecondary,
    );
    final detailStyle = text.bodySmall.copyWith(color: colors.textSecondary);

    return AppCard(
      variant: variant,
      backgroundColor: backgroundColor,
      onTap: onTap,
      onLongPress: onLongPress,
      child: Row(
        children: [
          if (leading != null) ...[
            leading!,
            const SizedBox(width: AppSpacing.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: text.titleMedium,
                  maxLines: titleMaxLines,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: secondaryStyle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                if (detail != null)
                  Text(
                    detail!,
                    style: detailStyle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSpacing.sm),
            trailing!,
          ],
        ],
      ),
    );
  }
}
