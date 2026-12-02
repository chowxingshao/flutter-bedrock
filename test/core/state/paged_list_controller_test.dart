import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/state/paged_list_controller.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show AsyncNotifierProviderFamily;
import 'package:flutter_test/flutter_test.dart';

class _Row {
  const _Row(this.id);
  final String id;
}

/// Records each fetch; the test completes it with [succeed] or [fail].
class _Fetcher {
  final calls = <(String, int)>[];
  final _pending = <Completer<Result<PageSlice<_Row>>>>[];

  FutureResult<PageSlice<_Row>> call(String query, int page) {
    calls.add((query, page));
    final completer = Completer<Result<PageSlice<_Row>>>();
    _pending.add(completer);
    return completer.future;
  }

  void succeed(int call, List<String> ids, {required int total}) =>
      _pending[call].complete(
        Success(
          PageSlice(items: [for (final id in ids) _Row(id)], total: total),
        ),
      );

  void fail(int call) =>
      _pending[call].complete(const Failure(NetworkException('offline')));
}

final _fetcherProvider = Provider<_Fetcher>(
  (ref) => throw UnimplementedError('overridden in tests'),
);

class _Controller extends PagedListController<_Row, String> {
  _Controller(super.query);

  @override
  FutureResult<PageSlice<_Row>> fetchPage(
    String query,
    int page,
    int pageSize,
  ) => ref.read(_fetcherProvider).call(query, page);

  @override
  Object idOf(_Row item) => item.id;
}

final AsyncNotifierProviderFamily<_Controller, PagedList<_Row>, String> _rows =
    AsyncNotifierProvider.autoDispose
        .family<_Controller, PagedList<_Row>, String>(
          _Controller.new,
          retry: (_, _) => null,
        );

Future<void> _flush() => Future<void>.delayed(Duration.zero);

typedef _Harness = ({
  ProviderContainer container,
  _Fetcher fetcher,
  StreamController<bool> online,
});

