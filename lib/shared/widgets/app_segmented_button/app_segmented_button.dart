import 'package:flutter/material.dart';

/// Shared segmented selection, styled by AppSegmentedButtonTheme.
class AppSegmentedButton<T> extends StatelessWidget {
  const AppSegmentedButton({
    required this.segments,
    required this.selected,
    required this.onSelectionChanged,
    this.multiSelectionEnabled = false,
    this.emptySelectionAllowed = false,
    super.key,
  });
  final List<ButtonSegment<T>> segments;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onSelectionChanged;
  final bool multiSelectionEnabled;
  final bool emptySelectionAllowed;
  @override
  Widget build(BuildContext context) => SegmentedButton<T>(
    segments: segments,
    selected: selected,
    onSelectionChanged: onSelectionChanged,
    multiSelectionEnabled: multiSelectionEnabled,
    emptySelectionAllowed: emptySelectionAllowed,
  );
}
