import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_area.dart';

final appTextAreaStory = WidgetStory(
  type: AppTextArea,
  family: CatalogSection.inputs,
  states: [
    StoryState(
      'Default',
      (context) =>
          AppTextArea(label: AppLocalizations.of(context).itemsDescription),
    ),
    StoryState(
      'Disabled',
      (context) => AppTextArea(
        enabled: false,
        label: AppLocalizations.of(context).itemsDescription,
      ),
    ),
  ],
);
