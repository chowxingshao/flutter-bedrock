// test/features/items/cached_item_repository_test.dart
import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/logging/log_entry.dart';
import 'package:flutter_bedrock/core/logging/log_transport.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/core/storage/freshness.dart';
import 'package:flutter_bedrock/core/storage/read_cache.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/data/cached_item_repository.dart';
import 'package:flutter_bedrock/features/items/data/local/items_dao.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart' show Talker;

Item _item(String id, {String? name}) => Item(
  id: id,
  name: name ?? 'Item $id',
  description: '',
  status: 'active',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

/// A remote whose answers the test sets; [gate] holds every call until completed.
class _Remote implements ItemRepository {
  Result<PageSlice<Item>> listResult = Success(
    PageSlice(items: [_item('1')], total: 1),
  );
  final getResults = <String, Result<Item>>{};
  Completer<void>? gate;
  int getCalls = 0;

  @override
  FutureResult<PageSlice<Item>> list(
    ItemQuery query, {
    required int page,
    required int pageSize,
  }) async {
    await gate?.future;
    return listResult;
  }

  @override
  FutureResult<Item> get(String id) async {
    getCalls++;
    await gate?.future;
    return getResults[id] ?? const Failure(NotFoundException('missing'));
  }

  @override
  FutureResult<Item> create(ItemDraft draft) async {
    await gate?.future;
    return Success(_item('9', name: draft.name));
  }

  @override
  FutureResult<Item> update(String id, ItemDraft draft) async {
    await gate?.future;
    return Success(_item(id, name: draft.name));
  }

  @override
  FutureResult<void> delete(String id) async {
    await gate?.future;
    return const Success<void>(null);
  }
}

class _Capture implements LogTransport {
  final entries = <LogEntry>[];

  @override
  LogLevel get minLevel => LogLevel.debug;

  @override
  void log(LogEntry entry) => entries.add(entry);
}

/// Writes and reads fail with an error whose text holds [marker], like a
/// SQLite exception that echoes its parameters. Watching works.
class _ThrowingDao implements ItemsDao {
  _ThrowingDao(this.real, this.marker);

  final AppDatabase real;
  final String marker;

  Never _fail() => throw StateError(marker);

  @override
  Future<CachedPage<Item>?> readFirstPage(String queryKey) async => _fail();
  @override
  Future<StoredRow<Item>?> readRow(String id) async => _fail();
  @override
  Stream<StoredRow<Item>?> watchRow(String id) => real.itemsDao.watchRow(id);
  @override
  Future<void> saveRow(Item value, DateTime now) async => _fail();
  @override
  Future<void> deleteRow(String id) async => _fail();

  @override
  dynamic noSuchMethod(Invocation invocation) => _fail();
}

/// Reads work, but the row stream never emits, like a watch whose first event
/// is still pending when the fetch finishes.
class _SilentWatchDao implements ItemsDao {
  _SilentWatchDao(this.real);

  final AppDatabase real;

  @override
  Future<StoredRow<Item>?> readRow(String id) => real.itemsDao.readRow(id);
  @override
  Stream<StoredRow<Item>?> watchRow(String id) => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

void main() {
  var now = DateTime(2026, 12, 4, 12);
  late AppDatabase database;
  late _Remote remote;
  late int generation;
  late CachedItemRepository repository;

  setUp(() {
    now = DateTime(2026, 12, 4, 12);
    database = AppDatabase(NativeDatabase.memory());
    remote = _Remote();
    generation = 0;
    repository = CachedItemRepository(
      remote: remote,
      dao: database.itemsDao,
      freshness: FreshnessPolicy(
        maxAge: const Duration(minutes: 1),
        maxStale: const Duration(days: 7),
        now: () => now,
      ),
      generation: () => generation,
      now: () => now,
    );
  });
  tearDown(() => database.close());

  test('cacheKey is the URL query sorted by key', () {
    expect(CachedItemRepository.cacheKey(const ItemQuery()), '');
    expect(
      CachedItemRepository.cacheKey(
        const ItemQuery(search: 'a b', status: 'active'),
      ),
      'q=a+b&status=active',
    );
  });

  test('page 1 is saved; later pages are not', () async {
    const query = ItemQuery(status: 'active');
    await repository.list(query, page: 1, pageSize: 20);
    remote.listResult = Success(PageSlice(items: [_item('2')], total: 2));
    await repository.list(query, page: 2, pageSize: 20);

    final page = (await repository.readCachedFirstPage(query))!;
    expect(page.items.map((i) => i.id), ['1']);
    expect(page.cachedAt, now);
  });

  test('a response from an earlier session writes nothing', () async {
    remote.gate = Completer<void>();
    final pending = repository.list(const ItemQuery(), page: 1, pageSize: 20);
    generation++; // signed out (or someone else signed in) meanwhile
    remote.gate!.complete();
    expect((await pending).isSuccess, isTrue);
    expect(await repository.readCachedFirstPage(const ItemQuery()), isNull);
  });

  group('a changed session generation skips the cache write for', () {
    test('get', () async {
      remote.getResults['1'] = Success(_item('1'));
      remote.gate = Completer<void>();
      final pending = repository.get('1');
      generation++;
      remote.gate!.complete();
      expect((await pending).isSuccess, isTrue);
      expect(await database.itemsDao.readRow('1'), isNull);
    });

    test('get of a missing item (no delete)', () async {
      await database.itemsDao.saveRow(_item('1'), now);
      remote.gate = Completer<void>();
      final pending = repository.get('1'); // remote answers 404
      generation++;
      remote.gate!.complete();
      expect((await pending).isFailure, isTrue);
      expect(await database.itemsDao.readRow('1'), isNotNull);
    });

    test('create', () async {
      remote.gate = Completer<void>();
      final pending = repository.create(const ItemDraft(name: 'New'));
      generation++;
      remote.gate!.complete();
      expect((await pending).isSuccess, isTrue);
      expect(await database.itemsDao.readRow('9'), isNull);
    });

    test('update', () async {
      remote.gate = Completer<void>();
      final pending = repository.update('1', const ItemDraft(name: 'Renamed'));
      generation++;
      remote.gate!.complete();
      expect((await pending).isSuccess, isTrue);
      expect(await database.itemsDao.readRow('1'), isNull);
    });

    test('delete', () async {
      await database.itemsDao.saveRow(_item('5'), now);
      remote.gate = Completer<void>();
      final pending = repository.delete('5');
      generation++;
      remote.gate!.complete();
      expect((await pending).isSuccess, isTrue);
      expect(await database.itemsDao.readRow('5'), isNotNull);
    });
  });

  test('get saves the item; a 404 deletes it', () async {
    remote.getResults['1'] = Success(_item('1'));
    await repository.get('1');
    expect(await database.itemsDao.readRow('1'), isNotNull);

    remote.getResults.remove('1');
    await repository.get('1');
    expect(await database.itemsDao.readRow('1'), isNull);
  });

  test('writes update the rows and forget cached pages', () async {
    await repository.list(const ItemQuery(), page: 1, pageSize: 20);
    await repository.update('1', const ItemDraft(name: 'Renamed'));
    expect((await database.itemsDao.readRow('1'))!.value.name, 'Renamed');
    expect(await repository.readCachedFirstPage(const ItemQuery()), isNull);

    await repository.create(const ItemDraft(name: 'New'));
    expect(await database.itemsDao.readRow('9'), isNotNull);

    await repository.delete('9');
    expect(await database.itemsDao.readRow('9'), isNull);
  });

  test(
    'a failing cache read yields null instead of failing the list',
    () async {
      await database.close();
      expect(await repository.readCachedFirstPage(const ItemQuery()), isNull);
    },
  );

  group('cache failures', () {
    const marker = 'SECRET-PAYLOAD-MARKER';
    late _Capture capture;
    late CachedItemRepository failing;

    setUp(() {
      capture = _Capture();
      final logger = AppLogger(talker: Talker())..addTransport(capture);
      failing = CachedItemRepository(
        remote: remote,
        dao: _ThrowingDao(database, marker),
        freshness: FreshnessPolicy(
          maxAge: const Duration(minutes: 1),
          maxStale: const Duration(days: 7),
          now: () => now,
        ),
        generation: () => generation,
        logger: logger,
        now: () => now,
      );
    });

    void expectNoMarker() {
      expect(capture.entries, isNotEmpty);
      for (final entry in capture.entries) {
        expect(
          '${entry.message} ${entry.context} ${entry.errorMessage}',
          isNot(contains(marker)),
        );
      }
    }

    test('a failed write logs no payload and the request succeeds', () async {
      remote.getResults['1'] = Success(_item('1'));
      expect((await failing.get('1')).isSuccess, isTrue);
      expectNoMarker();
    });

    test('a failed read logs no payload and returns null', () async {
      expect(await failing.readCachedFirstPage(const ItemQuery()), isNull);
      expectNoMarker();
    });

    test('watch fetches when the row cannot be read', () async {
      remote.getResults['1'] = Success(_item('1', name: 'Fetched'));
      await expectLater(
        failing.watch('1'),
        emitsThrough(
          isA<Cached<Item>>().having((c) => c.value.name, 'name', 'Fetched'),
        ),
      );
      expectNoMarker();
    });
  });

  group('watch', () {
    test('a stale row shows, then the fetched row replaces it', () async {
      await database.itemsDao.saveRow(
        _item('1', name: 'Old'),
        now.subtract(const Duration(minutes: 5)),
      );
      remote.getResults['1'] = Success(_item('1', name: 'New'));

      await expectLater(
        repository.watch('1'),
        emitsThrough(
          isA<Cached<Item>>().having((c) => c.value.name, 'name', 'New'),
        ),
      );
    });

    test('a fresh row makes no request', () async {
      await database.itemsDao.saveRow(_item('1'), now);
      final first = await repository.watch('1').first;
      expect(first.value.id, '1');
      await pumpEventQueue();
      expect(remote.getCalls, 0);
    });

    test('a failed fetch keeps the row and records why', () async {
      await database.itemsDao.saveRow(
        _item('1'),
        now.subtract(const Duration(minutes: 5)),
      );
      remote.getResults['1'] = const Failure(NetworkException('offline'));

      await expectLater(
        repository.watch('1'),
        emitsThrough(
          isA<Cached<Item>>()
              .having(
                (c) => c.revalidateError,
                'revalidateError',
                isA<NetworkException>(),
              )
              .having((c) => c.cachedAt, 'cachedAt', isNotNull),
        ),
      );
    });

    test(
      'the row read at the start is used if the fetch fails first',
      () async {
        await database.itemsDao.saveRow(
          _item('1', name: 'Saved'),
          now.subtract(const Duration(minutes: 5)),
        );
        remote.getResults['1'] = const Failure(NetworkException('offline'));
        final silent = CachedItemRepository(
          remote: remote,
          dao: _SilentWatchDao(database),
          freshness: FreshnessPolicy(
            maxAge: const Duration(minutes: 1),
            maxStale: const Duration(days: 7),
            now: () => now,
          ),
          generation: () => generation,
          now: () => now,
        );

        await expectLater(
          silent.watch('1'),
          emits(
            isA<Cached<Item>>()
                .having((c) => c.value.name, 'name', 'Saved')
                .having(
                  (c) => c.revalidateError,
                  'revalidateError',
                  isA<NetworkException>(),
                ),
          ),
        );
      },
    );

    test('no row and a failed fetch is an error', () async {
      remote.getResults['1'] = const Failure(NetworkException('offline'));
      await expectLater(
        repository.watch('1'),
        emitsInOrder([emitsError(isA<NetworkException>()), emitsDone]),
      );
    });

    test('an expired row is not shown; a 404 deletes it and errors', () async {
      await database.itemsDao.saveRow(
        _item('1'),
        now.subtract(const Duration(days: 8)),
      );
      await expectLater(
        repository.watch('1'),
        emitsInOrder([emitsError(isA<NotFoundException>()), emitsDone]),
      );
      expect(await database.itemsDao.readRow('1'), isNull);
    });
  });
}
