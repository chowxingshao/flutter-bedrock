import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_tabs/app_tabs.dart';

final appTabsStory = WidgetStory(
  type: AppTabs,
  family: CatalogSection.navigation,
  states: [
    StoryState('Default', (context) {
      final l = AppLocalizations.of(context);
      return SizedBox(
        height:
            160, // token-ok: fixed demo viewport height for the tabs, not spacing
        child: AppTabs(
          tabs: [
            AppTab(label: l.itemsTitle, child: Text(l.itemsDescription)),
            AppTab(label: l.settingsTitle, child: Text(l.catalogSample)),
          ],
        ),
      );
    }),
  ],
);
