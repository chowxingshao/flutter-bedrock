import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_avatar/app_avatar.dart';

final appAvatarStory = WidgetStory(
  type: AppAvatar,
  family: CatalogSection.surfaces,
  states: [
    StoryState(
      'Default',
      (context) => AppAvatar(name: AppLocalizations.of(context).catalogSample),
    ),
  ],
);
