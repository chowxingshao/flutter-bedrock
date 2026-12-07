import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_checkbox.dart';

Widget _interactive({required bool initial}) {
  var checked = initial;
  return StatefulBuilder(
    builder: (context, setState) => AppCheckbox(
      label: AppLocalizations.of(context).catalogSample,
      value: checked,
      onChanged: (value) => setState(() => checked = value),
    ),
  );
}

final appCheckboxStory = WidgetStory(
  type: AppCheckbox,
  family: CatalogSection.selection,
  states: [
    StoryState('Checked', (context) => _interactive(initial: true)),
    StoryState('Unchecked', (context) => _interactive(initial: false)),
    StoryState(
      'Disabled',
      (context) => AppCheckbox(
        label: AppLocalizations.of(context).catalogSample,
        value: true,
        onChanged: null,
      ),
    ),
  ],
);
