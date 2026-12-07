import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_app_bar/app_app_bar.dart';

final appAppBarStory = WidgetStory(
  type: AppAppBar,
  family: CatalogSection.navigation,
  states: [
    StoryState(
      'Title',
      (context) => AppAppBar(
        title: AppLocalizations.of(context).catalogSample,
        automaticallyImplyLeading: false,
      ),
    ),
    StoryState('With subtitle', (context) {
      final l = AppLocalizations.of(context);
      return AppAppBar(
        title: l.catalogSample,
        subtitle: l.itemsDescription,
        automaticallyImplyLeading: false,
      );
    }, golden: true),
    StoryState(
      'With actions',
      (context) => AppAppBar(
        title: AppLocalizations.of(context).catalogSample,
        automaticallyImplyLeading: false,
        actions: [AppBarAction(icon: AppIcons.settings, onPressed: () {})],
      ),
    ),
  ],
);
