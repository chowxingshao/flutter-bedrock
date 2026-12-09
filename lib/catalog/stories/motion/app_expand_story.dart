import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_expand.dart';

final appExpandStory = WidgetStory(
  type: AppExpand,
  family: CatalogSection.motion,
  states: [
    StoryState('Toggle', (context) {
      var expanded = false;
      return StatefulBuilder(
        builder: (context, setState) {
          final l = AppLocalizations.of(context);
          return storyColumn([
            AppButton(
              label: l.catalogAnimate,
              onPressed: () => setState(() => expanded = !expanded),
            ),
            AppExpand(
              expanded: expanded,
              child: AppCard(
                child: storyColumn([
                  for (var i = 1; i <= 3; i++) Text('${l.catalogSample} $i'),
                ]),
              ),
            ),
          ]);
        },
      );
    }),
  ],
);
