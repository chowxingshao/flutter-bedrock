import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_table/app_table.dart';

final appTableStory = WidgetStory(
  type: AppTable,
  family: CatalogSection.lists,
  states: [
    StoryState('Default', (context) {
      final l = AppLocalizations.of(context);
      return AppTable(
        columns: [
          DataColumn(label: Text(l.itemsName)),
          DataColumn(label: Text(l.itemsStatus)),
        ],
        rows: [
          DataRow(
            cells: [
              DataCell(Text(l.catalogSample)),
              DataCell(Text(l.itemsActive)),
            ],
          ),
        ],
      );
    }),
  ],
);
