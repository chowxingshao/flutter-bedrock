import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_navigation/app_navigation.dart';

final appNavigationDrawerStory = WidgetStory(
  type: AppNavigationDrawer,
  family: CatalogSection.navigation,
  states: [
    StoryState('Default', (context) {
      var selected = 0;
      return StatefulBuilder(
        builder: (context, setState) {
          final l = AppLocalizations.of(context);
          return SizedBox(
            height:
                240, // token-ok: fixed demo viewport height for the navigation drawer, not spacing
            child: AppNavigationDrawer(
              selectedIndex: selected,
              onSelected: (value) => setState(() => selected = value),
              destinations: [
                AppNavigationDestination(
                  icon: const AppIcon(AppIcons.home),
                  label: l.itemsTitle,
                ),
                AppNavigationDestination(
                  icon: const AppIcon(AppIcons.settings),
                  label: l.settingsTitle,
                ),
              ],
            ),
          );
        },
      );
    }),
  ],
);
