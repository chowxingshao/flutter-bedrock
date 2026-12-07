import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_tooltip/app_tooltip.dart';

final appTooltipStory = WidgetStory(
  type: AppTooltip,
  family: CatalogSection.overlays,
  states: [
    StoryState(
      'Default',
      (context) => AppTooltip(
        message: AppLocalizations.of(context).catalogTooltip,
        child: const AppIcon(AppIcons.info),
      ),
    ),
  ],
);
