import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_date_picker.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_date_range_picker.dart';

final appDatePickerStory = WidgetStory(
  type: AppDatePicker,
  family: CatalogSection.inputs,
  note: 'Also shows showAppDateRangePicker, which has no widget of its own.',
  states: [
    StoryState('Empty', (context) {
      DateTime? value;
      return StatefulBuilder(
        builder: (context, setState) => AppDatePicker(
          label: AppLocalizations.of(context).catalogDate,
          value: value,
          onChanged: (picked) => setState(() => value = picked),
        ),
      );
    }),
    StoryState(
      'Disabled',
      (context) => AppDatePicker(
        label: AppLocalizations.of(context).catalogDate,
        value: null,
        enabled: false,
        onChanged: (_) {},
      ),
    ),
    StoryState('Range picker', (context) {
      DateTimeRange? range;
      return StatefulBuilder(
        builder: (context, setState) => AppButton(
          label: AppLocalizations.of(context).catalogRange,
          onPressed: () async {
            final picked = await showAppDateRangePicker(
              context,
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
              initialRange: range,
            );
            if (!context.mounted) return;
            if (picked != null) setState(() => range = picked);
          },
        ),
      );
    }),
  ],
);
