import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_date_time_picker.dart';

final appDateTimePickerStory = WidgetStory(
  type: AppDateTimePicker,
  family: CatalogSection.inputs,
  states: [
    StoryState('Empty', (context) {
      DateTime? value;
      return StatefulBuilder(
        builder: (context, setState) => AppDateTimePicker(
          label: AppLocalizations.of(context).catalogDate,
          value: value,
          onChanged: (picked) => setState(() => value = picked),
        ),
      );
    }),
    StoryState(
      'Disabled',
      (context) => AppDateTimePicker(
        label: AppLocalizations.of(context).catalogDate,
        value: null,
        enabled: false,
        onChanged: (_) {},
      ),
    ),
  ],
);
