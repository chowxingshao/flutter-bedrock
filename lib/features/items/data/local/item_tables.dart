import 'package:drift/drift.dart';

/// One row per item the app has fetched.
class ItemRecords extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get description => text()();
  TextColumn get status => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  /// When this row was written, for freshness and pruning.
  DateTimeColumn get cachedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// One row per cached list query (its first page), so an empty result is
/// cached too.
class ItemLists extends Table {
  TextColumn get queryKey => text()();
  IntColumn get total => integer()();
  DateTimeColumn get cachedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {queryKey};
}

/// The order of the items on a cached first page.
class ItemListEntries extends Table {
  TextColumn get queryKey => text().references(
    ItemLists,
    #queryKey,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get position => integer()();
  TextColumn get itemId => text().references(
    ItemRecords,
    #id,
    onDelete: KeyAction.cascade,
  )();

  @override
  Set<Column<Object>> get primaryKey => {queryKey, position};
}
