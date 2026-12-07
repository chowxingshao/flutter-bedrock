import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_chip/app_chip.dart';

final appChipStory = WidgetStory(
  type: AppChip,
  family: CatalogSection.selection,
  states: [
    StoryState(
      'Tones',
      (context) => Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          for (final tone in AppTone.values)
            AppChip(label: tone.name, tone: tone),
        ],
      ),
    ),
  ],
);
