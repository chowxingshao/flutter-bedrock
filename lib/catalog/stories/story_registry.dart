import 'package:flutter_bedrock/catalog/stories/actions/app_button_story.dart';
import 'package:flutter_bedrock/catalog/stories/actions/app_floating_action_button_story.dart';
import 'package:flutter_bedrock/catalog/stories/actions/app_icon_button_story.dart';
import 'package:flutter_bedrock/catalog/story.dart';

/// Every story the catalog shows. `dart run tool/generate.dart component`
/// adds new entries above the anchor; never delete or rename it (CLAUDE.md).
final List<WidgetStory> catalogStories = [
  appButtonStory,
  appFloatingActionButtonStory,
  appIconButtonStory,
  // bedrock:anchor catalog-stories
];
