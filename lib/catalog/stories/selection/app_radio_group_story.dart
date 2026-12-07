import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_radio_group.dart';

List<AppRadioOption<int>> _options(BuildContext context) {
  final l = AppLocalizations.of(context);
  return [
    AppRadioOption(value: 0, label: l.itemsActive),
    AppRadioOption(value: 1, label: l.itemsArchived),
  ];
}

final appRadioGroupStory = WidgetStory(
  type: AppRadioGroup,
  family: CatalogSection.selection,
  states: [
    StoryState('Default', (context) {
      var selected = 0;
      return StatefulBuilder(
        builder: (context, setState) => AppRadioGroup<int>(
          value: selected,
          options: _options(context),
          onChanged: (value) => setState(() => selected = value!),
        ),
      );
    }),
    StoryState(
      'Disabled',
      (context) => AppRadioGroup<int>(
        value: 0,
        options: _options(context),
        onChanged: null,
      ),
    ),
  ],
);
