import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// A generic key/value cache table backed by SQLite.
///
/// This exists to demonstrate the relational-cache pattern: feature
/// repositories can cache JSON payloads (keyed by, say, an endpoint + params)
/// for offline-first reads. Real features should add their own strongly-typed
/// tables alongside this one and bump [AppDatabase.schemaVersion] with a
/// migration.
class CacheEntries extends Table {
  /// Logical cache key (e.g. `profile`, `attendance:2026-06`).
  TextColumn get key => text()();

  /// Raw cached payload, typically JSON-encoded.
  TextColumn get value => text()();

  /// When this entry was last written — used for TTL/staleness checks.
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// The app's SQLite database (Drift). Registered as a singleton in the
/// injector and disposed on logout/app shutdown.
@DriftDatabase(tables: [CacheEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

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

  /// Clears all cached data (e.g. on logout).
  Future<void> clearCache() => delete(cacheEntries).go();

  static QueryExecutor _openConnection() => driftDatabase(name: 'app_cache');
}
