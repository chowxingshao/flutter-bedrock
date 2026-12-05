// lib/features/items/data/cached_item_repository.dart
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/core/storage/freshness.dart';
import 'package:flutter_bedrock/core/storage/read_cache.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/data/local/items_dao.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';

/// Items through [remote], keeping page 1 of each query and every fetched
/// item in the local database through [ReadCache] (docs/local-persistence.md).
/// Writes stay online; a successful one updates the rows and forgets cached
/// pages.
class CachedItemRepository implements ItemRepository {
  CachedItemRepository({
    required this.remote,
    required this.dao,
    required this.freshness,
    required this.generation,
    this.logger,
    DateTime Function()? now,
  }) : _cache = ReadCache<Item>(
         store: dao,
         freshness: freshness,
         generation: generation,
         label: 'Items',
         logger: logger,
         now: now,
       );

  final ItemRepository remote;
  final ItemsDao dao;
  final FreshnessPolicy freshness;

  /// The session generation (`SessionManager.generation`, or a constant with
  /// auth off). A response is written only if it is unchanged, so a request
  /// from an earlier session never fills the next one's cache.
  final int Function() generation;

  final AppLogger? logger;
  final ReadCache<Item> _cache;

  /// The query's URL parameters sorted by key, e.g. `q=lamp&status=active`.
  static String cacheKey(ItemQuery query) =>
      ReadCache.keyOf(ItemQuery.codec.encode(query));

  /// A failing read is logged and returns null, so it never fails the list.
  Future<CachedPage<Item>?> readCachedFirstPage(ItemQuery query) =>
      _cache.readFirstPage(cacheKey(query));

  @override
  FutureResult<PageSlice<Item>> list(
    ItemQuery query, {
    required int page,
    required int pageSize,
  }) => _cache.list(
    cacheKey(query),
    page: page,
    fetch: () => remote.list(query, page: page, pageSize: pageSize),
  );

  @override
  FutureResult<Item> get(String id) =>
      _cache.get(id, fetch: () => remote.get(id));

  @override
  FutureResult<Item> create(ItemDraft draft) =>
      _cache.saved(() => remote.create(draft));

  @override
  FutureResult<Item> update(String id, ItemDraft draft) =>
      _cache.saved(() => remote.update(id, draft));

  @override
  FutureResult<void> delete(String id) =>
      _cache.deleted(id, () => remote.delete(id));

  /// The item from the database, fetched again unless fresh
  /// ([ReadCache.watch]).
  Stream<Cached<Item>> watch(String id) =>
      _cache.watch(id, fetch: () => remote.get(id));
}
