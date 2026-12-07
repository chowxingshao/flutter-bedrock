import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_table/app_table.dart';

final appPaginatedTableStory = WidgetStory(
  type: AppPaginatedTable,
  family: CatalogSection.lists,
  states: [
    StoryState('Default', (context) => const _PaginatedTableDemo()),
  ],
);

class _PaginatedTableDemo extends StatefulWidget {
  const _PaginatedTableDemo();

  @override
  State<_PaginatedTableDemo> createState() => _PaginatedTableDemoState();
}

class _PaginatedTableDemoState extends State<_PaginatedTableDemo> {
  final _rows = _DemoRows();

  @override
  void dispose() {
    _rows.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    _rows.label = l.catalogSample;
    return AppPaginatedTable(
      columns: [DataColumn(label: Text(l.itemsName))],
      source: _rows,
    );
  }
}

class _DemoRows extends DataTableSource {
  String label = '';

  @override
  DataRow? getRow(int index) => index >= rowCount
      ? null
      : DataRow.byIndex(
          index: index,
          cells: [DataCell(Text('$label ${index + 1}'))],
        );

  @override
  int get rowCount => 12;

  @override
  bool get isRowCountApproximate => false;

  @override
  int get selectedRowCount => 0;
}
