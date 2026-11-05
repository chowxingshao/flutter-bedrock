import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';

/// Builds a plain inline label, appending a red `*` when the field
/// [isRequired]. Returns `null` when [label] is null. For a field's *external*
/// state-coloured label (above the input, tracking focus/error), use
/// [AppFieldLabel] instead — this is for a label composed directly into a custom
/// layout (e.g. `media_picker.dart`'s header row).
Widget? fieldLabel(
  BuildContext context,
  String? label, {
  required bool isRequired,
}) {
  if (label == null) return null;
  if (!isRequired) return Text(label);
  return Text.rich(
    TextSpan(
      text: label,
      children: [
        TextSpan(
          text: ' *',
          style: TextStyle(color: context.appColors.error),
        ),
      ],
    ),
  );
}

/// The **external** field label shown above an input (Figma text-input system).
/// Its colour tracks state: `error` when [hasError], `primary` when [focused],
/// otherwise `textSecondary`. Appends a red `*` when [isRequired].
class AppFieldLabel extends StatelessWidget {
  const AppFieldLabel(
    this.label, {
    this.isRequired = false,
    this.focused = false,
    this.hasError = false,
    super.key,
  });

  final String label;
  final bool isRequired;
  final bool focused;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final color = hasError
        ? colors.error
        : (focused ? colors.primary : colors.textSecondary);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Text.rich(
        TextSpan(
          text: label,
          children: isRequired
              ? [
                  TextSpan(
                    text: ' *',
                    style: TextStyle(color: colors.error),
                  ),
                ]
              : null,
        ),
        style: context.appText.labelLarge.copyWith(color: color),
      ),
    );
  }
}
