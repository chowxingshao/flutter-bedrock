import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_slider.dart';

final appSliderStory = WidgetStory(
  type: AppSlider,
  family: CatalogSection.selection,
  covers: [AppRangeSlider],
  states: [
    StoryState('Slider', (context) {
      var value = 0.5;
      return StatefulBuilder(
        builder: (context, setState) => AppSlider(
          value: value,
          onChanged: (next) => setState(() => value = next),
        ),
      );
    }),
    StoryState('Range slider', (context) {
      var values = const RangeValues(0.2, 0.8);
      return StatefulBuilder(
        builder: (context, setState) => AppRangeSlider(
          values: values,
          onChanged: (next) => setState(() => values = next),
        ),
      );
    }),
    StoryState(
      'Disabled',
      (context) => storyColumn([
        const AppSlider(value: 0.5, onChanged: null),
        const AppRangeSlider(values: RangeValues(0.2, 0.8), onChanged: null),
      ]),
    ),
  ],
);
