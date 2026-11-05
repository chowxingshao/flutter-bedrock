import 'dart:async';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/features/items/data/item_repository_impl.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final itemsRepositoryProvider = Provider<ItemRepository>(
  (ref) => ItemRepositoryImpl(ref.watch(baseApiProvider)),
);
final itemsControllerProvider = NotifierProvider<ItemsController, ItemsState>(
  ItemsController.new,
);

class ItemsState {
  const ItemsState({
    this.items = const [],
    this.total = 0,
    this.query = const ItemQuery(),
    this.loading = false,
    this.error,
  });
  final List<Item> items;
  final int total;
  final ItemQuery query;
  final bool loading;
  final AppException? error;
}

class ItemsController extends Notifier<ItemsState> {
  int _generation = 0;
  bool _disposed = false;
  @override
  ItemsState build() {
    ref.onDispose(() {
      _disposed = true;
      _generation++;
    });
    scheduleMicrotask(refresh);
    return const ItemsState(loading: true);
  }

  Future<void> setQuery({String search = '', String? status}) =>
      _load(ItemQuery(search: search, status: status));
  Future<void> refresh() =>
      _load(ItemQuery(search: state.query.search, status: state.query.status));
  Future<void> loadNextPage() async {
    if (state.loading || state.items.length >= state.total) return;
    await _load(
      ItemQuery(
        search: state.query.search,
        status: state.query.status,
        page: state.query.page + 1,
        pageSize: state.query.pageSize,
      ),
      append: true,
    );
  }

  Future<void> _load(ItemQuery query, {bool append = false}) async {
    if (_disposed) return;
    final generation = ++_generation;
    final previousQuery = state.query;
    final previous = append ? state.items : <Item>[];
    state = ItemsState(
      items: previous,
      total: state.total,
      query: query,
      loading: true,
    );
    final result = await ref.read(itemsRepositoryProvider).list(query);
    if (_disposed || generation != _generation) return;
    switch (result) {
      case Success(:final value):
        final unique = {
          for (final item in [...previous, ...value.items]) item.id: item,
        };
        state = ItemsState(
          items: unique.values.toList(),
          total: value.total,
          query: query,
        );
      case Failure(:final error):
        state = ItemsState(
          items: previous,
          total: state.total,
          query: append ? previousQuery : query,
          error: error,
        );
    }
  }
}
