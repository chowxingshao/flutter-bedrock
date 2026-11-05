import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_shape.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_field_label.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_input_theme.dart';

/// One option in an [AppDropdownField].
class AppDropdownItem<T> {
  const AppDropdownItem({required this.value, required this.label, this.icon});

  final T value;
  final String label;
  final AppIconData? icon;
}

/// A labelled dropdown built on Material's [DropdownMenu]: the option list opens
/// **directly below the field, at the same width**. Nothing here is custom-drawn
/// — both the field styling and the menu surface come from the shared
/// `AppInputTheme` (`forms/` group: `InputDecorationTheme` +
/// [DropdownMenuThemeData]), so both restyle centrally.
///
/// ```dart
/// AppDropdownField<LeaveType>(
///   label: l10n.leaveType,
///   value: selected,
///   items: const [
///     AppDropdownItem(value: LeaveType.annual, label: 'Annual'),
///     AppDropdownItem(value: LeaveType.sick, label: 'Sick'),
///   ],
///   onChanged: (v) => setState(() => selected = v),
/// )
/// ```
class AppDropdownField<T> extends StatelessWidget {
  const AppDropdownField({
    required this.items,
    this.value,
    this.onChanged,
    this.label,
    this.isRequired = false,
    this.hint,
    this.prefixIcon,
    this.shape = AppShape.rounded,
    this.enabled = true,
    super.key,
  });

  final List<AppDropdownItem<T>> items;
  final T? value;
  final ValueChanged<T?>? onChanged;
  final String? label;

  /// When true, the label shows a red `*` to mark the field mandatory.
  final bool isRequired;

  /// Placeholder shown inside the empty field. Falls back to [label] when
  /// null, so a field is never visually empty even before per-field copy is
  /// written.
  final String? hint;
  final Widget? prefixIcon;

  /// Rounded (default) or fully-pill field corners.
  final AppShape shape;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    final menu = DropdownMenu<T>(
      inputDecorationTheme: AppInputTheme.shaped(context, colors, shape),
      // `DropdownMenu` only applies `initialSelection` when a matching entry
      // exists at that moment, and it doesn't re-sync the shown label when the
      // entries change later. So a field whose options load asynchronously
      // (e.g. departments/offices fetched after first build) with a pre-set
      // `value` renders blank forever. Key the menu on the value + the option
      // set so it's rebuilt — re-applying the selection — once the matching
      // entry arrives.
      key: ValueKey(Object.hashAll([value, ...items.map((i) => i.value)])),
      initialSelection: value,
      enabled: enabled && onChanged != null,
      // Fill the parent's width; the menu then matches the field width.
      expandedInsets: EdgeInsets.zero,
      // Tap to open — no free-text entry / search (this is a plain select).
      requestFocusOnTap: false,
      enableSearch: false,
      hintText: hint ?? label,
      leadingIcon: prefixIcon,
      trailingIcon: AppIcon(
        AppIcons.down,
        size: AppIconSize.md,
        color: colors.textSecondary,
      ),
      selectedTrailingIcon: AppIcon(
        AppIcons.up,
        size: AppIconSize.md,
        color: colors.textSecondary,
      ),
      onSelected: onChanged,
      dropdownMenuEntries: [
        for (final item in items)
          DropdownMenuEntry<T>(
            value: item.value,
            label: item.label,
            leadingIcon: item.icon == null
                ? null
                : AppIcon(item.icon!, size: AppIconSize.sm),
          ),
      ],
    );

    final lbl = label;
    if (lbl == null) return menu;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppFieldLabel(lbl, isRequired: isRequired),
        menu,
      ],
    );
  }
}
