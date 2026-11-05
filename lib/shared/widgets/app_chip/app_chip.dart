import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_size.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_chip/app_chip_style.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter/material.dart';

// Re-export the tone so callers get it from the chip (the public entry), per the
// component-first convention. The tone itself is the shared AppTone.
export 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';

/// A small, tinted pill for statuses, categories, types, and tags. Pick a
/// [tone] and a [size]; an optional [icon] sits before the label. Pass
/// [onRemoved] to add a trailing ✕ (e.g. an active-filter chip) — without it
/// the chip carries no tap target at all.
///
/// A thin wrapper over Material's [Chip]: its **shape/border/fill** come from
/// `AppChipTheme` (`ChipThemeData`), so the chip restyles centrally.
/// Per-instance it sets the tone's soft **container** fill + **on-container**
/// foreground (from [AppTone.resolve], i.e. the semantic `*Container` tokens),
/// the borderless filled look, and the [size]'s padding/label/icon geometry.
///
/// ```dart
/// AppChip(label: 'Approved', tone: AppTone.success)
/// AppChip(label: 'Annual', icon: AppIcons.calendar)
/// AppChip(label: 'Sort: Newest', onRemoved: () => controller.resetSort())
/// ```
class AppChip extends StatelessWidget {
  const AppChip({
    required this.label,
    this.tone = AppTone.secondary,
    this.icon,
    this.onRemoved,
    this.size = AppSize.small,
    super.key,
  });

  final String label;
  final AppTone tone;
  final AppIconData? icon;

  /// Shows a trailing ✕ that calls this when tapped (e.g. clear an active
  /// filter). `null` (default) omits it — a status/type pill isn't removable.
  final VoidCallback? onRemoved;

  /// Size tier. Defaults to [AppSize.small] — today's compact look.
  final AppSize size;

  @override
  Widget build(BuildContext context) {
    final c = tone.resolve(context.appColors);
    final spec = AppChipStyle.specFor(size, context.appText);

    return Chip(
      backgroundColor: c.container,
      // A filled status pill carries no outline (unlike the interactive
      // ChoiceChips that share this theme) — not expressible on
      // ChipThemeData, so it lives here. `onRemoved` is the only tap target;
      // the chip body itself is never tappable.
      side: BorderSide.none,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: spec.padding,
      labelPadding: spec.labelPadding,
      onDeleted: onRemoved,
      deleteIcon: AppIcon(AppIcons.close, size: spec.iconSize),
      deleteIconColor: c.onContainer,
      deleteButtonTooltipMessage: context.l10n.filterRemoveTooltip(label),
      // Centre + ellipsis so the chip reads well both content-sized and when
      // stretched inside an [Expanded].
      label: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[
            AppIcon(icon!, size: spec.iconSize, color: c.onContainer),
            const SizedBox(width: AppSpacing.xs),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: spec.labelStyle.copyWith(color: c.onContainer),
            ),
          ),
        ],
      ),
    );
  }
}
