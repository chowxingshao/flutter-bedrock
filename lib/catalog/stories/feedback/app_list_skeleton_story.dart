import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_skeletonizer_scope.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/skeleton.dart';
import 'package:skeletonizer/skeletonizer.dart';

final appListSkeletonStory = WidgetStory(
  type: AppListSkeleton,
  family: CatalogSection.feedback,
  covers: const [AppSkeletonizerScope],
  states: [
    StoryState(
      'Default',
      (context) =>
          const AppSkeletonizerScope(child: AppListSkeleton(itemCount: 3)),
    ),
    StoryState('Skeleton tile', (context) {
      final l = AppLocalizations.of(context);
      return AppSkeletonizerScope(
        child: Skeletonizer(
          child: AppListTile(
            title: l.catalogSample,
            subtitle: l.itemsDescription,
          ),
        ),
      );
    }),
  ],
);
