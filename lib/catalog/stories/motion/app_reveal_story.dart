import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_reveal/app_reveal.dart';

final appRevealStory = WidgetStory(
  type: AppReveal,
  family: CatalogSection.motion,
  states: [
    StoryState(
      'Single',
      (context) =>
          AppReveal(child: Text(AppLocalizations.of(context).catalogSample)),
    ),
    StoryState('Staggered', (context) {
      final sample = AppLocalizations.of(context).catalogSample;
      return AppReveal.list(
        children: [for (var i = 1; i <= 3; i++) Text('$sample $i')],
      );
    }),
  ],
);
