import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_shape.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_pressable/app_pressable.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_field_label.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_input_theme.dart';
import 'package:flutter/material.dart';

/// A time field styled like [AppTextField] (it reuses the input decoration
/// theme): an external state-coloured [label] above a read-only box that opens
/// the platform time picker on tap and reports the chosen time via [onChanged].
///
/// ```dart
/// AppTimePicker(
///   label: l10n.attendanceScheduleStart,
///   value: _start,
///   onChanged: (t) => setState(() => _start = t),
/// )
/// ```
class AppTimePicker extends StatelessWidget {
  const AppTimePicker({
    required this.value,
    required this.onChanged,
    this.label,
    this.isRequired = false,
    this.hint,
    this.shape = AppShape.rounded,
    this.enabled = true,
    super.key,
  });

  final TimeOfDay? value;
  final ValueChanged<TimeOfDay> onChanged;
  final String? label;

  /// When true, the label shows a red `*` to mark the field mandatory.
  final bool isRequired;

  /// Placeholder shown when [value] is null. Falls back to [label] when
  /// null, so the field is never visually empty.
  final String? hint;

  /// Rounded (default) or fully-pill field corners.
  final AppShape shape;
  final bool enabled;

  Future<void> _pick(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: value ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final text = context.appText;

    final field = AppPressable.ink(
      onTap: enabled ? () => _pick(context) : null,
      borderRadius: BorderRadius.circular(AppInputTheme.radiusFor(shape)),
      child: InputDecorator(
        isEmpty: value == null,
        decoration: AppInputTheme.applyShape(
          InputDecoration(
            enabled: enabled,
            // Pad the glyph and drop the theme's 48px min slot; without this the
            // icon's box is stretched to the min and the glyph renders oversized.
            suffixIcon: Padding(
              padding: const EdgeInsets.only(
                left: AppSpacing.sm,
                right: AppSpacing.md,
              ),
              child: AppIcon(
                AppIcons.time,
                size: AppIconSize.md,
                color: colors.textSecondary,
              ),
            ),
            suffixIconConstraints: const BoxConstraints(),
          ),
          colors,
          shape,
        ),
        child: Text(
          value == null ? (hint ?? label ?? '') : value!.format(context),
          style: value == null
              ? text.bodyLarge.copyWith(color: colors.textSecondary)
              : text.bodyLarge,
        ),
      ),
    );

    final lbl = label;
    if (lbl == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppFieldLabel(lbl, isRequired: isRequired),
        field,
      ],
    );
  }
}
