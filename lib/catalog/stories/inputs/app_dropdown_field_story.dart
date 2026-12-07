import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';

final appDropdownFieldStory = WidgetStory(
  type: AppDropdownField,
  family: CatalogSection.inputs,
  states: [
    StoryState('Default', (context) {
      final sample = AppLocalizations.of(context).catalogSample;
      return AppDropdownField<String>(
        label: sample,
        value: 'a',
        items: [AppDropdownItem(value: 'a', label: sample)],
        onChanged: (_) {},
      );
    }),
    StoryState('Disabled', (context) {
      final sample = AppLocalizations.of(context).catalogSample;
      return AppDropdownField<String>(
        enabled: false,
        label: sample,
        value: 'a',
        items: [AppDropdownItem(value: 'a', label: sample)],
        onChanged: (_) {},
      );
    }),
  ],
);
