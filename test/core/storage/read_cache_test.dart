import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/logging/log_entry.dart';
import 'package:flutter_bedrock/core/logging/log_transport.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/storage/freshness.dart';
import 'package:flutter_bedrock/core/storage/read_cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart' show Talker;

import '../../support/memory_read_cache_store.dart';

typedef _Row = ({String id, String name});

class _Capture implements LogTransport {
  final entries = <LogEntry>[];

  @override
  LogLevel get minLevel => LogLevel.debug;

  @override
  void log(LogEntry entry) => entries.add(entry);
}

void main() {
  final now = DateTime(2026, 12, 5, 12);
  late MemoryReadCacheStore<_Row> store;
  late _Capture capture;
  late int generation;
  late ReadCache<_Row> cache;

  ReadCache<_Row> build({DateTime Function()? clock}) => ReadCache<_Row>(
    store: store,
    freshness: FreshnessPolicy(
      maxAge: const Duration(minutes: 1),
      maxStale: const Duration(days: 7),
      now: clock ?? () => now,
    ),
    generation: () => generation,
    label: 'Rows',
    logger: AppLogger(talker: Talker())..addTransport(capture),
    now: () => now,
  );

  setUp(() {
    store = MemoryReadCacheStore((row) => row.id);
    capture = _Capture();
    generation = 0;
    cache = build();
  });
  tearDown(() => store.dispose());

  const one = (id: '1', name: 'One');
  const page = Success<PageSlice<_Row>>(PageSlice(items: [one], total: 1));

  test('keyOf sorts the parameters and encodes the values', () {
    expect(
      ReadCache.keyOf({'status': 'a b', 'q': 'x&y'}),
      'q=x%26y&status=a+b',
    );
    expect(ReadCache.keyOf({}), '');
  });

  test('list saves page 1 on success only', () async {
    await cache.list('k', page: 1, fetch: () async => page);
    expect(store.pages['k']!.items, [one]);

    store.pages.clear();
    await cache.list('k', page: 2, fetch: () async => page);
    await cache.list(
      'k',
      page: 1,
      fetch: () async => const Failure(NetworkException('offline')),
    );
    expect(store.pages, isEmpty);
  });

  test('a response from an earlier session is not written', () async {
    await cache.list(
      'k',
      page: 1,
      fetch: () async {
        generation++;
        return page;
      },
    );
    expect(store.pages, isEmpty);
  });

  test('a failing write is logged by type and the request succeeds', () async {
    store.failWrites = true;
    final result = await cache.list('k', page: 1, fetch: () async => page);
    expect(result.isSuccess, isTrue);
    expect(capture.entries.single.message, 'Rows cache write failed');
    expect('${capture.entries.single.context}', contains('StateError'));
    expect(
      capture.entries.toString(),
      isNot(contains(MemoryReadCacheStore.secret)),
    );
  });

  test('a failing read is logged by type and returns null', () async {
    store.failReads = true;
    expect(await cache.readFirstPage('k'), isNull);
    expect(capture.entries.single.message, 'Rows cache read failed');
    expect(
      capture.entries.toString(),
      isNot(contains(MemoryReadCacheStore.secret)),
    );
  });

  test('get saves the row, a 404 deletes it, other failures keep it', () async {
    await cache.get('1', fetch: () async => const Success(one));
    expect(store.rows['1']!.value, one);

    await cache.get(
      '1',
      fetch: () async => const Failure(NetworkException('offline')),
    );
    expect(store.rows['1'], isNotNull);

    await cache.get(
      '1',
      fetch: () async => const Failure(NotFoundException('gone')),
    );
    expect(store.rows['1'], isNull);
  });

  test('saved stores the row and forgets cached pages', () async {
    await cache.list('k', page: 1, fetch: () async => page);
    await cache.saved(() async => const Success((id: '2', name: 'Two')));
    expect(store.rows['2'], isNotNull);
    expect(store.pages, isEmpty);
    expect(store.clearListOrdersCalls, 1);
  });

  test('deleted removes the row and forgets cached pages', () async {
    await cache.get('1', fetch: () async => const Success(one));
    await cache.deleted('1', () async => const Success<void>(null));
    expect(store.rows['1'], isNull);
    expect(store.clearListOrdersCalls, 1);
  });

  group('watch', () {
    test('a fresh row is emitted and not fetched again', () async {
      store.rows['1'] = (value: one, cachedAt: now);
      var fetches = 0;
      final first = await cache
          .watch(
            '1',
            fetch: () async {
              fetches++;
              return const Success(one);
            },
          )
          .first;
      expect(first.value, one);
      expect(first.cachedAt, now);
      await pumpEventQueue();
      expect(fetches, 0);
    });

    test('a stale row is emitted, then the fetched one', () async {
      store.rows['1'] = (
        value: one,
        cachedAt: now.subtract(const Duration(minutes: 5)),
      );
      final values = await cache
          .watch('1', fetch: () async => const Success((id: '1', name: 'New')))
          .map((cached) => cached.value.name)
          .take(2)
          .toList();
      expect(values, ['One', 'New']);
    });

    test('a failed fetch rides on a usable row', () async {
      store.rows['1'] = (
        value: one,
        cachedAt: now.subtract(const Duration(minutes: 5)),
      );
      final values = await cache
          .watch(
            '1',
            fetch: () async => const Failure(NetworkException('offline')),
          )
          .take(2)
          .toList();
      expect(values.last.revalidateError, isA<NetworkException>());
      expect(values.last.value, one);
    });

    test('with no row a failed fetch is the one error, then done', () async {
      final stream = cache.watch(
        '1',
        fetch: () async => const Failure(NetworkException('offline')),
      );
      await expectLater(
        stream,
        emitsInOrder([emitsError(isA<NetworkException>()), emitsDone]),
      );
    });

    test('a 404 deletes the row', () async {
      store.rows['1'] = (
        value: one,
        cachedAt: now.subtract(const Duration(minutes: 5)),
      );
      final stream = cache.watch(
        '1',
        fetch: () async => const Failure(NotFoundException('gone')),
      );
      await expectLater(
        stream,
        emitsThrough(emitsError(isA<NotFoundException>())),
      );
      expect(store.rows['1'], isNull);
    });
  });
}
