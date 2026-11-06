import 'package:flutter/material.dart';

/// Native data table with horizontal overflow handled centrally.
class AppTable extends StatelessWidget {
  const AppTable({
    required this.columns,
    required this.rows,
    this.sortColumnIndex,
    this.sortAscending = true,
    this.onSelectAll,
    super.key,
  });
  final List<DataColumn> columns;
  final List<DataRow> rows;
  final int? sortColumnIndex;
  final bool sortAscending;
  final ValueChanged<bool?>? onSelectAll;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: DataTable(
      columns: columns,
      rows: rows,
      sortColumnIndex: sortColumnIndex,
      sortAscending: sortAscending,
      onSelectAll: onSelectAll,
    ),
  );
}

/// Consumer owns and disposes the native DataTableSource.
class AppPaginatedTable extends StatelessWidget {
  const AppPaginatedTable({
    required this.columns,
    required this.source,
    this.header,
    this.rowsPerPage = 10,
    this.availableRowsPerPage = const [10, 20, 50],
    this.onRowsPerPageChanged,
    this.onPageChanged,
    this.sortColumnIndex,
    this.sortAscending = true,
    super.key,
  });
  final List<DataColumn> columns;
  final DataTableSource source;
  final Widget? header;
  final int rowsPerPage;
  final List<int> availableRowsPerPage;
  final ValueChanged<int?>? onRowsPerPageChanged;
  final ValueChanged<int>? onPageChanged;
  final int? sortColumnIndex;
  final bool sortAscending;
  @override
  Widget build(BuildContext context) => PaginatedDataTable(
    columns: columns,
    source: source,
    header: header,
    rowsPerPage: rowsPerPage,
    availableRowsPerPage: availableRowsPerPage,
    onRowsPerPageChanged: onRowsPerPageChanged,
    onPageChanged: onPageChanged,
    sortColumnIndex: sortColumnIndex,
    sortAscending: sortAscending,
  );
}
