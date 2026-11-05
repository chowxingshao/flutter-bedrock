import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_shape.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_field_label.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_input_theme.dart';

/// A labelled text field with consistent styling and built-in support for the
/// common form needs: an external state-coloured [label] (Figma text-input
/// system), hints, validation, obscuring, keyboard config, and a rounded/pill
/// [shape].
class AppTextField extends StatefulWidget {
  const AppTextField({
    this.controller,
    this.focusNode,
    this.label,
    this.isRequired = false,
    this.hint,
    this.helperText,
    this.errorText,
    this.shape = AppShape.rounded,
    this.obscureText = false,
    this.enabled = true,
    this.autofocus = false,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.textAlign = TextAlign.start,
    this.prefixIcon,
    this.suffixIcon,
    this.validator,
    this.onChanged,
    this.onSubmitted,
    this.inputFormatters,
    this.maxLength,
    this.maxLines = 1,
    this.minLines,
    super.key,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? label;

  /// When true, the label shows a red `*` to mark the field mandatory.
  final bool isRequired;

  /// Placeholder shown inside the empty field. Falls back to [label] when
  /// null, so a field is never visually empty even before per-field copy is
  /// written.
  final String? hint;

  /// Guidance shown below the field (persistent, unlike [hint]).
  final String? helperText;
  final String? errorText;

  /// Pill (default) or rounded field corners.
  final AppShape shape;

  final bool obscureText;
  final bool enabled;
  final bool autofocus;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final TextAlign textAlign;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final List<TextInputFormatter>? inputFormatters;

  /// Maximum character count (enforced + shows the `current/max` counter).
  final int? maxLength;
  final int maxLines;
  final int? minLines;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  FocusNode? _internalNode;
  FocusNode get _node => widget.focusNode ?? (_internalNode ??= FocusNode());
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _node.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(AppTextField old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      old.focusNode?.removeListener(_onFocusChange);
      _node.addListener(_onFocusChange);
    }
  }

  void _onFocusChange() {
    if (_node.hasFocus != _focused) setState(() => _focused = _node.hasFocus);
  }

  @override
  void dispose() {
    _node.removeListener(_onFocusChange);
    _internalNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final label = widget.label;

    final decoration = AppInputTheme.applyShape(
      InputDecoration(
        // Falls back to the label so a field is never visually empty — the
        // label itself renders above the field (AppFieldLabel), not inside it.
        hintText: widget.hint ?? widget.label,
        helperText: widget.helperText,
        errorText: widget.errorText,
        // AppIcon glyphs lack Material's built-in leading gap, so pad the prefix
        // and let the box shrink to icon + padding.
        prefixIcon: widget.prefixIcon == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(
                  left: AppSpacing.md,
                  right: AppSpacing.sm,
                ),
                child: widget.prefixIcon,
              ),
        prefixIconConstraints: const BoxConstraints(),
        suffixIcon: widget.suffixIcon,
      ),
      colors,
      widget.shape,
    );

    final field = TextFormField(
      controller: widget.controller,
      focusNode: _node,
      autofocus: widget.autofocus,
      obscureText: widget.obscureText,
      enabled: widget.enabled,
      style: context.appText.bodyLarge,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      textCapitalization: widget.textCapitalization,
      textAlign: widget.textAlign,
      validator: widget.validator,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      inputFormatters: widget.inputFormatters,
      maxLength: widget.maxLength,
      maxLines: widget.obscureText ? 1 : widget.maxLines,
      minLines: widget.obscureText ? 1 : widget.minLines,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: decoration,
    );

    if (label == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppFieldLabel(
          label,
          isRequired: widget.isRequired,
          focused: _focused,
          hasError: widget.errorText != null,
        ),
        field,
      ],
    );
  }
}
