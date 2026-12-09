import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_text_hero.dart';

final appTextHeroStory = WidgetStory(
  type: AppTextHero,
  family: CatalogSection.motion,
  note: 'Flies between routes with the same tag; see Items list → detail.',
  states: [
    StoryState(
      'Default',
      (context) => AppTextHero(
        tag: 'catalog-text-hero',
        text: AppLocalizations.of(context).catalogSample,
        style: Theme.of(context).textTheme.headlineSmall,
      ),
    ),
  ],
);