_Harness _harness() {
  final fetcher = _Fetcher();
  final online = StreamController<bool>();
  final container = ProviderContainer(
    overrides: [
      _fetcherProvider.overrideWithValue(fetcher),
      onlineStatusProvider.overrideWith((ref) => online.stream),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(online.close);
  // A listener keeps the auto-dispose instance alive for the whole test.
  container.listen(_rows('q'), (_, _) {});
  return (container: container, fetcher: fetcher, online: online);
}

List<String> _ids(_Harness t) =>
    t.container.read(_rows('q')).value!.items.map((row) => row.id).toList();

void main() {
  test('build loads the first page', () async {
    final t = _harness();
    t.fetcher.succeed(0, ['1', '2'], total: 5);
    final list = await t.container.read(_rows('q').future);
    expect(t.fetcher.calls, [('q', 1)]);
    expect(list.items.map((row) => row.id), ['1', '2']);
    expect(list.page, 1);
    expect(list.hasMore, isTrue);
  });

  test('a failed first page is the provider error', () async {
    final t = _harness();
    t.fetcher.fail(0);
    await expectLater(
      t.container.read(_rows('q').future),
      throwsA(isA<NetworkException>()),
    );
    expect(t.container.read(_rows('q')).hasError, isTrue);
  });

  test('loadMore appends the next page without duplicates', () async {
    final t = _harness();
    t.fetcher.succeed(0, ['1', '2'], total: 4);
    await t.container.read(_rows('q').future);
    final more = t.container.read(_rows('q').notifier).loadMore();
    expect(t.container.read(_rows('q')).value!.isLoadingMore, isTrue);
    t.fetcher.succeed(1, ['2', '3'], total: 4);
    await more;
    expect(t.fetcher.calls.last, ('q', 2));
    expect(_ids(t), ['1', '2', '3']);
    final list = t.container.read(_rows('q')).value!;
    expect(list.page, 2);
    expect(list.isLoadingMore, isFalse);
  });

  test(
    'a failed loadMore keeps the rows; retrying fetches the same page',
    () async {
      final t = _harness();
      t.fetcher.succeed(0, ['1'], total: 3);
      await t.container.read(_rows('q').future);
      final notifier = t.container.read(_rows('q').notifier);
      final first = notifier.loadMore();
      t.fetcher.fail(1);
      await first;
      var list = t.container.read(_rows('q')).value!;
      expect(_ids(t), ['1']);
      expect(list.page, 1);
      expect(list.loadMoreError, isA<NetworkException>());

      final retry = notifier.loadMore();
      expect(t.fetcher.calls.last, ('q', 2));
      t.fetcher.succeed(2, ['2'], total: 3);
      await retry;
      list = t.container.read(_rows('q')).value!;
      expect(_ids(t), ['1', '2']);
      expect(list.loadMoreError, isNull);
    },
  );

  test(
    'loadMore does nothing while loading or once every row is loaded',
    () async {
      final t = _harness();
      t.fetcher.succeed(0, ['1'], total: 2);
      await t.container.read(_rows('q').future);
      final notifier = t.container.read(_rows('q').notifier);
      final first = notifier.loadMore();
      await notifier.loadMore();
      expect(t.fetcher.calls, hasLength(2));
      t.fetcher.succeed(1, ['2'], total: 2);
      await first;
      await notifier.loadMore();
      expect(t.fetcher.calls, hasLength(2));
    },
  );

  test('a page that arrives after refresh is discarded', () async {
    final t = _harness();
    t.fetcher.succeed(0, ['1'], total: 3);
    await t.container.read(_rows('q').future);
    final notifier = t.container.read(_rows('q').notifier);
    final more = notifier.loadMore();
    final refresh = notifier.refresh();
    await _flush();
    expect(t.fetcher.calls, [('q', 1), ('q', 2), ('q', 1)]);
    t.fetcher.succeed(2, ['9'], total: 1);
    await refresh;
    t.fetcher.succeed(1, ['2'], total: 3);
    await more;
    await _flush();
    expect(_ids(t), ['9']);
  });

  test('a page that arrives after a failed refresh keeps the error', () async {
    final t = _harness();
    t.fetcher.succeed(0, ['1'], total: 3);
    await t.container.read(_rows('q').future);
    final notifier = t.container.read(_rows('q').notifier);
    final more = notifier.loadMore();
    final refresh = notifier.refresh();
    await _flush();
    expect(t.fetcher.calls, [('q', 1), ('q', 2), ('q', 1)]);
    t.fetcher.fail(2);
    await refresh;
    expect(t.container.read(_rows('q')).hasError, isTrue);
    t.fetcher.succeed(1, ['2'], total: 3);
    await more;
    await _flush();
    final state = t.container.read(_rows('q'));
    expect(state.hasError, isTrue);
    expect(state.error, isA<NetworkException>());
    // The stale value is the pre-refresh list; the late page was not appended.
    expect(state.value?.items.map((row) => row.id), isNot(contains('2')));
  });

  test('loadMore does nothing while the list shows an error', () async {
    final t = _harness();
    t.fetcher.succeed(0, ['1'], total: 3);
    await t.container.read(_rows('q').future);
    final notifier = t.container.read(_rows('q').notifier);
    final refresh = notifier.refresh();
    await _flush();
    t.fetcher.fail(1);
    await refresh;
    expect(t.container.read(_rows('q')).hasError, isTrue);
    unawaited(notifier.loadMore());
    await _flush();
    expect(t.fetcher.calls, hasLength(2));
    expect(t.container.read(_rows('q')).hasError, isTrue);
  });

  test('refresh reports a failure through state instead of throwing', () async {
    final t = _harness();
    t.fetcher.succeed(0, ['1'], total: 1);
    await t.container.read(_rows('q').future);
    final refresh = t.container.read(_rows('q').notifier).refresh();
    await _flush();
    t.fetcher.fail(1);
    await expectLater(refresh, completes);
    expect(t.container.read(_rows('q')).hasError, isTrue);
  });

  test('coming back online retries a failed first load once', () async {
    final t = _harness();
    t.fetcher.fail(0);
    await expectLater(
      t.container.read(_rows('q').future),
      throwsA(isA<NetworkException>()),
    );
    t.online.add(false);
    await _flush();
    t.online.add(true);
    await _flush();
    expect(t.fetcher.calls, hasLength(2));
    // The retry is still loading, so a second reconnect does not stack another.
    t.online
      ..add(false)
      ..add(true);
    await _flush();
    expect(t.fetcher.calls, hasLength(2));
  });

  test('coming back online leaves loaded data alone', () async {
    final t = _harness();
    t.fetcher.succeed(0, ['1'], total: 1);
    await t.container.read(_rows('q').future);
    t.online
      ..add(false)
      ..add(true);
    await _flush();
    expect(t.fetcher.calls, hasLength(1));
  });

  test('an unwatched query stays cached for 30 seconds, then is disposed', () {
    fakeAsync((async) {
      final fetcher = _Fetcher();
      final container = ProviderContainer(
        overrides: [
          _fetcherProvider.overrideWithValue(fetcher),
          onlineStatusProvider.overrideWith(
            (ref) => const Stream<bool>.empty(),
          ),
        ],
      );
      final subscription = container.listen(_rows('q'), (_, _) {});
      fetcher.succeed(0, ['1'], total: 1);
      async.flushMicrotasks();
      subscription.close();
      async.elapse(const Duration(seconds: 29));
      expect(container.exists(_rows('q')), isTrue);
      async.elapse(const Duration(seconds: 2));
      expect(container.exists(_rows('q')), isFalse);
      container.dispose();
    });
  });
}
