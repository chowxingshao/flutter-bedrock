import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_shake.dart';

final appShakeStory = WidgetStory(
  type: AppShake,
  family: CatalogSection.motion,
  note: 'Replays when trigger changes; pair it with error text.',
  states: [
    StoryState('Play', (context) {
      var attempts = 0;
      return StatefulBuilder(
        builder: (context, setState) {
          final l = AppLocalizations.of(context);
          return storyColumn([
            AppButton(
              label: l.catalogAnimate,
              onPressed: () => setState(() => attempts++),
            ),
            AppShake(
              trigger: attempts,
              child: AppCard(child: Text(l.catalogSample)),
            ),
          ]);
        },
      );
    }),
  ],
);
