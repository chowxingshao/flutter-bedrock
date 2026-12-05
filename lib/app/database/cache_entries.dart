import 'package:drift/drift.dart';

/// A generic key/value cache of JSON payloads, for features that do not need
/// typed tables. Typed tables live in their feature (`data/local/`).
class CacheEntries extends Table {
  /// Logical cache key (e.g. `profile`).
  TextColumn get key => text()();

  /// Raw cached payload, typically JSON-encoded.
  TextColumn get value => text()();

  /// When this entry was last written, for freshness checks.
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
