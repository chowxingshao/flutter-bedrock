import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_count_up.dart';

final appCountUpStory = WidgetStory(
  type: AppCountUp,
  family: CatalogSection.motion,
  states: [
    StoryState('Change', (context) {
      var total = 120;
      return StatefulBuilder(
        builder: (context, setState) => storyColumn([
          AppButton(
            label: AppLocalizations.of(context).catalogAnimate,
            onPressed: () => setState(() => total += 250),
          ),
          AppCountUp(
            value: total,
            style: Theme.of(context).textTheme.headlineMedium,
          ),
        ]),
      );
    }),
    StoryState(
      'From zero',
      (context) => AppCountUp(
        value: 1280,
        from: 0,
        style: Theme.of(context).textTheme.headlineMedium,
      ),
    ),
  ],
);
