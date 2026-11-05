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

/// A date field styled like [AppTextField] (it reuses the input decoration
/// theme): an external state-coloured [label] above a read-only box that opens
/// the platform date picker on tap and reports via [onChanged].
///
/// ```dart
/// AppDatePicker(
///   label: l10n.leaveStartDate,
///   value: _startDate,
///   onChanged: (d) => setState(() => _startDate = d),
/// )
/// ```
class AppDatePicker extends StatelessWidget {
  const AppDatePicker({
    required this.value,
    required this.onChanged,
    this.label,
    this.isRequired = false,
    this.hint,
    this.errorText,
    this.shape = AppShape.rounded,
    this.firstDate,
    this.lastDate,
    this.format,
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
  final String? errorText;

  /// Rounded (default) or fully-pill field corners.
  final AppShape shape;
  final DateTime? firstDate;
  final DateTime? lastDate;

  /// Display format for the selected date. Defaults to `d MMMM y`.
  final DateFormat? format;
  final bool enabled;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: value ?? now,
      firstDate: firstDate ?? DateTime(now.year - 5),
      lastDate: lastDate ?? DateTime(now.year + 5),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final text = context.appText;
    final df = format ?? DateFormat.yMMMMd();

    final field = AppPressable.ink(
      onTap: enabled ? () => _pick(context) : null,
      borderRadius: BorderRadius.circular(AppInputTheme.radiusFor(shape)),
      child: InputDecorator(
        isEmpty: value == null,
        decoration: AppInputTheme.applyShape(
          InputDecoration(
            enabled: enabled,
            errorText: errorText,
            // Pad the glyph and drop the theme's 48px min slot; without this the
            // icon's box is stretched and the glyph renders oversized.
            suffixIcon: Padding(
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
            suffixIconConstraints: const BoxConstraints(),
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
        AppFieldLabel(lbl, isRequired: isRequired, hasError: errorText != null),
        field,
      ],
    );
  }
}
