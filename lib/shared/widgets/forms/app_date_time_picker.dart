import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_shape.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_pressable/app_pressable.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_field_label.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_input_theme.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// A date-and-time field styled like [AppTextField] (it reuses the input
/// decoration theme): a labelled, read-only box that opens the platform date
/// picker followed by the time picker on tap, and reports the combined
/// [DateTime] via [onChanged].
///
/// Pass [onClear] to swap the calendar glyph for a clear button (for a nullable
/// value like an open shift's clock-out).
///
/// ```dart
/// AppDateTimePicker(
///   label: l10n.attendanceAdjustClockIn,
///   value: _clockInAt,
///   onChanged: (dt) => setState(() => _clockInAt = dt),
/// )
/// ```
class AppDateTimePicker extends StatelessWidget {
  const AppDateTimePicker({
    required this.value,
    required this.onChanged,
    this.label,
    this.isRequired = false,
    this.hint,
    this.initialValue,
    this.firstDate,
    this.lastDate,
    this.format,
    this.onClear,
    this.shape = AppShape.pill,
    this.enabled = true,
    super.key,
  });

  final DateTime? value;
  final ValueChanged<DateTime> onChanged;
  final String? label;

  /// When true, the label shows a red `*` to mark the field mandatory.
  final bool isRequired;

  /// Placeholder shown when [value] is null. Falls back to [label] when
  /// null, so the field is never visually empty.
  final String? hint;

  /// The date-time the pickers open on when [value] is null. Defaults to now.
  final DateTime? initialValue;

  final DateTime? firstDate;
  final DateTime? lastDate;

  /// Display format for the selected value. Defaults to `EEE, d MMM y, h:mm a`.
  final DateFormat? format;

  /// When non-null, a clear button replaces the calendar glyph so the caller can
  /// reset a nullable value.
  final VoidCallback? onClear;

  /// Rounded (default) or fully-pill field corners.
  final AppShape shape;

  final bool enabled;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final initial = value ?? initialValue ?? now;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate ?? DateTime(now.year - 5),
      lastDate: lastDate ?? DateTime(now.year + 5),
    );
    if (date == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return;
    onChanged(
      DateTime(date.year, date.month, date.day, time.hour, time.minute),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final text = context.appText;
    final df = format ?? DateFormat.yMMMEd().add_jm();
    final showClear = onClear != null;

    final field = AppPressable.ink(
      onTap: enabled ? () => _pick(context) : null,
      borderRadius: BorderRadius.circular(AppInputTheme.radiusFor(shape)),
      child: InputDecorator(
        isEmpty: value == null,
        decoration: AppInputTheme.applyShape(
          InputDecoration(
            enabled: enabled,
            // A tappable clear button when clearable; otherwise a padded
            // calendar glyph. Dropping the theme's 48px min slot (via the
            // tight constraints) keeps the glyph from rendering oversized —
            // matching [AppDatePicker]/[AppTimePicker].
            //
            // A raw IconButton, not AppIconButton: InputDecoration.suffixIcon
            // needs this tight, zero-constraint sizing to sit correctly inside
            // the field — AppIconButton's fixed 32/40/48 box wouldn't fit here.
            suffixIcon: showClear
                ? IconButton(
                    icon: AppIcon(
                      AppIcons.close,
                      size: AppIconSize.md,
                      color: colors.textSecondary,
                    ),
                    onPressed: enabled ? onClear : null,
                  )
                : Padding(
                    padding: const EdgeInsets.only(
                      left: AppSpacing.sm,
                      right: AppSpacing.md,
                    ),
                    child: AppIcon(
                      AppIcons.calendar,
                      size: AppIconSize.md,
                      color: colors.textSecondary,
                    ),
                  ),
            suffixIconConstraints: showClear ? null : const BoxConstraints(),
          ),
          colors,
          shape,
        ),
        child: Text(
          value == null ? (hint ?? label ?? '') : df.format(value!),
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
