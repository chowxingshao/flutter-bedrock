import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon_button/app_icon_button.dart';

Widget _wrap(List<Widget> children) => Wrap(
  spacing: AppSpacing.sm,
  runSpacing: AppSpacing.sm,
  children: children,
);

final appIconButtonStory = WidgetStory(
  type: AppIconButton,
  family: CatalogSection.actions,
  states: [
    StoryState(
      'Variants',
      (context) => _wrap([
        for (final variant in AppButtonVariant.values)
          AppIconButton(
            icon: AppIcons.add,
            variant: variant,
            onPressed: () {},
          ),
      ]),
      golden: true,
    ),
    StoryState(
      'Tones',
      (context) => _wrap([
        for (final tone in AppTone.values)
          AppIconButton(
            icon: AppIcons.info,
            variant: AppButtonVariant.tonal,
            tone: tone,
            onPressed: () {},
          ),
      ]),
    ),
    StoryState(
      'Sizes',
      (context) => _wrap([
        for (final size in AppSize.values)
          AppIconButton(icon: AppIcons.add, size: size, onPressed: () {}),
      ]),
    ),
    StoryState(
      'Disabled',
      (context) => _wrap([
        for (final variant in AppButtonVariant.values)
          AppIconButton(icon: AppIcons.add, variant: variant),
      ]),
    ),
  ],
);
