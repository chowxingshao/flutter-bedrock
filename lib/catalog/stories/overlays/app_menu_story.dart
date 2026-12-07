import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_menu/app_menu.dart';

final appMenuStory = WidgetStory(
  type: AppMenu,
  family: CatalogSection.overlays,
  states: [
    StoryState('Default', (context) {
      final sample = AppLocalizations.of(context).catalogSample;
      return AppMenu(
        items: [
          AppMenuItem(icon: AppIcons.info, label: sample, onPressed: () {}),
        ],
        builder: (context, toggle) =>
            AppButton(label: sample, onPressed: toggle),
      );
    }),
  ],
);
