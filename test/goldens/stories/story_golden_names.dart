import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/story.dart';

/// The surface every story golden is pumped on.
const Size storyGoldenSize = Size(390, 420);

/// `AppIconButton` → `app_icon_button`; `With subtitle` → `with_subtitle`.
String snakeCase(String text) => text
    .trim()
    .replaceAllMapped(RegExp('(?<=[a-z0-9])([A-Z])'), (m) => '_${m[1]}')
    .replaceAll(' ', '_')
    .toLowerCase();

/// The golden file name of [state] in [brightness], relative to
/// `test/goldens/stories/goldens/`.
String storyGoldenFile(
  WidgetStory story,
  StoryState state,
  Brightness brightness,
) => '${snakeCase(story.name)}_${snakeCase(state.name)}_${brightness.name}.png';
