import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_switch.dart';

Widget _interactive({required bool initial}) {
  var on = initial;
  return StatefulBuilder(
    builder: (context, setState) => AppSwitch(
      label: AppLocalizations.of(context).catalogSample,
      value: on,
      onChanged: (value) => setState(() => on = value),
    ),
  );
}

final appSwitchStory = WidgetStory(
  type: AppSwitch,
  family: CatalogSection.selection,
  states: [
    StoryState('On', (context) => _interactive(initial: true)),
    StoryState('Off', (context) => _interactive(initial: false)),
    StoryState(
      'Disabled',
      (context) => AppSwitch(
        label: AppLocalizations.of(context).catalogSample,
        value: true,
        onChanged: null,
      ),
    ),
  ],
);
