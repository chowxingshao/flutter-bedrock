import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_bottom_navigation_bar/app_bottom_navigation_bar.dart';

Widget _interactive({int? badgeCount}) {
  var selected = 0;
  return StatefulBuilder(
    builder: (context, setState) {
      final l = AppLocalizations.of(context);
      return AppBottomNavigationBar(
        currentIndex: selected,
        onSelect: (value) => setState(() => selected = value),
        items: [
          AppBottomNavItem(
            icon: AppIcons.home,
            label: l.itemsTitle,
            badgeCount: badgeCount,
          ),
          AppBottomNavItem(icon: AppIcons.settings, label: l.settingsTitle),
        ],
      );
    },
  );
}

final appBottomNavigationBarStory = WidgetStory(
  type: AppBottomNavigationBar,
  family: CatalogSection.navigation,
  states: [
    StoryState('Default', (context) => _interactive()),
    StoryState('With badge', (context) => _interactive(badgeCount: 3)),
  ],
);
