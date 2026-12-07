import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_list_view.dart';

final appListViewStory = WidgetStory(
  type: AppListView,
  family: CatalogSection.lists,
  states: [
    StoryState('Default', (context) {
      final l = AppLocalizations.of(context);
      return SizedBox(
        height: 200, // token-ok: bounded height for a scrolling list demo
        child: AppListView(
          children: [
            for (var i = 1; i <= 4; i++)
              AppListTile(title: '${l.catalogSample} $i'),
          ],
        ),
      );
    }),
    StoryState('Separated', (context) {
      final l = AppLocalizations.of(context);
      return SizedBox(
        height: 200, // token-ok: bounded height for a scrolling list demo
        child: AppListView.separated(
          itemCount: 4,
          itemBuilder: (context, i) =>
              AppListTile(title: '${l.catalogSample} ${i + 1}'),
        ),
      );
    }),
  ],
);
