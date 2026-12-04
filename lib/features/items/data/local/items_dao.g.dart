// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'items_dao.dart';

// ignore_for_file: type=lint
mixin _$ItemsDaoMixin on DatabaseAccessor<AppDatabase> {
  $ItemRecordsTable get itemRecords => attachedDatabase.itemRecords;
  $ItemListsTable get itemLists => attachedDatabase.itemLists;
  $ItemListEntriesTable get itemListEntries => attachedDatabase.itemListEntries;
  ItemsDaoManager get managers => ItemsDaoManager(this);
}

class ItemsDaoManager {
  final _$ItemsDaoMixin _db;
  ItemsDaoManager(this._db);
  $$ItemRecordsTableTableManager get itemRecords =>
      $$ItemRecordsTableTableManager(_db.attachedDatabase, _db.itemRecords);
  $$ItemListsTableTableManager get itemLists =>
      $$ItemListsTableTableManager(_db.attachedDatabase, _db.itemLists);
  $$ItemListEntriesTableTableManager get itemListEntries =>
      $$ItemListEntriesTableTableManager(
        _db.attachedDatabase,
        _db.itemListEntries,
      );
}
