import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_autocomplete.dart';

Iterable<String> _options(TextEditingValue value) =>
    ['Alpha', 'Beta', 'Gamma'].where(
      (option) => option.toLowerCase().contains(value.text.toLowerCase()),
    );

final appAutocompleteStory = WidgetStory(
  type: AppAutocomplete,
  family: CatalogSection.inputs,
  states: [
    StoryState(
      'Default',
      (context) => AppAutocomplete<String>(
        label: AppLocalizations.of(context).catalogSample,
        optionsBuilder: _options,
      ),
    ),
    StoryState(
      'Disabled',
      (context) => AppAutocomplete<String>(
        label: AppLocalizations.of(context).catalogSample,
        enabled: false,
        optionsBuilder: _options,
      ),
    ),
  ],
);
