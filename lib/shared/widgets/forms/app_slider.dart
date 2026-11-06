import 'package:flutter/material.dart';

/// A themed Material slider. A null callback disables the control.
class AppSlider extends StatelessWidget {
  const AppSlider({
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.label,
    this.semanticFormatterCallback,
    super.key,
  });
  final double value;
  final ValueChanged<double>? onChanged;
  final double min;
  final double max;
  final int? divisions;
  final String? label;
  final SemanticFormatterCallback? semanticFormatterCallback;
  @override
  Widget build(BuildContext context) => Slider(
    value: value,
    onChanged: onChanged,
    min: min,
    max: max,
    divisions: divisions,
    label: label,
    semanticFormatterCallback: semanticFormatterCallback,
  );
}

class AppRangeSlider extends StatelessWidget {
  const AppRangeSlider({
    required this.values,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.labels,
    this.semanticFormatterCallback,
    super.key,
  });
  final RangeValues values;
  final ValueChanged<RangeValues>? onChanged;
  final double min;
  final double max;
  final int? divisions;
  final RangeLabels? labels;
  final SemanticFormatterCallback? semanticFormatterCallback;
  @override
  Widget build(BuildContext context) => RangeSlider(
    values: values,
    onChanged: onChanged,
    min: min,
    max: max,
    divisions: divisions,
    labels: labels,
    semanticFormatterCallback: semanticFormatterCallback,
  );
}
