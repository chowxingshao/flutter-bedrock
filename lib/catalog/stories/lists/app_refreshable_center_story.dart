import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_refreshable_center.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';

final appRefreshableCenterStory = WidgetStory(
  type: AppRefreshableCenter,
  family: CatalogSection.lists,
  states: [
    StoryState(
      'Default',
      (context) => SizedBox(
        height: 200, // token-ok: bounded height for a centred refresh demo
        child: AppRefreshableCenter(
          onRefresh: () async {},
          child: AppEmptyState(title: AppLocalizations.of(context).itemsEmpty),
        ),
      ),
    ),
  ],
);
