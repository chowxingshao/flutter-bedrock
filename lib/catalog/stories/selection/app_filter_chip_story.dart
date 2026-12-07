import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_chip/app_filter_chip.dart';

final appFilterChipStory = WidgetStory(
  type: AppFilterChip,
  family: CatalogSection.selection,
  states: [
    StoryState('Selected', (context) {
      var selected = true;
      return StatefulBuilder(
        builder: (context, setState) => AppFilterChip(
          label: AppLocalizations.of(context).catalogSample,
          selected: selected,
          onSelected: (value) => setState(() => selected = value),
        ),
      );
    }),
    StoryState(
      'Disabled',
      (context) => AppFilterChip(
        label: AppLocalizations.of(context).catalogSample,
        selected: true,
        onSelected: null,
      ),
    ),
  ],
);
