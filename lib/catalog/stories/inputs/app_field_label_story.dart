import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_field_label.dart';

final appFieldLabelStory = WidgetStory(
  type: AppFieldLabel,
  family: CatalogSection.inputs,
  states: [
    StoryState('States', (context) {
      final name = AppLocalizations.of(context).itemsName;
      return storyColumn([
        AppFieldLabel(name),
        AppFieldLabel(name, isRequired: true),
        AppFieldLabel(name, focused: true),
        AppFieldLabel(name, hasError: true),
      ]);
    }, golden: true),
  ],
);
