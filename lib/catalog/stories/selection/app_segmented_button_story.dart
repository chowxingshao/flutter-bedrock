import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_segmented_button/app_segmented_button.dart';

List<ButtonSegment<int>> _segments(BuildContext context) {
  final l = AppLocalizations.of(context);
  return [
    ButtonSegment(value: 0, label: Text(l.itemsActive)),
    ButtonSegment(value: 1, label: Text(l.itemsArchived)),
  ];
}

final appSegmentedButtonStory = WidgetStory(
  type: AppSegmentedButton,
  family: CatalogSection.selection,
  states: [
    StoryState('Default', (context) {
      var selected = 0;
      return StatefulBuilder(
        builder: (context, setState) => AppSegmentedButton<int>(
          segments: _segments(context),
          selected: {selected},
          onSelectionChanged: (value) => setState(() => selected = value.first),
        ),
      );
    }),
    StoryState(
      'Disabled',
      (context) => AppSegmentedButton<int>(
        segments: _segments(context),
        selected: const {0},
        onSelectionChanged: null,
      ),
    ),
  ],
);
