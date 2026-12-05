import 'package:flutter_bedrock/core/error/app_exception.dart';

/// The first page of a list as a local cache stored it.
class CachedPage<T> {
  const CachedPage({
    required this.items,
    required this.total,
    required this.cachedAt,
  });

  final List<T> items;
  final int total;
  final DateTime cachedAt;
}

/// One value that may come from a local cache.
class Cached<T> {
  const Cached(this.value, {this.cachedAt, this.revalidateError});

  final T value;

  /// When the value was stored; `null` when it came straight from the network.
  final DateTime? cachedAt;

  /// Why fetching a newer value failed; the cached [value] is still shown.
  final AppException? revalidateError;
}
