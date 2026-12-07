import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_state_view.dart';

final appEmptyStateStory = WidgetStory(
  type: AppEmptyState,
  family: CatalogSection.feedback,
  covers: const [AppStateView],
  states: [
    StoryState(
      'Default',
      (context) =>
          AppEmptyState(title: AppLocalizations.of(context).itemsEmpty),
    ),
  ],
);
