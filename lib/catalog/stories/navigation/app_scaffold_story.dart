import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_search/app_search_app_bar_bottom.dart';
import 'package:flutter_bedrock/shared/widgets/app_search/app_search_bar.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';

final appScaffoldStory = WidgetStory(
  type: AppScaffold,
  family: CatalogSection.navigation,
  covers: const [AppSearchAppBarBottom],
  states: [
    StoryState('Default', (context) {
      final l = AppLocalizations.of(context);
      return SizedBox(
        height:
            320, // token-ok: fixed demo viewport height for the scaffold, not spacing
        child: AppScaffold(
          title: l.catalogSample,
          body: Text(l.itemsDescription),
        ),
      );
    }),
    StoryState('With search', (context) {
      final l = AppLocalizations.of(context);
      return SizedBox(
        height:
            320, // token-ok: fixed demo viewport height for the scaffold, not spacing
        child: AppScaffold(
          title: l.catalogSample,
          appBarBottom: AppSearchAppBarBottom(
            child: AppSearchBar(hintText: l.itemsSearch, onChanged: (_) {}),
          ),
          body: Text(l.itemsDescription),
        ),
      );
    }),
  ],
);
