import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_search/app_search_bar.dart';

final appSearchBarStory = WidgetStory(
  type: AppSearchBar,
  family: CatalogSection.inputs,
  states: [
    StoryState(
      'Default',
      (context) => AppSearchBar(
        hintText: AppLocalizations.of(context).itemsSearch,
        onChanged: (_) {},
      ),
    ),
  ],
);
