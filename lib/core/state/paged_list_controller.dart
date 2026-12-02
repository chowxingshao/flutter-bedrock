import 'dart:async';

import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/cache_for.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The standard controller for an async, paged, filtered list
/// (docs/state-and-navigation.md).
///
/// One instance per query: declare the provider as an auto-dispose family
/// keyed by [Q], so a response for an old filter can never reach the new one.
///
/// ```dart
/// final AsyncNotifierProviderFamily<OrdersController, PagedList<Order>, OrdersQuery>
/// ordersListProvider = AsyncNotifierProvider.autoDispose
///     .family<OrdersController, PagedList<Order>, OrdersQuery>(
///       OrdersController.new,
///       retry: (_, _) => null, // RetryInterceptor already retries requests
///     );
///
/// class OrdersController extends PagedListController<Order, OrdersQuery> {
///   OrdersController(super.query);
///   @override
///   FutureResult<PageSlice<Order>> fetchPage(OrdersQuery query, int page, int pageSize) =>
///       ref.read(ordersRepositoryProvider).list(query, page: page, pageSize: pageSize);
///   @override
///   Object idOf(Order item) => item.id;
/// }
/// ```
///
/// [Q] must implement `==` and `hashCode`.
abstract class PagedListController<T, Q> extends AsyncNotifier<PagedList<T>> {
  PagedListController(this.query);

  final Q query;

  int get pageSize => 20;

  /// How long an unwatched query stays cached.
  Duration get cacheDuration => const Duration(seconds: 30);

  FutureResult<PageSlice<T>> fetchPage(Q query, int page, int pageSize);

  /// Identity used to drop rows that shift between pages.
  Object idOf(T item);

  @override
  Future<PagedList<T>> build() async {
    cacheFor(ref, cacheDuration);
    ref.listen<AsyncValue<bool>>(onlineStatusProvider, (previous, next) {
      final reconnected = previous?.value == false && next.value == true;
      if (reconnected && state.hasError && !state.isLoading) {
        unawaited(refresh());
      }
    });
    final result = await fetchPage(query, 1, pageSize);
    return switch (result) {
      Success(:final value) => PagedList(
        items: _unique(value.items),
        total: value.total,
        page: 1,
      ),
      Failure(:final error) => throw error,
    };
  }

  /// Fetches and appends the next page. Does nothing while the list is
  /// loading, shows an error, or has every row loaded. A failure keeps the
  /// rows and sets [PagedList.loadMoreError]; calling again retries the same
  /// page.
  Future<void> loadMore() async {
    final current = state.value;
    // An AsyncError keeps the previous value, so check hasError explicitly.
    if (current == null ||
        state.isLoading ||
        state.hasError ||
        current.isLoadingMore ||
        !current.hasMore) {
      return;
    }
    final loading = PagedList<T>(
      items: current.items,
      total: current.total,
      page: current.page,
      isLoadingMore: true,
    );
    state = AsyncData(loading);
    final result = await fetchPage(query, current.page + 1, pageSize);
    // A refresh or rebuild during the fetch replaced the state: drop the page.
    // A failed refresh keeps `loading` as its previous value, hence hasError.
    if (!ref.mounted ||
        state.isLoading ||
        state.hasError ||
        !identical(state.value, loading)) {
      return;
    }
    state = AsyncData(switch (result) {
      Success(:final value) => PagedList(
        items: _unique([...current.items, ...value.items]),
        total: value.total,
        page: current.page + 1,
      ),
      Failure(:final error) => PagedList(
        items: current.items,
        total: current.total,
        page: current.page,
        loadMoreError: error,
      ),
    });
  }

  /// Reloads from the first page. A failure is shown through the provider's
  /// error state, so it is not rethrown to pull-to-refresh or retry buttons.
  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } on AppException {
      // Already surfaced as the provider's AsyncError.
    }
  }

  List<T> _unique(Iterable<T> items) {
    final seen = <Object>{};
    return [
      for (final item in items)
        if (seen.add(idOf(item))) item,
    ];
  }
}
