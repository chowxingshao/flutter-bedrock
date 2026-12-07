import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';

final appCardStory = WidgetStory(
  type: AppCard,
  family: CatalogSection.surfaces,
  covers: const [AppCardLeading],
  states: [
    StoryState('Variants', (context) {
      final l = AppLocalizations.of(context);
      return storyColumn([
        for (final variant in AppCardVariant.values)
          AppCard(
            variant: variant,
            child: AppListTile(
              title: l.catalogSample,
              subtitle: l.itemsDescription,
            ),
          ),
      ]);
    }),
    StoryState('With leading', (context) {
      final l = AppLocalizations.of(context);
      return AppCard(
        child: Row(
          children: [
            const AppCardLeading(AppIcons.chat),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: AppListTile(
                title: l.catalogSample,
                subtitle: l.itemsDescription,
              ),
            ),
          ],
        ),
      );
    }),
    StoryState('Tappable', (context) {
      final l = AppLocalizations.of(context);
      return AppCard(
        onTap: () {},
        child: AppListTile(
          title: l.catalogSample,
          subtitle: l.itemsDescription,
        ),
      );
    }),
  ],
);
