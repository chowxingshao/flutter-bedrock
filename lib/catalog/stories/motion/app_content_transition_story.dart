import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_content_transition.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_skeletonizer_scope.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/skeleton.dart';

final appContentTransitionStory = WidgetStory(
  type: AppContentTransition,
  family: CatalogSection.motion,
  states: [
    StoryState('Toggle', (context) {
      var loading = false;
      return StatefulBuilder(
        builder: (context, setState) {
          final l = AppLocalizations.of(context);
          return AppSkeletonizerScope(
            child: storyColumn([
              AppButton(
                label: l.catalogLoading,
                onPressed: () => setState(() => loading = !loading),
              ),
              AppContentTransition(
                child: loading
                    ? const AppListSkeleton(itemCount: 1)
                    : AppListTile(title: l.catalogSample),
              ),
            ]),
          );
        },
      );
    }),
  ],
);
