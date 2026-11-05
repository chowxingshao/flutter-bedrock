import 'dart:async';

import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class PendingRepository implements ItemRepository {
  final requests = <Completer<Result<ItemPage>>>[];
  final queries = <ItemQuery>[];
  @override
  FutureResult<ItemPage> list(ItemQuery query) {
    queries.add(query);
    final c = Completer<Result<ItemPage>>();
    requests.add(c);
    return c.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('failed pagination retries the same page', () async {
    final repo = PendingRepository();
    final container = ProviderContainer(
      overrides: [itemsRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    container.read(itemsControllerProvider);
    await Future<void>.delayed(Duration.zero);
    repo.requests[0].complete(
      const Success(ItemPage(items: [], total: 60, page: 1, pageSize: 20)),
    );
    await Future<void>.delayed(Duration.zero);
    final controller = container.read(itemsControllerProvider.notifier);
    final next = controller.loadNextPage();
    repo.requests[1].complete(const Failure(UnknownException('failure')));
    await next;
    final retry = controller.loadNextPage();
    expect(repo.queries[2].page, 2);
    repo.requests[2].complete(
      const Success(ItemPage(items: [], total: 60, page: 2, pageSize: 20)),
    );
    await retry;
  });

  test('older search response cannot overwrite newer query', () async {
    final repo = PendingRepository();
    final container = ProviderContainer(
      overrides: [itemsRepositoryProvider.overrideWithValue(repo)],
    );
    addTearDown(container.dispose);
    container.read(itemsControllerProvider);
    await Future<void>.delayed(Duration.zero);
    final controller = container.read(itemsControllerProvider.notifier);
    final newest = controller.setQuery(search: 'latest');
    repo.requests[1].complete(
      const Success(ItemPage(items: [], total: 9, page: 1, pageSize: 20)),
    );
    await newest;
    repo.requests[0].complete(
      const Success(ItemPage(items: [], total: 1, page: 1, pageSize: 20)),
    );
    await Future<void>.delayed(Duration.zero);
    expect(container.read(itemsControllerProvider).total, 9);
    expect(container.read(itemsControllerProvider).query.search, 'latest');
  });
}
