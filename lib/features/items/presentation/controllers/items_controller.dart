import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/state/paged_list_controller.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/data/item_repository_impl.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show AsyncNotifierProviderFamily, FutureProviderFamily;

final itemsRepositoryProvider = Provider<ItemRepository>(
  (ref) => ItemRepositoryImpl(ref.watch(baseApiProvider)),
);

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
}

/// One item, shared by the detail and edit screens.
final FutureProviderFamily<Item, String> itemProvider = FutureProvider
    .autoDispose
    .family<Item, String>((ref, id) async {
      final result = await ref.watch(itemsRepositoryProvider).get(id);
      return switch (result) {
        Success(:final value) => value,
        Failure(:final error) => throw error,
      };
    }, retry: (_, _) => null);
