import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_time_picker.dart';

final appTimePickerStory = WidgetStory(
  type: AppTimePicker,
  family: CatalogSection.inputs,
  states: [
    StoryState('Empty', (context) {
      TimeOfDay? value;
      return StatefulBuilder(
        builder: (context, setState) => AppTimePicker(
          label: AppLocalizations.of(context).catalogTime,
          value: value,
          onChanged: (picked) => setState(() => value = picked),
        ),
      );
    }),
    StoryState(
      'Disabled',
      (context) => AppTimePicker(
        label: AppLocalizations.of(context).catalogTime,
        value: null,
        enabled: false,
        onChanged: (_) {},
      ),
    ),
  ],
);
