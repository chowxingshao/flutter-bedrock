import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_bedrock/app/database/app_database.steps.dart';
import 'package:flutter_bedrock/app/database/cache_entries.dart';
import 'package:flutter_bedrock/features/items/data/local/item_tables.dart';
import 'package:flutter_bedrock/features/items/data/local/items_dao.dart';

part 'app_database.g.dart';

/// The app's SQLite database (Drift). Features own their tables and DAOs
/// (`lib/features/<name>/data/local/`); this class lists them.
///
/// Lifecycle: `composeDatabase` opens it only when ENABLE_DATABASE is on,
/// wipes it when a session ends (sign-out or expiry), and GetIt closes it in
/// `disposeDependencies`. See docs/local-persistence.md.
///
/// `tool/generate.dart feature --cached|--local` inserts its tables, DAO and
/// migration step directly above the `bedrock:anchor` lines below; keep them
/// (docs/generators.md).
@DriftDatabase(
  tables: [
    CacheEntries,
    ItemRecords,
    ItemLists,
    ItemListEntries,
    // bedrock:anchor database-tables
  ],
  daos: [
    ItemsDao,
    // bedrock:anchor database-daos
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: stepByStep(
      from1To2: (m, schema) async {
        await m.createTable(schema.itemRecords);
        await m.createTable(schema.itemLists);
        await m.createTable(schema.itemListEntries);
      },
      // bedrock:anchor migration-steps
    ),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// Tables [wipeUserData] keeps. Empty: every table holds user data.
  static const Set<String> keptOnWipe = {};

  /// Deletes every row of every table not in [keptOnWipe], in one
  /// transaction (children before parents).
  Future<void> wipeUserData() => transaction(() async {
    for (final table in allTables.toList().reversed) {
      if (keptOnWipe.contains(table.actualTableName)) continue;
      await delete(table).go();
    }
  });

  /// Upserts a cache entry.
  Future<void> putCache(String key, String value) async {
    await into(cacheEntries).insertOnConflictUpdate(
      CacheEntriesCompanion.insert(
        key: key,
        value: value,
        updatedAt: DateTime.now(),
      ),
    );
  }

  /// Reads a cache entry, or `null` if absent.
  Future<CacheEntry?> readCache(String key) {
    return (select(
      cacheEntries,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
  }

  /// Removes a single cache entry.
  Future<void> deleteCache(String key) async {
    await (delete(cacheEntries)..where((t) => t.key.equals(key))).go();
  }

  /// Clears the generic cache table.
  Future<void> clearCache() => delete(cacheEntries).go();

  static QueryExecutor _openConnection() => driftDatabase(name: 'app_cache');
}
