import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/shared/widgets/app_divider/app_divider.dart';

final appDividerStory = WidgetStory(
  type: AppDivider,
  family: CatalogSection.surfaces,
  states: [StoryState('Default', (context) => const AppDivider())],
);
