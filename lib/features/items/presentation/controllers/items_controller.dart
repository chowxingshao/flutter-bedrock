import 'dart:async';

import 'package:flutter_bedrock/app/database/database_providers.dart';
import 'package:flutter_bedrock/app/router/app_router.dart'
    show authEnabledProvider;
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/state/paged_list_controller.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/core/storage/freshness.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/data/cached_item_repository.dart';
import 'package:flutter_bedrock/features/items/data/item_repository_impl.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show AsyncNotifierProviderFamily, StreamProviderFamily;

/// How long cached Items stay usable: shown without a request for a minute,
/// shown and refreshed for a week, ignored after that.
final itemsFreshnessProvider = Provider<FreshnessPolicy>(
  (ref) => FreshnessPolicy(
    maxAge: const Duration(minutes: 1),
    maxStale: const Duration(days: 7),
  ),
);

/// The API, behind the local cache when ENABLE_DATABASE is on.
final itemsRepositoryProvider = Provider<ItemRepository>((ref) {
  final remote = ItemRepositoryImpl(ref.watch(baseApiProvider));
  final database = ref.watch(appDatabaseProvider);
  if (database == null) return remote;
  final session = ref.watch(authEnabledProvider)
      ? ref.watch(sessionManagerProvider)
      : null;
  return CachedItemRepository(
    remote: remote,
    dao: database.itemsDao,
    freshness: ref.watch(itemsFreshnessProvider),
    generation: () => session?.generation ?? 0,
    logger: ref.watch(loggerProvider),
  );
});

/// One Items list per [ItemQuery]. Invalidate the whole family after a write:
/// `ref.invalidate(itemsListProvider)`.
final AsyncNotifierProviderFamily<ItemsController, PagedList<Item>, ItemQuery>
itemsListProvider = AsyncNotifierProvider.autoDispose
    .family<ItemsController, PagedList<Item>, ItemQuery>(
      ItemsController.new,
      // RetryInterceptor already retries the request; the screen offers retry.
      retry: (_, _) => null,
    );

class ItemsController extends PagedListController<Item, ItemQuery> {
  ItemsController(super.query);

  @override
  FutureResult<PageSlice<Item>> fetchPage(
    ItemQuery query,
    int page,
    int pageSize,
  ) => ref
      .read(itemsRepositoryProvider)
      .list(query, page: page, pageSize: pageSize);

  @override
  Object idOf(Item item) => item.id;

  @override
  FutureOr<CachedPage<Item>?> readCachedFirstPage(ItemQuery query) {
    final repository = ref.read(itemsRepositoryProvider);
    return repository is CachedItemRepository
        ? repository.readCachedFirstPage(query)
        : null;
  }

  @override
  Freshness freshnessOf(CachedPage<Item> page) {
    final repository = ref.read(itemsRepositoryProvider);
    return repository is CachedItemRepository
        ? repository.freshness.of(page.cachedAt)
        : Freshness.stale;
  }
}

/// One item, shared by the detail and edit screens. With the database on it
/// follows the stored row ([CachedItemRepository.watch]); otherwise it is one
/// network fetch. `cachedAt`/`revalidateError` drive the saved-data banner.
final StreamProviderFamily<Cached<Item>, String> itemProvider = StreamProvider
    .autoDispose
    .family<Cached<Item>, String>((ref, id) {
      final repository = ref.watch(itemsRepositoryProvider);
      if (repository is CachedItemRepository) return repository.watch(id);
      return Stream.fromFuture(
        repository
            .get(id)
            .then(
              (result) => switch (result) {
                Success(:final value) => Cached(value),
                Failure(:final error) => throw error,
              },
            ),
      );
    }, retry: (_, _) => null);
