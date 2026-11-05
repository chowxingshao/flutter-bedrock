import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_chip/app_chip.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';

/// One chip in an [AppFilterChipsBar] — a **descriptor**, not a widget itself
/// (mirrors [AppChoice]'s pairing with `AppChoiceChips`). Note this is a
/// different concept from Material's own `FilterChip` widget, despite the
/// similar name.
class AppFilterChip {
  const AppFilterChip({
    required this.label,
    this.onRemoved,
    this.onTap,
    this.tone = AppTone.secondary,
    this.icon,
  });

  final String label;

  /// Shows a trailing ✕ that clears this filter. `null` = not clearable (a
  /// mode chip that's always shown has no cleared state).
  final VoidCallback? onRemoved;

  /// Tapping the chip body (not the ✕) — normally reopens the filter sheet.
  final VoidCallback? onTap;

  final AppTone tone;
  final AppIconData? icon;
}

/// Whether any chip in this list can be cleared — the single source of truth
/// for a search bar's `hasActiveFilters`.
extension AppFilterChipsX on List<AppFilterChip> {
  bool get hasClearable => any((f) => f.onRemoved != null);
}

/// A horizontally scrolling row of active-filter chips, shown directly below
/// a search bar (or below the app bar on search-less screens) at the same
/// horizontal padding as the list. Empty list renders nothing — the vertical
/// gap lives in [padding] itself, never a sibling `SizedBox`, so an empty bar
/// never leaves a stray gap.
///
/// A [SingleChildScrollView] rather than a `Wrap`: the row then has exactly
/// two heights (zero and one line) instead of reflowing and shoving the list
/// down mid-interaction.
class AppFilterChipsBar extends StatelessWidget {
  const AppFilterChipsBar({
    required this.filters,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.md,
      0,
      AppSpacing.md,
      AppSpacing.sm,
    ),
    super.key,
  });

  final List<AppFilterChip> filters;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (filters.isEmpty) return const SizedBox.shrink();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < filters.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            _FilterChipView(filters[i]),
          ],
        ],
      ),
    );
  }
}

class _FilterChipView extends StatelessWidget {
  const _FilterChipView(this.filter);

  final AppFilterChip filter;

  @override
  Widget build(BuildContext context) {
    final chip = AppChip(
      label: filter.label,
      tone: filter.tone,
      icon: filter.icon,
      onRemoved: filter.onRemoved,
    );
    final onTap = filter.onTap;
    if (onTap == null) return chip;
    return GestureDetector(onTap: onTap, child: chip);
  }
}
