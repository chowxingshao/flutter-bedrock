import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_expansion_tile/app_expansion_tile.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';

final appExpansionTileStory = WidgetStory(
  type: AppExpansionTile,
  family: CatalogSection.surfaces,
  states: [
    StoryState('Collapsed', (context) {
      final l = AppLocalizations.of(context);
      return AppExpansionTile(
        title: l.catalogSample,
        children: [AppListTile(title: l.itemsDescription)],
      );
    }),
  ],
);
