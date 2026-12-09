import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/motion/app_swap.dart';

final appSwapStory = WidgetStory(
  type: AppSwap,
  family: CatalogSection.motion,
  note: 'Keys the child by value; a new value swaps.',
  states: [
    StoryState('Toggle', (context) {
      var on = false;
      return StatefulBuilder(
        builder: (context, setState) {
          final l = AppLocalizations.of(context);
          return storyColumn([
            AppButton(
              label: l.catalogAnimate,
              onPressed: () => setState(() => on = !on),
            ),
            Center(
              child: AppSwap(
                value: on,
                child: Text(
                  on ? '${l.catalogSample} 2' : '${l.catalogSample} 1',
                ),
              ),
            ),
          ]);
        },
      );
    }),
  ],
);
