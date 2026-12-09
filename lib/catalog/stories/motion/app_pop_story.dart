import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_pop.dart';

final appPopStory = WidgetStory(
  type: AppPop,
  family: CatalogSection.motion,
  note: 'Replays when trigger changes; a counter of additions, not a bool.',
  states: [
    StoryState('Play', (context) {
      var taps = 0;
      return StatefulBuilder(
        builder: (context, setState) {
          final l = AppLocalizations.of(context);
          return storyColumn([
            AppButton(
              label: l.catalogAnimate,
              onPressed: () => setState(() => taps++),
            ),
            AppPop(
              trigger: taps,
              child: Text(l.catalogSample, textAlign: TextAlign.center),
            ),
          ]);
        },
      );
    }),
  ],
);
