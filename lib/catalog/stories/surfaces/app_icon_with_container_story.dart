import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_with_container/app_icon_with_container.dart';

final appIconWithContainerStory = WidgetStory(
  type: AppIconWithContainer,
  family: CatalogSection.surfaces,
  states: [
    StoryState(
      'Shapes',
      (context) => Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.md,
        children: [
          for (final shape in AppIconShape.values)
            AppIconWithContainer(
              icon: const AppIcon(AppIcons.home),
              shape: shape,
            ),
        ],
      ),
      golden: true,
    ),
    StoryState(
      'Sizes',
      (context) => Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.md,
        children: [
          for (final size in AppSize.values)
            AppIconWithContainer(
              icon: const AppIcon(AppIcons.home),
              size: size,
            ),
        ],
      ),
    ),
  ],
);
