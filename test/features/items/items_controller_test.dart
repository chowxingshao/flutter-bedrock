import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Item _item(String id) => Item(
  id: id,
  name: 'Item $id',
  description: '',
  status: 'active',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

class _RecordingRepository implements ItemRepository {
  final calls = <(ItemQuery, int, int)>[];

  @override
  FutureResult<PageSlice<Item>> list(
    ItemQuery query, {
    required int page,
    required int pageSize,
  }) async {
    calls.add((query, page, pageSize));
    return Success(PageSlice(items: [_item('$page')], total: 2));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('each query is its own list, paged through the repository', () async {
    final repo = _RecordingRepository();
    final container = ProviderContainer(
      overrides: [
        itemsRepositoryProvider.overrideWithValue(repo),
        onlineStatusProvider.overrideWith((ref) => const Stream<bool>.empty()),
      ],
    );
    addTearDown(container.dispose);
    const active = ItemQuery(status: 'active');
    container.listen(itemsListProvider(active), (_, _) {});
    await container.read(itemsListProvider(active).future);
    await container.read(itemsListProvider(active).notifier).loadMore();

    expect(repo.calls, [(active, 1, 20), (active, 2, 20)]);
    expect(
      container.read(itemsListProvider(active)).value!.items.map((i) => i.id),
      ['1', '2'],
    );
    expect(container.exists(itemsListProvider(const ItemQuery())), isFalse);
  });
}
