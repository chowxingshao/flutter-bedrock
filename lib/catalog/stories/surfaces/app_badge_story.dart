import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/shared/widgets/app_badge/app_badge.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';

final appBadgeStory = WidgetStory(
  type: AppBadge,
  family: CatalogSection.surfaces,
  states: [
    StoryState(
      'Count',
      (context) => AppBadge.count(3, child: const AppIcon(AppIcons.chat)),
    ),
  ],
);
