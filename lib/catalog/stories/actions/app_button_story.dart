import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';

final appButtonStory = WidgetStory(
  type: AppButton,
  family: CatalogSection.actions,
  states: [
    StoryState(
      'Variants',
      (context) => storyColumn([
        for (final variant in AppButtonVariant.values)
          AppButton(label: variant.name, variant: variant, onPressed: () {}),
      ]),
    ),
    StoryState(
      'Sizes',
      (context) => storyColumn([
        for (final size in AppSize.values)
          AppButton(label: size.name, size: size, onPressed: () {}),
      ]),
    ),
    StoryState(
      'Disabled',
      (context) => storyColumn([
        for (final variant in AppButtonVariant.values)
          AppButton(label: variant.name, variant: variant),
      ]),
    ),
    StoryState(
      'Loading',
      (context) => AppButton(
        label: AppLocalizations.of(context).catalogLoading,
        isLoading: true,
        onPressed: () {},
      ),
    ),
  ],
);
