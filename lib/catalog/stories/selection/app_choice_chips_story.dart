import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_choice_chips/app_choice_chips.dart';

final appChoiceChipsStory = WidgetStory(
  type: AppChoiceChips,
  family: CatalogSection.selection,
  states: [
    StoryState('Default', (context) {
      var selected = 0;
      return StatefulBuilder(
        builder: (context, setState) {
          final l = AppLocalizations.of(context);
          return AppChoiceChips<int>(
            options: [
              AppChoice(value: 0, label: l.itemsActive),
              AppChoice(value: 1, label: l.itemsArchived),
            ],
            selected: selected,
            onSelected: (value) => setState(() => selected = value),
          );
        },
      );
    }),
  ],
);
