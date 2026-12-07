import 'package:drift/drift.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/core/storage/read_cache.dart';
import 'package:flutter_bedrock/features/items/data/local/item_tables.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';

part 'items_dao.g.dart';

/// Local storage for Items: the first page of each list query and every item
/// the app fetched (docs/local-persistence.md).
@DriftAccessor(tables: [ItemRecords, ItemLists, ItemListEntries])
class ItemsDao extends DatabaseAccessor<AppDatabase>
    with _$ItemsDaoMixin
    implements ReadCacheStore<Item> {
  ItemsDao(super.attachedDatabase);

  /// Cached list queries kept; the oldest is dropped beyond this.
  static const maxQueries = 20;

  /// Item rows no list uses are pruned after this.
  static const keepFor = Duration(days: 7);

  /// Stores [slice] as the first page of [queryKey], replacing any earlier
  /// one, then drops the oldest queries beyond [maxQueries] and prunes rows
  /// older than [keepFor] that no list uses.
  @override
  Future<void> saveFirstPage(
    String queryKey,
    PageSlice<Item> slice,
    DateTime now,
  ) => transaction(() async {
    for (final item in slice.items) {
      await into(itemRecords).insertOnConflictUpdate(_record(item, now));
    }
    await into(itemLists).insertOnConflictUpdate(
      ItemListsCompanion.insert(
        queryKey: queryKey,
        total: slice.total,
        cachedAt: now,
      ),
    );
    await (delete(
      itemListEntries,
    )..where((e) => e.queryKey.equals(queryKey))).go();
    await batch(
      (b) => b.insertAll(itemListEntries, [
        for (final (position, item) in slice.items.indexed)
          ItemListEntriesCompanion.insert(
            queryKey: queryKey,
            position: position,
            itemId: item.id,
          ),
      ]),
    );
    await _evict(now);
  });

  @override
  Future<CachedPage<Item>?> readFirstPage(String queryKey) async {
    final list = await (select(
      itemLists,
    )..where((l) => l.queryKey.equals(queryKey))).getSingleOrNull();
    if (list == null) return null;
    final query =
        select(itemListEntries).join([
            innerJoin(
              itemRecords,
              itemRecords.id.equalsExp(itemListEntries.itemId),
            ),
          ])
          ..where(itemListEntries.queryKey.equals(queryKey))
          ..orderBy([OrderingTerm.asc(itemListEntries.position)]);
    final rows = await query.get();
    return CachedPage(
      items: [for (final row in rows) _item(row.readTable(itemRecords))],
      total: list.total,
      cachedAt: list.cachedAt,
    );
  }

  @override
  Future<StoredRow<Item>?> readRow(String id) =>
      _byId(id).getSingleOrNull().then(_stored);

  /// Emits the row now and after every change to it (`null` when absent).
  @override
  Stream<StoredRow<Item>?> watchRow(String id) =>
      _byId(id).watchSingleOrNull().map(_stored);

  @override
  Future<void> saveRow(Item value, DateTime now) async {
    await into(itemRecords).insertOnConflictUpdate(_record(value, now));
  }

  /// Deletes the row; its places on cached pages go with it.
  @override
  Future<void> deleteRow(String id) async {
    await (delete(itemRecords)..where((r) => r.id.equals(id))).go();
  }

  /// Forgets every cached page (positions and totals changed); rows stay.
  @override
  Future<void> clearListOrders() async {
    await delete(itemLists).go();
  }

  SimpleSelectStatement<$ItemRecordsTable, ItemRecord> _byId(String id) =>
      select(itemRecords)..where((r) => r.id.equals(id));

  Future<void> _evict(DateTime now) async {
    final keys =
        await (select(itemLists)
              ..orderBy([(l) => OrderingTerm.desc(l.cachedAt)]))
            .map((l) => l.queryKey)
            .get();
    if (keys.length > maxQueries) {
      await (delete(
        itemLists,
      )..where((l) => l.queryKey.isIn(keys.skip(maxQueries)))).go();
    }
    final used = selectOnly(itemListEntries)
      ..addColumns([itemListEntries.itemId]);
    await (delete(itemRecords)..where(
          (r) =>
              r.cachedAt.isSmallerThanValue(now.subtract(keepFor)) &
              r.id.isNotInQuery(used),
        ))
        .go();
  }

  static StoredRow<Item>? _stored(ItemRecord? row) =>
      row == null ? null : (value: _item(row), cachedAt: row.cachedAt);

  static Item _item(ItemRecord row) => Item(
    id: row.id,
    name: row.name,
    description: row.description,
    status: row.status,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );

  static ItemRecordsCompanion _record(Item item, DateTime now) =>
      ItemRecordsCompanion.insert(
        id: item.id,
        name: item.name,
        description: item.description,
        status: item.status,
        createdAt: item.createdAt,
        updatedAt: item.updatedAt,
        cachedAt: now,
      );
}
