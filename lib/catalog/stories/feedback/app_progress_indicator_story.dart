import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_progress_indicator.dart';

final appProgressIndicatorStory = WidgetStory(
  type: AppProgressIndicator,
  family: CatalogSection.feedback,
  states: [
    StoryState('Indeterminate', (context) => const AppProgressIndicator()),
    StoryState('Value', (context) => const AppProgressIndicator(value: 0.5)),
  ],
);
