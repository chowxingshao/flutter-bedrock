import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';

final appIconStory = WidgetStory(
  type: AppIcon,
  family: CatalogSection.surfaces,
  states: [
    StoryState(
      'Default',
      (context) => const Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.md,
        children: [
          AppIcon(AppIcons.home),
          AppIcon(AppIcons.settings),
          AppIcon(AppIcons.info),
          AppIcon(AppIcons.add),
          AppIcon(AppIcons.chat),
        ],
      ),
    ),
  ],
);
