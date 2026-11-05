import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_icon_size.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/utils/app_haptics.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter/material.dart';

/// One choice in an [AppChoiceChips].
class AppChoice<T> {
  const AppChoice({required this.value, required this.label, this.icon});

  final T value;
  final String label;

  /// An optional leading glyph shown before the [label] (the chip's avatar).
  final AppIconData? icon;
}

/// A horizontal, scrollable row of single-select `ChoiceChip`s (Figma's
/// segmented-control intent, built on the Material [ChoiceChip] rather than
/// [SegmentedButton] so it restyles from `AppChipTheme` like every other chip).
///
/// Tapping a new [AppChoice] fires [AppHaptics.selection] and [onSelected];
/// tapping the already-selected chip is a no-op (single-select can't be
/// deselected).
///
/// ```dart
/// AppChoiceChips<TeamBoardStatus>(
///   options: [
///     AppChoice(value: TeamBoardStatus.present, label: 'Present 12'),
///     AppChoice(value: TeamBoardStatus.absent, label: 'Absent 3'),
///   ],
///   selected: status,
///   onSelected: (v) => setState(() => status = v),
/// )
/// ```
class AppChoiceChips<T> extends StatelessWidget {
  const AppChoiceChips({
    required this.options,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<AppChoice<T>> options;

  /// The currently selected value (compared to each option's `value`).
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.sm),
            ChoiceChip(
              avatar: options[i].icon == null
                  ? null
                  : AppIcon(
                      options[i].icon!,
                      size: AppIconSize.sm,
                      color: colors.textPrimary,
                    ),
              label: Text(options[i].label),
              selected: options[i].value == selected,
              showCheckmark: false,
              selectedColor: colors.primaryContainer,
              onSelected: (isSelected) {
                final value = options[i].value;
                if (!isSelected || value == selected) return;
                AppHaptics.selection();
                onSelected(value);
              },
            ),
          ],
        ],
      ),
    );
  }
}
