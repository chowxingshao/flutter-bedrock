import 'package:flutter_bedrock/core/error/app_exception.dart';

/// One page of a list as a repository returns it.
class PageSlice<T> {
  const PageSlice({required this.items, required this.total});

  final List<T> items;

  /// Rows matching the query across all pages.
  final int total;
}

/// State of a paged list held by a `PagedListController`.
class PagedList<T> {
  const PagedList({
    required this.items,
    required this.total,
    required this.page,
    this.isLoadingMore = false,
    this.loadMoreError,
  });

  /// Rows loaded so far, without duplicates, in server order.
  final List<T> items;

  final int total;

  /// The last page loaded (1-based).
  final int page;

  /// A next page is being fetched.
  final bool isLoadingMore;

  /// Why the last `loadMore` failed; the loaded rows stay visible. Cleared by
  /// the next `loadMore`.
  final AppException? loadMoreError;

  bool get hasMore => items.length < total;
}
