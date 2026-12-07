import 'dart:async';

import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/core/storage/read_cache.dart';

/// A [ReadCacheStore] in memory, for tests. [failReads]/[failWrites] make
/// calls throw an error whose text holds row content, like SQLite does.
class MemoryReadCacheStore<T> implements ReadCacheStore<T> {
  MemoryReadCacheStore(this.idOf);

  final String Function(T) idOf;
  final pages = <String, CachedPage<T>>{};
  final rows = <String, StoredRow<T>>{};
  bool failReads = false;
  bool failWrites = false;
  int clearListOrdersCalls = 0;
  final _changes = StreamController<void>.broadcast();

  static const secret = 'secret-row-content';

  void _read() {
    if (failReads) throw StateError('read failed: $secret');
  }

  void _write() {
    if (failWrites) throw StateError('write failed: $secret');
  }

  @override
  Future<CachedPage<T>?> readFirstPage(String queryKey) async {
    _read();
    return pages[queryKey];
  }

  @override
  Future<void> saveFirstPage(
    String queryKey,
    PageSlice<T> slice,
    DateTime now,
  ) async {
    _write();
    for (final value in slice.items) {
      rows[idOf(value)] = (value: value, cachedAt: now);
    }
    pages[queryKey] = CachedPage(
      items: slice.items,
      total: slice.total,
      cachedAt: now,
    );
    _changes.add(null);
  }

  @override
  Future<StoredRow<T>?> readRow(String id) async {
    _read();
    return rows[id];
  }

  @override
  Stream<StoredRow<T>?> watchRow(String id) {
    late final StreamController<StoredRow<T>?> controller;
    StreamSubscription<void>? changes;
    controller = StreamController<StoredRow<T>?>(
      onListen: () {
        controller.add(rows[id]);
        changes = _changes.stream.listen((_) => controller.add(rows[id]));
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<void> saveRow(T value, DateTime now) async {
    _write();
    rows[idOf(value)] = (value: value, cachedAt: now);
    _changes.add(null);
  }

  @override
  Future<void> deleteRow(String id) async {
    _write();
    rows.remove(id);
    _changes.add(null);
  }

  @override
  Future<void> clearListOrders() async {
    _write();
    clearListOrdersCalls++;
    pages.clear();
  }

  Future<void> dispose() => _changes.close();
}
