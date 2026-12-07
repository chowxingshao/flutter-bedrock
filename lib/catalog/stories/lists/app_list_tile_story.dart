import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_avatar/app_avatar.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';

final appListTileStory = WidgetStory(
  type: AppListTile,
  family: CatalogSection.lists,
  states: [
    StoryState('Default', (context) {
      final l = AppLocalizations.of(context);
      return AppListTile(title: l.catalogSample, subtitle: l.itemsDescription);
    }),
    StoryState('With avatar', (context) {
      final l = AppLocalizations.of(context);
      return storyColumn([
        for (var i = 0; i < 3; i++)
          AppListTile(
            leading: AppAvatar(name: l.catalogSample),
            title: '${l.catalogSample} ${i + 1}',
            subtitle: l.itemsDescription,
          ),
      ]);
    }),
    StoryState('Tappable', (context) {
      final l = AppLocalizations.of(context);
      return AppListTile(
        title: l.catalogSample,
        subtitle: l.itemsDescription,
        onTap: () {},
      );
    }),
  ],
);
