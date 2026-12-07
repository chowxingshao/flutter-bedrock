import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_build_error_view.dart';

final appBuildErrorViewStory = WidgetStory(
  type: AppBuildErrorView,
  family: CatalogSection.feedback,
  states: [
    StoryState(
      'Full',
      // token-ok: fixed demo frame showing the full-size build-error view
      (context) => const SizedBox(height: 260, child: AppBuildErrorView()),
    ),
    StoryState(
      'Compact',
      // token-ok: fixed demo frame showing the compact (row-sized) variant
      (context) => const SizedBox(height: 56, child: AppBuildErrorView()),
    ),
  ],
);
