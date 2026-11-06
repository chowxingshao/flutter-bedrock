import 'package:flutter/material.dart';

@immutable
class AppRadioOption<T> {
  const AppRadioOption({
    required this.value,
    required this.label,
    this.enabled = true,
  });
  final T value;
  final String label;
  final bool enabled;
}

/// Labelled radio choices using the ambient radio/list themes.
class AppRadioGroup<T> extends StatelessWidget {
  const AppRadioGroup({
    required this.value,
    required this.options,
    required this.onChanged,
    super.key,
  });
  final T? value;
  final List<AppRadioOption<T>> options;
  final ValueChanged<T?>? onChanged;
  @override
  Widget build(BuildContext context) => RadioGroup<T>(
    groupValue: value,
    onChanged: (next) => onChanged?.call(next),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final option in options)
          RadioListTile<T>(
            value: option.value,
            title: Text(option.label),
            enabled: onChanged != null && option.enabled,
          ),
      ],
    ),
  );
}
