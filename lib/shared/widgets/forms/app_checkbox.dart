import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/utils/app_haptics.dart';

/// A labelled checkbox row (tap anywhere to toggle), with an optional
/// [subtitle]. Styling comes from the checkbox theme.
class AppCheckbox extends StatelessWidget {
  const AppCheckbox({
    required this.value,
    required this.onChanged,
    required this.label,
    this.isRequired = false,
    this.subtitle,
    super.key,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String label;

  /// When true, the label shows a red `*` to mark the field mandatory.
  final bool isRequired;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final title = isRequired
        ? Text.rich(
            TextSpan(
              text: label,
              children: [
                TextSpan(
                  text: ' *',
                  style: TextStyle(color: context.appColors.error),
                ),
              ],
            ),
            style: context.appText.bodyLarge,
          )
        : Text(label, style: context.appText.bodyLarge);

    return CheckboxListTile(
      value: value,
      onChanged: onChanged == null
          ? null
          : (v) {
              AppHaptics.selection();
              onChanged!(v ?? false);
            },
      enableFeedback: false,
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      title: title,
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle!,
              style: context.appText.labelSmall.copyWith(
                color: context.appColors.textSecondary,
              ),
            ),
    );
  }
}
