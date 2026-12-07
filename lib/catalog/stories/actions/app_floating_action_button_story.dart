import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_floating_action_button/app_floating_action_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';

Widget _fab(BuildContext context, {required bool enabled}) => Align(
  alignment: AlignmentDirectional.centerStart,
  child: AppFloatingActionButton(
    onPressed: enabled ? () {} : null,
    tooltip: AppLocalizations.of(context).catalogSample,
    child: const AppIcon(AppIcons.add),
  ),
);

final appFloatingActionButtonStory = WidgetStory(
  type: AppFloatingActionButton,
  family: CatalogSection.actions,
  states: [
    StoryState('Default', (context) => _fab(context, enabled: true)),
    StoryState('Disabled', (context) => _fab(context, enabled: false)),
  ],
);
