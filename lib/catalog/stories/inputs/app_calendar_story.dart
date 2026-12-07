import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_calendar.dart';

final appCalendarStory = WidgetStory(
  type: AppCalendar,
  family: CatalogSection.inputs,
  states: [
    StoryState('Default', (context) {
      var value = DateTime(2026, 1, 15);
      return StatefulBuilder(
        builder: (context, setState) => AppCalendar(
          value: value,
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
          onChanged: (picked) => setState(() => value = picked),
        ),
      );
    }),
  ],
);
