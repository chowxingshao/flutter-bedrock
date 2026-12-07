import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_loading_indicator.dart';

final appLoadingIndicatorStory = WidgetStory(
  type: AppLoadingIndicator,
  family: CatalogSection.feedback,
  states: [
    StoryState('Default', (context) => const AppLoadingIndicator()),
  ],
);
