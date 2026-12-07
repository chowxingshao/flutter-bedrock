import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_error_view.dart';

final appErrorViewStory = WidgetStory(
  type: AppErrorView,
  family: CatalogSection.feedback,
  states: [
    StoryState(
      'Default',
      (context) =>
          AppErrorView(message: AppLocalizations.of(context).itemsError),
    ),
  ],
);
