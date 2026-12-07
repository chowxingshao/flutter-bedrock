import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_pressable/app_pressable.dart';

Widget _ink(BuildContext context, {bool enabled = true}) => AppPressable.ink(
  onTap: () {},
  enabled: enabled,
  child: Padding(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: Text(AppLocalizations.of(context).catalogSample),
  ),
);

final appPressableStory = WidgetStory(
  type: AppPressable,
  family: CatalogSection.motion,
  states: [
    const StoryState('Ink', _ink),
    StoryState('Disabled', (context) => _ink(context, enabled: false)),
  ],
);
