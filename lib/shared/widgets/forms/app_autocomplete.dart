import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';

class AppAutocomplete<T extends Object> extends StatelessWidget {
  const AppAutocomplete({
    required this.optionsBuilder,
    this.onSelected,
    this.displayStringForOption = RawAutocomplete.defaultStringForOption,
    this.label,
    this.enabled = true,
    super.key,
  });
  final AutocompleteOptionsBuilder<T> optionsBuilder;
  final AutocompleteOnSelected<T>? onSelected;
  final AutocompleteOptionToString<T> displayStringForOption;
  final String? label;
  final bool enabled;
  @override
  Widget build(BuildContext context) => Autocomplete<T>(
    optionsBuilder: enabled ? optionsBuilder : (_) => <T>[],
    onSelected: onSelected,
    displayStringForOption: displayStringForOption,
    fieldViewBuilder: (context, controller, focusNode, onSubmitted) =>
        AppTextField(
          label: label,
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          onSubmitted: (_) => onSubmitted(),
        ),
  );
}
