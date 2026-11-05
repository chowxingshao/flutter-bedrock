import 'package:flutter_bedrock/shared/theme/enums/app_shape.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter/material.dart';

/// A multi-line text input (textarea) built on [AppTextField], for longer free
/// text such as reasons, notes, or addresses. Inherits the external
/// state-coloured label + [shape] from [AppTextField].
class AppTextArea extends StatelessWidget {
  const AppTextArea({
    this.controller,
    this.label,
    this.isRequired = false,
    this.hint,
    this.helperText,
    this.errorText,
    this.shape = AppShape.rounded,
    this.minLines = 3,
    this.maxLines = 6,
    this.enabled = true,
    this.validator,
    this.onChanged,
    super.key,
  });

  final TextEditingController? controller;
  final String? label;

  /// When true, the label shows a red `*` to mark the field mandatory.
  final bool isRequired;
  final String? hint;
  final String? helperText;
  final String? errorText;
  final AppShape shape;
  final int minLines;
  final int maxLines;
  final bool enabled;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      controller: controller,
      label: label,
      isRequired: isRequired,
      hint: hint,
      helperText: helperText,
      errorText: errorText,
      shape: shape,
      enabled: enabled,
      validator: validator,
      onChanged: onChanged,
      minLines: minLines,
      maxLines: maxLines,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
    );
  }
}
