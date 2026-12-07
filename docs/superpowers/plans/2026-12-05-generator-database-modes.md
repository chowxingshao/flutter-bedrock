# Generator Database Modes Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `dart run tool/generate.dart feature <plural> <singular> --cached | --local` scaffolds a list slice with the Items read cache, or a device-only CRUD slice, including the complete Drift schema change.

**Architecture:** The feature-agnostic half of `CachedItemRepository` moves into `ReadCache<T>` (core); Items is refactored onto it. Generator modes are template overlays (`tool/templates/feature_cached/`, `feature_local/`) rendered over the base feature template. The generator edits `app_database.dart` at three new anchors, raises `schemaVersion`, inserts the `stepByStep` step, then runs build_runner → make-migrations → build_runner.

**Tech Stack:** Flutter 3.44.6, Riverpod 3, Drift 2.31.0 + drift_dev 2.31.0, go_router, build_runner.

**Spec:** `docs/superpowers/specs/2026-12-05-generator-database-modes-design.md`

## Global Constraints

- Branch `feat/generator-database-modes`. Do not push, open a PR or merge without the owner's explicit go-ahead.
- Android/iOS only. No new dependencies; keep `drift: 2.31.0`, `drift_dev: 2.31.0` and every other pin unchanged.
- Core must not import `lib/features`, `lib/demo` or `lib/catalog`; a feature must not import another feature's `data`/`domain` (`dart run tool/check_architecture.dart`).
- Screens use shared controls from `lib/shared/widgets` (`AppScaffold`, `AppButton`, `AppTextField`, `AppListTile`, `AppFloatingActionButton`, `AppEmptyState`, `AppErrorView`, `AppIcon`/`AppIcons`, `showAppConfirmDialog`, `AppUnsavedChangesGuard`) and semantic tokens (`AppSpacing`); no raw Material controls where a shared one exists.
- Every user-facing string is localized in all shipped ARBs (`app_en.arb`, `app_ms.arb`, `app_zh.arb`) and `flutter gen-l10n` is run. No unused ARB keys (`test/l10n_test.dart`).
- Never delete or rename a `// bedrock:anchor` marker.
- Cache and storage errors are logged with a fixed message and `{'errorType': '<runtimeType>'}` only; never the error text (SQLite errors carry row contents), never as an exception `cause`.
- Codegen output (`*.g.dart`, `app_database.steps.dart`, `drift_schemas/`, `test/drift/app_database/generated/`) is committed and never hand-edited.
- Plain `feature` output stays byte-for-byte identical to today.
- Generator tests use `bedrock_probe_*` names only.
- `--local` rows are wiped at session end like every table (`AppDatabase.keptOnWipe` stays empty).
- Commit messages: conventional prefix (`feat:`, `fix:`, `refactor:`, `test:`, `docs:`), ending with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Local verification: `flutter test --no-pub` may fail only the two known Windows `AppEmptyState` goldens; Linux CI is the reference.

---

## File map

| Path | Responsibility | Task |
| --- | --- | --- |
| `lib/core/storage/read_cache.dart` | `StoredRow`, `ReadCacheStore<T>`, `ReadCache<T>` | 2 |
| `test/support/memory_read_cache_store.dart` | In-memory `ReadCacheStore` for tests (also used by generated tests) | 2 |
| `test/core/storage/read_cache_test.dart` | `ReadCache` behavior | 2 |
| `lib/features/items/data/local/items_dao.dart` | implements `ReadCacheStore<Item>` | 3 |
| `lib/features/items/data/cached_item_repository.dart` | thin delegate to `ReadCache<Item>` | 3 |
| `lib/shared/widgets/feedback/app_saved_data_banner.dart` | `AppSavedDataBanner` (moved) | 4 |
| `lib/app/database/app_database.dart` | three anchors | 5 |
| `tool/generator/wiring.dart` | anchors map (file → markers) | 5 |
| `tool/generator/database.dart` | pure edits of `app_database.dart`, name-clash check | 6 |
| `tool/generator/names.dart` | new placeholders | 7 |
| `tool/generator/plan.dart` | `GenerationPlan.commands` | 7 |
| `tool/generate.dart` | `FeatureMode`, arg parsing, overlays, mode wiring, command runner | 7, 8, 9 |
| `tool/templates/feature_cached/**` | `--cached` overlay | 8 |
| `tool/templates/feature_local/**` | `--local` overlay | 9 |
| `tool/verify_generators.dart` | three features | 10 |
| docs, `CHANGELOG.md`, roadmap | | 11 |

---

### Task 1: Throwaway check of the build_runner / make-migrations order

Output is a ruling, not code. Nothing from this task is committed.

**Files:** none in the working tree (a temporary git worktree).

**Interfaces:**
- Produces: ruling `PRIMARY` (the step can be written before make-migrations) or `FALLBACK` (write it after make-migrations), and `TEST_KEPT` / `TEST_OVERWRITTEN` for `migration_test.dart`. Task 8 reads both.

- [ ] **Step 1: Make a throwaway worktree**

```powershell
git worktree add ..\bedrock-spike HEAD
```

- [ ] **Step 2: Add a dummy table, bump the version and write the step first**

In `..\bedrock-spike\lib\app\database\app_database.dart`, add at the bottom:

```dart
class SpikeRows extends Table {
  TextColumn get id => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
```

Change `tables: [CacheEntries, ItemRecords, ItemLists, ItemListEntries]` to `tables: [CacheEntries, ItemRecords, ItemLists, ItemListEntries, SpikeRows]`, `schemaVersion => 2` to `=> 3`, and add after the `from1To2` step:

```dart
      from2To3: (m, schema) async {
        await m.createTable(schema.spikeRows);
      },
```

- [ ] **Step 3: Run the generator's command order**

```powershell
cd ..\bedrock-spike; flutter pub get; dart run build_runner build --delete-conflicting-outputs; dart run drift_dev make-migrations; dart run build_runner build --delete-conflicting-outputs; flutter analyze lib test; flutter test test/drift
```

Expected for `PRIMARY`: every command exits 0, `drift_schemas/app_database/drift_schema_v3.json` and `test/drift/app_database/generated/schema_v3.dart` exist, analyze reports no errors, `test/drift` passes (including `from 2 to 3`).

- [ ] **Step 4: Check the hand-written migration test**

```powershell
git -C ..\bedrock-spike diff --stat -- test/drift/app_database/migration_test.dart
```

Empty output → `TEST_KEPT`. Any diff → `TEST_OVERWRITTEN` (record what changed).

- [ ] **Step 5: If Step 3 failed, try the fallback order**

```powershell
git -C ..\bedrock-spike checkout -- .; git -C ..\bedrock-spike clean -fd
```

Redo Step 2 without the `from2To3` step, run `dart run build_runner build --delete-conflicting-outputs; dart run drift_dev make-migrations`, then add the step and run `dart run build_runner build --delete-conflicting-outputs; flutter analyze lib test; flutter test test/drift`. If this passes the ruling is `FALLBACK`; if neither passes, stop and report to the owner.

- [ ] **Step 6: Remove the worktree and record the ruling**

```powershell
cd "C:\Users\user\Desktop\JackyProject\Flutter Template\flutter-bedrock"; git worktree remove --force ..\bedrock-spike
```

Record the two rulings and the command output summary in the execution ledger (`.superpowers/sdd/2026-12-05-generator-database-modes/progress.md`).

---

### Task 2: `ReadCache` in core

**Files:**
- Create: `lib/core/storage/read_cache.dart`
- Create: `test/support/memory_read_cache_store.dart`
- Test: `test/core/storage/read_cache_test.dart`

**Interfaces:**
- Consumes: `CachedPage`, `Cached` (`lib/core/storage/cached.dart`), `FreshnessPolicy`/`Freshness` (`freshness.dart`), `PageSlice` (`lib/core/state/paged_list.dart`), `Result`/`Success`/`Failure` (`lib/core/result/result.dart`), `FutureResult` (`lib/core/utils/typedefs.dart`), `AppLogger.error(message, {stackTrace, context})`, `NotFoundException`.
- Produces (exact):
  - `typedef StoredRow<T> = ({T value, DateTime cachedAt});`
  - `abstract interface class ReadCacheStore<T>` with `readFirstPage(String queryKey) → Future<CachedPage<T>?>`, `saveFirstPage(String queryKey, PageSlice<T> slice, DateTime now) → Future<void>`, `readRow(String id) → Future<StoredRow<T>?>`, `watchRow(String id) → Stream<StoredRow<T>?>`, `saveRow(T value, DateTime now) → Future<void>`, `deleteRow(String id) → Future<void>`, `clearListOrders() → Future<void>`.
  - `class ReadCache<T>({required ReadCacheStore<T> store, required FreshnessPolicy freshness, required int Function() generation, required String label, AppLogger? logger, DateTime Function()? now})` with `static String keyOf(Map<String, String> params)`, `readFirstPage(String key)`, `freshnessOf(DateTime cachedAt)`, `list(String key, {required int page, required FutureResult<PageSlice<T>> Function() fetch})`, `get(String id, {required FutureResult<T> Function() fetch})`, `saved(FutureResult<T> Function() write)`, `deleted(String id, FutureResult<void> Function() write)`, `watch(String id, {required FutureResult<T> Function() fetch}) → Stream<Cached<T>>`; public fields `store`, `freshness`, `generation`, `label`, `logger`.
  - `class MemoryReadCacheStore<T> implements ReadCacheStore<T>` (test support): `MemoryReadCacheStore(String Function(T) idOf)`, public `pages`, `rows`, `failReads`, `failWrites`, `clearListOrdersCalls`, `dispose()`.

- [ ] **Step 1: Write the test store**

`test/support/memory_read_cache_store.dart`:

```dart
import 'dart:async';

import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/core/storage/read_cache.dart';

/// A [ReadCacheStore] in memory, for tests. [failReads]/[failWrites] make
/// calls throw an error whose text holds row content, like SQLite does.
class MemoryReadCacheStore<T> implements ReadCacheStore<T> {
  MemoryReadCacheStore(this.idOf);

  final String Function(T) idOf;
  final pages = <String, CachedPage<T>>{};
  final rows = <String, StoredRow<T>>{};
  bool failReads = false;
  bool failWrites = false;
  int clearListOrdersCalls = 0;
  final _changes = StreamController<void>.broadcast();

  static const secret = 'secret-row-content';

  void _read() {
    if (failReads) throw StateError('read failed: $secret');
  }

  void _write() {
    if (failWrites) throw StateError('write failed: $secret');
  }

  @override
  Future<CachedPage<T>?> readFirstPage(String queryKey) async {
    _read();
    return pages[queryKey];
  }

  @override
  Future<void> saveFirstPage(
    String queryKey,
    PageSlice<T> slice,
    DateTime now,
  ) async {
    _write();
    for (final value in slice.items) {
      rows[idOf(value)] = (value: value, cachedAt: now);
    }
    pages[queryKey] = CachedPage(
      items: slice.items,
      total: slice.total,
      cachedAt: now,
    );
    _changes.add(null);
  }

  @override
  Future<StoredRow<T>?> readRow(String id) async {
    _read();
    return rows[id];
  }

  @override
  Stream<StoredRow<T>?> watchRow(String id) {
    late final StreamController<StoredRow<T>?> controller;
    StreamSubscription<void>? changes;
    controller = StreamController<StoredRow<T>?>(
      onListen: () {
        controller.add(rows[id]);
        changes = _changes.stream.listen((_) => controller.add(rows[id]));
      },
      onCancel: () => changes?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<void> saveRow(T value, DateTime now) async {
    _write();
    rows[idOf(value)] = (value: value, cachedAt: now);
    _changes.add(null);
  }

  @override
  Future<void> deleteRow(String id) async {
    _write();
    rows.remove(id);
    _changes.add(null);
  }

  @override
  Future<void> clearListOrders() async {
    _write();
    clearListOrdersCalls++;
    pages.clear();
  }

  Future<void> dispose() => _changes.close();
}
```

- [ ] **Step 2: Write the failing tests**

`test/core/storage/read_cache_test.dart`:

```dart
import 'dart:async';

import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/logging/log_entry.dart';
import 'package:flutter_bedrock/core/logging/log_transport.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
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
  final page = Success<PageSlice<_Row>>(
    const PageSlice(items: [one], total: 1),
  );

  test('keyOf sorts the parameters and encodes the values', () {
    expect(ReadCache.keyOf({'status': 'a b', 'q': 'x&y'}), 'q=x%26y&status=a+b');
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
```

- [ ] **Step 3: Run the tests to see them fail**

Run: `flutter test --no-pub test/core/storage/read_cache_test.dart`
Expected: compile error, `read_cache.dart` does not exist.

- [ ] **Step 4: Write `ReadCache`**

`lib/core/storage/read_cache.dart`. The `watch` body is `CachedItemRepository.watch` moved line for line with these substitutions only: `remote.get(id)` → `fetch()`, `dao.` → `store.`, `CachedItem` → `StoredRow<T>`, `current.item` → `current.value`, `(item: value, cachedAt: at)` → `(value: value, cachedAt: at)`, `'Items cache read failed'` → `'$label cache read failed'`, `Item` → `T`.

```dart
import 'dart:async';

import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/core/storage/freshness.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';

/// A value as a local store keeps it.
typedef StoredRow<T> = ({T value, DateTime cachedAt});

/// The local storage a [ReadCache] reads and writes; a feature's DAO
/// implements it (docs/local-persistence.md).
abstract interface class ReadCacheStore<T> {
  Future<CachedPage<T>?> readFirstPage(String queryKey);

  /// Stores [slice] as the first page of [queryKey], replacing an earlier one.
  Future<void> saveFirstPage(String queryKey, PageSlice<T> slice, DateTime now);

  Future<StoredRow<T>?> readRow(String id);

  /// Emits the row now and after every change to it (`null` when absent).
  Stream<StoredRow<T>?> watchRow(String id);

  Future<void> saveRow(T value, DateTime now);

  /// Deletes the row; its places on cached pages go with it.
  Future<void> deleteRow(String id);

  /// Forgets every cached page (positions and totals changed); rows stay.
  Future<void> clearListOrders();
}

/// Stale-while-revalidate over a remote source: page 1 of each query and
/// every fetched row are kept in [store].
///
/// - A response is written only if [generation] is unchanged since its request
///   started, so a request from an earlier session never fills the next one.
/// - A store error never fails a request: it is logged with a fixed message
///   and the error type only (SQLite errors carry row contents).
class ReadCache<T> {
  ReadCache({
    required this.store,
    required this.freshness,
    required this.generation,
    required this.label,
    this.logger,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final ReadCacheStore<T> store;
  final FreshnessPolicy freshness;

  /// The session generation (`SessionManager.generation`, or a constant with
  /// auth off).
  final int Function() generation;

  /// Names the feature in log messages, e.g. `Items`.
  final String label;

  final AppLogger? logger;
  final DateTime Function() _now;

  /// URL parameters sorted by key, e.g. `q=lamp&status=active`.
  static String keyOf(Map<String, String> params) {
    final keys = params.keys.toList()..sort();
    return [
      for (final key in keys) '$key=${Uri.encodeQueryComponent(params[key]!)}',
    ].join('&');
  }

  /// The cached first page, or `null` when absent or unreadable.
  Future<CachedPage<T>?> readFirstPage(String key) async {
    try {
      return await store.readFirstPage(key);
    } on Object catch (error, stackTrace) {
      _logFailure('$label cache read failed', error, stackTrace);
      return null;
    }
  }

  Freshness freshnessOf(DateTime cachedAt) => freshness.of(cachedAt);

  /// Runs [fetch]; a successful page 1 is stored under [key].
  FutureResult<PageSlice<T>> list(
    String key, {
    required int page,
    required FutureResult<PageSlice<T>> Function() fetch,
  }) async {
    final started = generation();
    final result = await fetch();
    if (page == 1) {
      if (result case Success(:final value)) {
        await _write(started, () => store.saveFirstPage(key, value, _now()));
      }
    }
    return result;
  }

  /// Runs [fetch]; success stores the row, a 404 deletes it.
  FutureResult<T> get(
    String id, {
    required FutureResult<T> Function() fetch,
  }) async {
    final started = generation();
    final result = await fetch();
    switch (result) {
      case Success(:final value):
        await _write(started, () => store.saveRow(value, _now()));
      case Failure(:final error) when error is NotFoundException:
        await _write(started, () => store.deleteRow(id));
      case Failure():
        break;
    }
    return result;
  }

  /// Runs a create or update; success stores the row and forgets pages.
  FutureResult<T> saved(FutureResult<T> Function() write) async {
    final started = generation();
    final result = await write();
    if (result case Success(:final value)) {
      await _write(started, () async {
        await store.saveRow(value, _now());
        await store.clearListOrders();
      });
    }
    return result;
  }

  /// Runs a delete; success deletes the row and forgets pages.
  FutureResult<void> deleted(
    String id,
    FutureResult<void> Function() write,
  ) async {
    final started = generation();
    final result = await write();
    if (result.isSuccess) {
      await _write(started, () async {
        await store.deleteRow(id);
        await store.clearListOrders();
      });
    }
    return result;
  }

  /// The row from the store, fetched again unless fresh.
  ///
  /// A cached row that is not expired is emitted at once. A failed fetch is
  /// reported on the row ([Cached.revalidateError]) or, with no usable row,
  /// as the stream's one error, after which the stream ends. A 404 deletes
  /// the row.
  Stream<Cached<T>> watch(
    String id, {
    required FutureResult<T> Function() fetch,
  }) {
    final controller = StreamController<Cached<T>>();
    StreamSubscription<StoredRow<T>?>? rows;
    StoredRow<T>? row;
    var fetched = false;
    var done = false;
    AppException? failure;

    void finish() {
      if (done) return;
      done = true;
      unawaited(rows?.cancel());
      unawaited(controller.close());
    }

    void add(Cached<T> value) {
      if (!done) controller.add(value);
    }

    void emit() {
      if (done) return;
      final current = row;
      final error = failure;
      if (current != null &&
          freshness.of(current.cachedAt) != Freshness.expired) {
        add(
          Cached(
            current.value,
            cachedAt: current.cachedAt,
            revalidateError: error,
          ),
        );
      } else if (fetched && error != null) {
        controller.addError(error);
        finish();
      }
    }

    Future<void> refetch() async {
      final started = generation();
      final result = await fetch();
      if (done) return;
      fetched = true;
      switch (result) {
        case Success(:final value):
          failure = null;
          final at = _now();
          if (await _write(started, () => store.saveRow(value, at))) {
            row = (value: value, cachedAt: at);
            emit();
          } else {
            add(Cached(value));
          }
        case Failure(:final error):
          failure = error;
          if (error is NotFoundException) {
            await _write(started, () => store.deleteRow(id));
            row = null;
          }
          emit();
      }
    }

    controller
      ..onListen = () {
        rows = store.watchRow(id).listen((next) {
          row = next;
          emit();
        }, onError: controller.addError);
        unawaited(() async {
          try {
            final first = await store.readRow(id);
            // A usable row the watch has not reported yet still counts when
            // the fetch fails before its first event.
            if (first != null) row ??= first;
            if (first != null &&
                freshness.of(first.cachedAt) == Freshness.fresh) {
              return;
            }
          } on Object catch (error, stackTrace) {
            _logFailure('$label cache read failed', error, stackTrace);
          }
          await refetch();
        }());
      }
      ..onCancel = () {
        done = true;
        return rows?.cancel();
      };
    return controller.stream;
  }

  /// Logs a fixed message and the error's type only: a database error's text
  /// can carry the SQL parameters, which are cached content.
  void _logFailure(String message, Object error, StackTrace stackTrace) =>
      logger?.error(
        message,
        stackTrace: stackTrace,
        context: {'errorType': '${error.runtimeType}'},
      );

  /// Runs [write] if the session is still the one that started the request.
  /// A failing write is logged and never fails the request.
  Future<bool> _write(int started, Future<void> Function() write) async {
    if (generation() != started) return false;
    try {
      await write();
      return true;
    } on Object catch (error, stackTrace) {
      _logFailure('$label cache write failed', error, stackTrace);
      return false;
    }
  }
}
```

Before writing it, diff the `watch` body against `lib/features/items/data/cached_item_repository.dart` (lines `Stream<Cached<Item>> watch` to the end of that method): only the listed substitutions and the rename of the local `fetch` function to `refetch` (the parameter is now called `fetch`) may differ.

- [ ] **Step 5: Run the tests**

Run: `flutter test --no-pub test/core/storage/read_cache_test.dart`
Expected: all pass. If `LogEntry` has no `message`/`context` getters under those names, read `lib/core/logging/log_entry.dart` and use its field names (the assertions stay the same in meaning).

- [ ] **Step 6: Analyze and commit**

```powershell
dart format lib/core/storage/read_cache.dart test/core/storage/read_cache_test.dart test/support/memory_read_cache_store.dart; flutter analyze --fatal-infos --fatal-warnings; dart run tool/check_architecture.dart
git add lib/core/storage/read_cache.dart test/core/storage/read_cache_test.dart test/support/memory_read_cache_store.dart
git commit -m "feat(storage): ReadCache, the shared stale-while-revalidate cache" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Items on `ReadCache` (behavior unchanged)

**Files:**
- Modify: `lib/features/items/data/local/items_dao.dart`
- Modify: `lib/features/items/data/cached_item_repository.dart`
- Modify (renames only): `test/features/items/items_dao_test.dart`, `test/features/items/cached_item_repository_test.dart`, `test/features/items/items_cache_wiring_test.dart`, and any other file the grep in Step 1 lists.

**Interfaces:**
- Consumes: `ReadCacheStore<T>`, `ReadCache<T>`, `StoredRow<T>` (Task 2).
- Produces: `ItemsDao implements ReadCacheStore<Item>` with `readRow`, `watchRow`, `saveRow`, `deleteRow` (replacing `readItem`, `watchItem`, `saveItem`, `deleteItem`); `CachedItemRepository` with the same constructor (`remote`, `dao`, `freshness`, `generation`, `logger`, `now`) and public API (`cacheKey`, `readCachedFirstPage`, `freshness`, `watch`, `list`, `get`, `create`, `update`, `delete`).

- [ ] **Step 1: Find every use of the old names**

```powershell
git grep -n -E "readItem|watchItem|saveItem|deleteItem|CachedItem\b" -- lib test integration_test
```

- [ ] **Step 2: Rename in the tests first**

In every test file listed, replace `.readItem(` → `.readRow(`, `.watchItem(` → `.watchRow(`, `.saveItem(` → `.saveRow(`, `.deleteItem(` → `.deleteRow(`. In `_ThrowingDao` (`cached_item_repository_test.dart`), rename the overridden methods the same way and change any `CachedItem` type to `StoredRow<Item>` (import `package:flutter_bedrock/core/storage/read_cache.dart`); where it reads a row's `item` field, read `value`. Change no `expect` line.

- [ ] **Step 3: Run the Items tests to see them fail**

Run: `flutter test --no-pub test/features/items`
Expected: compile errors for the renamed methods.

- [ ] **Step 4: Make `ItemsDao` a `ReadCacheStore<Item>`**

In `items_dao.dart`:
- add `import 'package:flutter_bedrock/core/storage/read_cache.dart';`
- delete `typedef CachedItem = ({Item item, DateTime cachedAt});`
- class header: `class ItemsDao extends DatabaseAccessor<AppDatabase> with _$ItemsDaoMixin implements ReadCacheStore<Item> {`
- add `@override` to `saveFirstPage`, `readFirstPage`, `clearListOrders`
- replace the row methods and `_cached` with:

```dart
  @override
  Future<StoredRow<Item>?> readRow(String id) =>
      _byId(id).getSingleOrNull().then(_stored);

  @override
  Stream<StoredRow<Item>?> watchRow(String id) =>
      _byId(id).watchSingleOrNull().map(_stored);

  @override
  Future<void> saveRow(Item value, DateTime now) async {
    await into(itemRecords).insertOnConflictUpdate(_record(value, now));
  }

  @override
  Future<void> deleteRow(String id) async {
    await (delete(itemRecords)..where((r) => r.id.equals(id))).go();
  }
```

```dart
  static StoredRow<Item>? _stored(ItemRecord? row) =>
      row == null ? null : (value: _item(row), cachedAt: row.cachedAt);
```

Keep the existing doc comments on the moved methods.

- [ ] **Step 5: Make `CachedItemRepository` delegate**

Replace the body of `cached_item_repository.dart` with:

```dart
import 'dart:async';

import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/core/storage/freshness.dart';
import 'package:flutter_bedrock/core/storage/read_cache.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/data/local/items_dao.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';

/// Items through [remote], keeping page 1 of each query and every fetched
/// item in the local database through [ReadCache] (docs/local-persistence.md).
/// Writes stay online; a successful one updates the rows and forgets cached
/// pages.
class CachedItemRepository implements ItemRepository {
  CachedItemRepository({
    required this.remote,
    required this.dao,
    required this.freshness,
    required this.generation,
    this.logger,
    DateTime Function()? now,
  }) : _cache = ReadCache<Item>(
         store: dao,
         freshness: freshness,
         generation: generation,
         label: 'Items',
         logger: logger,
         now: now,
       );

  final ItemRepository remote;
  final ItemsDao dao;
  final FreshnessPolicy freshness;

  /// The session generation (`SessionManager.generation`, or a constant with
  /// auth off). A response is written only if it is unchanged, so a request
  /// from an earlier session never fills the next one's cache.
  final int Function() generation;

  final AppLogger? logger;
  final ReadCache<Item> _cache;

  /// The query's URL parameters sorted by key, e.g. `q=lamp&status=active`.
  static String cacheKey(ItemQuery query) =>
      ReadCache.keyOf(ItemQuery.codec.encode(query));

  /// A failing read is logged and returns null, so it never fails the list.
  Future<CachedPage<Item>?> readCachedFirstPage(ItemQuery query) =>
      _cache.readFirstPage(cacheKey(query));

  @override
  FutureResult<PageSlice<Item>> list(
    ItemQuery query, {
    required int page,
    required int pageSize,
  }) => _cache.list(
    cacheKey(query),
    page: page,
    fetch: () => remote.list(query, page: page, pageSize: pageSize),
  );

  @override
  FutureResult<Item> get(String id) =>
      _cache.get(id, fetch: () => remote.get(id));

  @override
  FutureResult<Item> create(ItemDraft draft) =>
      _cache.saved(() => remote.create(draft));

  @override
  FutureResult<Item> update(String id, ItemDraft draft) =>
      _cache.saved(() => remote.update(id, draft));

  @override
  FutureResult<void> delete(String id) =>
      _cache.deleted(id, () => remote.delete(id));

  /// The item from the database, fetched again unless fresh
  /// ([ReadCache.watch]).
  Stream<Cached<Item>> watch(String id) =>
      _cache.watch(id, fetch: () => remote.get(id));
}
```

Remove the `dart:async` import if `analyze` reports it unused.

- [ ] **Step 6: Run the tests**

Run: `flutter test --no-pub test/features/items test/core test/app`
Expected: all pass with no `expect` changed (`git diff -U0 -- test | Select-String "expect"` shows only renamed method calls inside expect lines, if any).

- [ ] **Step 7: Analyze and commit**

```powershell
dart format lib test; flutter analyze --fatal-infos --fatal-warnings; dart run tool/check_architecture.dart
git add -A lib/features/items test integration_test
git commit -m "refactor(items): CachedItemRepository delegates to ReadCache" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: `AppSavedDataBanner` in the shared library

**Files:**
- Move: `lib/features/items/presentation/widgets/saved_data_banner.dart` → `lib/shared/widgets/feedback/app_saved_data_banner.dart`
- Move: `test/features/items/saved_data_banner_test.dart` → `test/shared/widgets/feedback/app_saved_data_banner_test.dart`
- Modify: `lib/features/items/presentation/screens/items_screen.dart`, `item_detail_screen.dart`, `lib/catalog/catalog_examples.dart`, `docs/component-inventory.md`, `docs/local-persistence.md` (the `SavedDataBanner` mention)

**Interfaces:**
- Produces: `AppSavedDataBanner({required DateTime? cachedAt, required AppException? revalidateError, required VoidCallback onRetry})` at `package:flutter_bedrock/shared/widgets/feedback/app_saved_data_banner.dart`.

- [ ] **Step 1: Move the test and point it at the new widget**

```powershell
New-Item -ItemType Directory -Force test/shared/widgets/feedback | Out-Null; git mv test/features/items/saved_data_banner_test.dart test/shared/widgets/feedback/app_saved_data_banner_test.dart
```

In the moved test: import `package:flutter_bedrock/shared/widgets/feedback/app_saved_data_banner.dart` instead of the Items path, replace `SavedDataBanner(` with `AppSavedDataBanner(`, and change `import '../../support/pump_app.dart';` to `import '../../../support/pump_app.dart';`.

- [ ] **Step 2: Run it to see it fail**

Run: `flutter test --no-pub test/shared/widgets/feedback/app_saved_data_banner_test.dart`
Expected: compile error, the file does not exist.

- [ ] **Step 3: Move the widget**

```powershell
git mv lib/features/items/presentation/widgets/saved_data_banner.dart lib/shared/widgets/feedback/app_saved_data_banner.dart
```

Rename the class and constructor to `AppSavedDataBanner`. Keep the doc comment, add `/// Shared so generated `--cached` features can use it (docs/generators.md).` as its last line. In `items_screen.dart` and `item_detail_screen.dart`, import the new path and rename the two uses. If `lib/features/items/presentation/widgets/` is now empty, git drops it.

- [ ] **Step 4: Catalog and inventory**

In `lib/catalog/catalog_examples.dart`, in `case CatalogSection.feedback:` right after `const OnlineStatusScope(isOnline: false, child: AppOfflineBanner()),`, add:

```dart
          AppSavedDataBanner(
            cachedAt: DateTime.now().subtract(const Duration(hours: 2)),
            revalidateError: const NetworkException('offline'),
            onRetry: () {},
          ),
```

and the imports `package:flutter_bedrock/core/error/app_exception.dart` (if absent) and `package:flutter_bedrock/shared/widgets/feedback/app_saved_data_banner.dart`. In `docs/component-inventory.md`, change the Feedback row to `| Feedback | AppBanner, AppOfflineBanner, AppSavedDataBanner, showAppSnackBar, AppProgressIndicator, AppLoadingIndicator | ... |` (keep the third column). In `docs/local-persistence.md` replace `` `SavedDataBanner` `` with `` `AppSavedDataBanner` (`lib/shared/widgets/feedback/`) ``.

- [ ] **Step 5: Run the tests**

Run: `flutter test --no-pub test/shared test/features/items test/catalog`
Expected: pass (if `test/catalog` does not exist, drop it from the command).

- [ ] **Step 6: Analyze and commit**

```powershell
dart format lib test; flutter analyze --fatal-infos --fatal-warnings; dart run tool/check_architecture.dart; dart run tool/check_design_tokens.dart
git add -A lib test docs/component-inventory.md docs/local-persistence.md
git commit -m "refactor(shared): promote the saved-data banner to AppSavedDataBanner" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Database anchors

**Files:**
- Modify: `lib/app/database/app_database.dart`
- Modify: `tool/generator/wiring.dart`
- Test: `test/tool/generator_anchors_test.dart`
- Modify: `docs/generators.md` (Anchors table)

**Interfaces:**
- Produces (in `wiring.dart`): `const appDatabaseFile = 'lib/app/database/app_database.dart';`, `const databaseTablesAnchor = '// bedrock:anchor database-tables';`, `const databaseDaosAnchor = '// bedrock:anchor database-daos';`, `const migrationStepsAnchor = '// bedrock:anchor migration-steps';`, and `const Map<String, List<String>> anchors` (file → its markers, each exactly once).

- [ ] **Step 1: Update the anchors test for several markers per file**

Replace the loop in `test/tool/generator_anchors_test.dart` with:

```dart
void main() {
  for (final MapEntry(key: file, value: markers) in anchors.entries) {
    for (final marker in markers) {
      test('$file contains "$marker" exactly once', () {
        final hits = File(
          file,
        ).readAsLinesSync().where((line) => line.trim() == marker);
        expect(
          hits,
          hasLength(1),
          reason:
              'tool/generate.dart inserts code above this marker; restore it.',
        );
      });
    }
  }
}
```

- [ ] **Step 2: Change the map and add the database anchors**

In `tool/generator/wiring.dart`, below `routePolicyFile`:

```dart
const appDatabaseFile = 'lib/app/database/app_database.dart';
const databaseTablesAnchor = '// bedrock:anchor database-tables';
const databaseDaosAnchor = '// bedrock:anchor database-daos';
const migrationStepsAnchor = '// bedrock:anchor migration-steps';
```

and replace `anchors`:

```dart
/// Every anchored file and the markers it must contain exactly once.
const Map<String, List<String>> anchors = {
  routesFile: [routeConstantsAnchor],
  routerFile: [routesAnchor],
  routePolicyFile: [routePoliciesAnchor],
  appDatabaseFile: [
    databaseTablesAnchor,
    databaseDaosAnchor,
    migrationStepsAnchor,
  ],
};
```

Run `git grep -n "anchors\[" -- tool test` and fix any other reader of the map.

- [ ] **Step 3: Run the anchors test to see it fail**

Run: `flutter test --no-pub test/tool/generator_anchors_test.dart`
Expected: the three `app_database.dart` cases fail.

- [ ] **Step 4: Add the markers to `app_database.dart`**

```dart
@DriftDatabase(
  tables: [
    CacheEntries,
    ItemRecords,
    ItemLists,
    ItemListEntries,
    // `tool/generate.dart feature --cached|--local` inserts its tables above
    // the anchor; keep it (docs/generators.md).
    // bedrock:anchor database-tables
  ],
  daos: [
    ItemsDao,
    // bedrock:anchor database-daos
  ],
)
```

and in `migration`:

```dart
    onUpgrade: stepByStep(
      from1To2: (m, schema) async {
        await m.createTable(schema.itemRecords);
        await m.createTable(schema.itemLists);
        await m.createTable(schema.itemListEntries);
      },
      // bedrock:anchor migration-steps
    ),
```

- [ ] **Step 5: Prove nothing generated changed**

```powershell
dart format lib/app/database/app_database.dart; dart run build_runner build --delete-conflicting-outputs; dart run drift_dev make-migrations; git status --short
```

Expected: only `app_database.dart`, `wiring.dart` and the test are modified (no `.g.dart`, steps or schema changes). If `dart format` collapsed a list onto one line and moved a marker, keep the trailing commas so each marker stays on its own line.

- [ ] **Step 6: Docs, tests, commit**

In `docs/generators.md` Anchors table add `| lib/app/router/route_policy.dart | // bedrock:anchor route-policies |` if missing, and rows for `lib/app/database/app_database.dart` with each of the three markers.

```powershell
flutter test --no-pub test/tool test/drift test/app; flutter analyze --fatal-infos --fatal-warnings
git add lib/app/database/app_database.dart tool/generator/wiring.dart test/tool/generator_anchors_test.dart docs/generators.md
git commit -m "feat(generator): database anchors in AppDatabase" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Pure database edits for the generator

**Files:**
- Create: `tool/generator/database.dart`
- Test: `test/tool/generator_database_test.dart`

**Interfaces:**
- Consumes: `insertAtAnchor`, `addImport` (`wiring.dart`), `GeneratorException` (`plan.dart`), anchor constants (Task 5).
- Produces:
  - `int currentSchemaVersion(String source, {required String file})`: the `N` of the single `int get schemaVersion => N;`; throws `GeneratorException` unless it matches exactly once.
  - `String addDatabaseFeature(String source, {required String file, required List<String> imports, required List<String> tables, required String dao, bool includeStep = true})`: adds imports, inserts `tables` (in order) above `databaseTablesAnchor`, `dao` above `databaseDaosAnchor`, raises the version by one and (when `includeStep`) inserts the step creating `tables` in order above `migrationStepsAnchor`.
  - `String migrationStep(int from, List<String> tables)`: the step source.
  - `void checkDatabaseNames(Directory root, Iterable<String> classNames)`: throws `GeneratorException` when `class <Name>` exists in any `.dart` file under `root/lib` (including `.g.dart`).

- [ ] **Step 1: Write the failing tests**

`test/tool/generator_database_test.dart`:

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/generator/database.dart';
import '../../tool/generator/plan.dart';
import '../../tool/generator/wiring.dart';

const _source = '''
import 'package:drift/drift.dart';
import 'package:my_app/app/database/cache_entries.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    CacheEntries,
    // bedrock:anchor database-tables
  ],
  daos: [
    // bedrock:anchor database-daos
  ],
)
class AppDatabase extends _\$AppDatabase {
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: stepByStep(
      from1To2: (m, schema) async {},
      // bedrock:anchor migration-steps
    ),
  );
}
''';

void main() {
  test('currentSchemaVersion reads the single version line', () {
    expect(currentSchemaVersion(_source, file: 'f'), 2);
  });

  test('currentSchemaVersion refuses a missing or repeated line', () {
    expect(
      () => currentSchemaVersion('class A {}', file: 'f'),
      throwsA(isA<GeneratorException>()),
    );
    expect(
      () => currentSchemaVersion(
        '$_source\nint get schemaVersion => 3;',
        file: 'f',
      ),
      throwsA(isA<GeneratorException>()),
    );
  });

  test('addDatabaseFeature adds tables, dao, version and step', () {
    final result = addDatabaseFeature(
      _source,
      file: 'f',
      imports: [
        "import 'package:my_app/features/notes/data/local/notes_table.dart';",
        "import 'package:my_app/features/notes/data/local/notes_dao.dart';",
      ],
      tables: ['NoteRecords', 'NoteTags'],
      dao: 'NotesDao',
    );
    expect(result, contains('    NoteRecords,\n    NoteTags,\n    // bedrock:anchor database-tables'));
    expect(result, contains('    NotesDao,\n    // bedrock:anchor database-daos'));
    expect(result, contains('int get schemaVersion => 3;'));
    expect(
      result,
      contains(
        '      from2To3: (m, schema) async {\n'
        '        await m.createTable(schema.noteRecords);\n'
        '        await m.createTable(schema.noteTags);\n'
        '      },\n'
        '      // bedrock:anchor migration-steps',
      ),
    );
    expect(
      result,
      contains(
        "import 'package:my_app/features/notes/data/local/notes_dao.dart';",
      ),
    );
  });

  test('includeStep: false leaves the steps alone', () {
    final result = addDatabaseFeature(
      _source,
      file: 'f',
      imports: const [],
      tables: ['NoteRecords'],
      dao: 'NotesDao',
      includeStep: false,
    );
    expect(result, contains('int get schemaVersion => 3;'));
    expect(result, isNot(contains('from2To3')));
  });

  test('a missing database anchor is refused', () {
    expect(
      () => addDatabaseFeature(
        _source.replaceFirst('// bedrock:anchor database-daos', ''),
        file: 'f',
        imports: const [],
        tables: ['NoteRecords'],
        dao: 'NotesDao',
      ),
      throwsA(isA<GeneratorException>()),
    );
  });

  test('checkDatabaseNames refuses an existing class, also in .g.dart', () {
    final root = Directory.systemTemp.createTempSync('bedrock-db-names-');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/lib/app/x.g.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('class NoteRecord extends DataClass {}');
    expect(
      () => checkDatabaseNames(root, ['NoteRecord']),
      throwsA(isA<GeneratorException>()),
    );
    expect(() => checkDatabaseNames(root, ['NoteRecords']), returnsNormally);
  });

  test('the anchors constants match the markers', () {
    expect(anchors[appDatabaseFile], [
      databaseTablesAnchor,
      databaseDaosAnchor,
      migrationStepsAnchor,
    ]);
  });
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `flutter test --no-pub test/tool/generator_database_test.dart`
Expected: compile error, `database.dart` does not exist.

- [ ] **Step 3: Write `database.dart`**

```dart
import 'dart:io';

import 'plan.dart';
import 'wiring.dart';

final _schemaVersion = RegExp(r'int get schemaVersion => (\d+);');

/// The `N` of the single `int get schemaVersion => N;` in [source].
int currentSchemaVersion(String source, {required String file}) {
  final matches = _schemaVersion.allMatches(source).toList();
  if (matches.length != 1) {
    throw GeneratorException(
      '$file must contain "int get schemaVersion => <number>;" exactly once '
      '(found ${matches.length}).',
    );
  }
  return int.parse(matches.single.group(1)!);
}

/// The `stepByStep` argument creating [tables] (class names, in order).
String migrationStep(int from, List<String> tables) => [
  'from${from}To${from + 1}: (m, schema) async {',
  for (final table in tables)
    '  await m.createTable(schema.${table[0].toLowerCase()}${table.substring(1)});',
  '},',
].join('\n');

/// Adds a feature's tables and DAO to `AppDatabase` and raises its schema
/// version by one. With [includeStep], also inserts the migration step.
String addDatabaseFeature(
  String source, {
  required String file,
  required List<String> imports,
  required List<String> tables,
  required String dao,
  bool includeStep = true,
}) {
  final version = currentSchemaVersion(source, file: file);
  var result = source;
  for (final line in imports) {
    result = addImport(result, line);
  }
  result = insertAtAnchor(
    result,
    anchor: databaseTablesAnchor,
    file: file,
    snippet: tables.map((table) => '$table,').join('\n'),
  );
  result = insertAtAnchor(
    result,
    anchor: databaseDaosAnchor,
    file: file,
    snippet: '$dao,',
  );
  result = result.replaceFirst(
    _schemaVersion,
    'int get schemaVersion => ${version + 1};',
  );
  if (includeStep) {
    result = insertAtAnchor(
      result,
      anchor: migrationStepsAnchor,
      file: file,
      snippet: migrationStep(version, tables),
    );
  }
  return result;
}

/// Throws [GeneratorException] when any of [classNames] is already declared
/// under `lib/` (generated files included).
void checkDatabaseNames(Directory root, Iterable<String> classNames) {
  final lib = Directory('${root.path}/lib');
  if (!lib.existsSync()) return;
  final patterns = {
    for (final name in classNames) name: RegExp('\\bclass\\s+$name\\b'),
  };
  for (final file in lib.listSync(recursive: true).whereType<File>()) {
    if (!file.path.endsWith('.dart')) continue;
    final source = file.readAsStringSync();
    for (final MapEntry(key: name, value: pattern) in patterns.entries) {
      if (pattern.hasMatch(source)) {
        throw GeneratorException(
          'A class named $name already exists (${file.path}). '
          'Choose other feature names.',
        );
      }
    }
  }
}
```

- [ ] **Step 4: Run the tests**

Run: `flutter test --no-pub test/tool/generator_database_test.dart`
Expected: pass. If the indentation assertions fail, check `insertAtAnchor` indents each snippet line by the anchor's indent (it does: `'$indent$line'`); fix the snippet, not the assertions.

- [ ] **Step 5: Commit**

```powershell
dart format tool test/tool; flutter analyze --fatal-infos --fatal-warnings
git add tool/generator/database.dart test/tool/generator_database_test.dart
git commit -m "feat(generator): AppDatabase edits for database modes" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: Modes, overlays and post-write commands

**Files:**
- Modify: `tool/generate.dart`, `tool/generator/plan.dart`, `tool/generator/names.dart`
- Test: `test/tool/generate_test.dart`

**Interfaces:**
- Consumes: `renderTemplates`, `featurePlaceholders`.
- Produces:
  - `enum FeatureMode { plain, cached, local }`
  - `({String plural, String singular, FeatureMode mode}) parseFeatureArgs(List<String> args)`: `args` after `feature`; throws `FormatException(usage)` on a wrong count, an unknown flag or both flags.
  - `generateFeature(Directory root, String plural, String singular, {Directory? templates, FeatureMode mode = FeatureMode.plain})`
  - `Map<String, String> renderFeatureTemplates(Directory templateRoot, Map<String, String> values, FeatureMode mode)`
  - `GenerationPlan.commands`: `List<List<String>>`, default `const []`, run after writing and before `dart format`.
  - New placeholders: `singularCamel`, `singularKebab`, `pluralSentence` (e.g. `priceList`, `price-list`, `Price lists`).

- [ ] **Step 1: Write the failing tests**

Add to `test/tool/generate_test.dart` (import `../../tool/generator/database.dart`; add `appDatabaseFile` to the list copied by `fakeProject`):

```dart
  group('parseFeatureArgs', () {
    test('accepts names with an optional single mode flag', () {
      expect(parseFeatureArgs(['a_items', 'a_item']).mode, FeatureMode.plain);
      expect(
        parseFeatureArgs(['a_items', 'a_item', '--cached']).mode,
        FeatureMode.cached,
      );
      expect(
        parseFeatureArgs(['a_items', 'a_item', '--local']).mode,
        FeatureMode.local,
      );
    });

    test('refuses both flags, unknown flags and wrong counts', () {
      for (final args in [
        ['a_items', 'a_item', '--cached', '--local'],
        ['a_items', 'a_item', '--offline'],
        ['a_items'],
        ['a_items', 'a_item', 'extra'],
      ]) {
        expect(() => parseFeatureArgs(args), throwsFormatException);
      }
    });
  });

  test('plain feature edits no database file and runs no commands', () {
    final plan = generateFeature(
      fakeProject(),
      'bedrock_probe_orders',
      'bedrock_probe_order',
      templates: templates,
    );
    expect(plan.modified.containsKey(appDatabaseFile), isFalse);
    expect(plan.commands, isEmpty);
  });

  test('an overlay file replaces the base file at the same path', () {
    final root = Directory.systemTemp.createTempSync('bedrock-overlay-');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/feature/a/__plural__.txt.tmpl')
      ..createSync(recursive: true)
      ..writeAsStringSync('base {{plural}}');
    File('${root.path}/feature/a/keep.txt.tmpl')
      ..createSync(recursive: true)
      ..writeAsStringSync('keep');
    File('${root.path}/feature_cached/a/__plural__.txt.tmpl')
      ..createSync(recursive: true)
      ..writeAsStringSync('cached {{plural}}');
    final rendered = renderFeatureTemplates(root, {
      'plural': 'notes',
    }, FeatureMode.cached);
    expect(rendered, {'a/notes.txt': 'cached notes', 'a/keep.txt': 'keep'});
  });
```

- [ ] **Step 2: Run them to see them fail**

Run: `flutter test --no-pub test/tool/generate_test.dart`
Expected: compile errors (`parseFeatureArgs`, `FeatureMode`, `commands`, `renderFeatureTemplates`).

- [ ] **Step 3: `GenerationPlan.commands`**

In `plan.dart`, add the field:

```dart
  const GenerationPlan({
    required this.created,
    required this.modified,
    required this.nextSteps,
    this.commands = const [],
  });
```

```dart
  /// Commands run after writing, in order, before `dart format` (for
  /// example build_runner). A failure stops the rest.
  final List<List<String>> commands;
```

- [ ] **Step 4: Placeholders**

In `featurePlaceholders` (`names.dart`) add:

```dart
    'singularCamel': camelCase(singular),
    'singularKebab': kebabCase(singular),
    'pluralSentence': sentenceCase(words(plural)),
```

- [ ] **Step 5: Modes, parsing and overlays in `generate.dart`**

```dart
const usage =
    'Usage: dart run tool/generate.dart feature <plural> <singular> '
    '[--cached | --local] | component <name>';

/// What a generated feature stores locally (docs/generators.md).
enum FeatureMode { plain, cached, local }

/// Parses the arguments after `feature`.
({String plural, String singular, FeatureMode mode}) parseFeatureArgs(
  List<String> args,
) => switch (args) {
  [final plural, final singular] when !plural.startsWith('-') &&
      !singular.startsWith('-') =>
    (plural: plural, singular: singular, mode: FeatureMode.plain),
  [final plural, final singular, '--cached'] when !plural.startsWith('-') =>
    (plural: plural, singular: singular, mode: FeatureMode.cached),
  [final plural, final singular, '--local'] when !plural.startsWith('-') =>
    (plural: plural, singular: singular, mode: FeatureMode.local),
  _ => throw const FormatException(usage),
};

/// Base feature templates with the mode's overlay on top: an overlay file
/// replaces the base file at the same output path. `--local` drops the
/// sample repository and its test.
Map<String, String> renderFeatureTemplates(
  Directory templateRoot,
  Map<String, String> values,
  FeatureMode mode,
) {
  final base = renderTemplates(
    Directory('${templateRoot.path}/feature'),
    values,
  );
  if (mode == FeatureMode.plain) return base;
  final plural = values['plural'];
  final dropped = {
    if (mode == FeatureMode.local) ...{
      'lib/features/$plural/data/sample_${plural}_repository.dart',
      'test/features/$plural/${plural}_repository_test.dart',
    },
  };
  return {
    for (final MapEntry(:key, :value) in base.entries)
      if (!dropped.contains(key)) key: value,
    ...renderTemplates(
      Directory('${templateRoot.path}/feature_${mode.name}'),
      values,
    ),
  };
}
```

In `generateFeature`, add the `{FeatureMode mode = FeatureMode.plain}` named parameter and replace the `renderTemplates(Directory('${...}/feature'), values)` call with `renderFeatureTemplates(_templateRoot(root, templates), values, mode)`. Mode-specific wiring comes in Tasks 8 and 9; for now `mode` only selects templates.

In `main`:

```dart
    plan = switch (args) {
      ['feature', ...final rest] => () {
        final parsed = parseFeatureArgs(rest);
        return generateFeature(
          root,
          parsed.plural,
          parsed.singular,
          mode: parsed.mode,
        );
      }(),
      ['component', final name] => generateComponent(root, name),
      _ => throw const FormatException(usage),
    };
```

- [ ] **Step 6: Run the commands after writing**

Replace `_run` and the post-write part of `main`:

```dart
enum _Outcome { ok, missing, failed }

/// Runs a follow-up command.
Future<_Outcome> _run(String executable, List<String> arguments) async {
  final command = [executable, ...arguments].join(' ');
  final ProcessResult result;
  try {
    result = await Process.run(executable, arguments, runInShell: true);
  } on ProcessException {
    stdout.writeln('Could not start $executable.');
    return _Outcome.missing;
  }
  if (isCommandNotFound(result.exitCode, '${result.stderr}')) {
    stdout.writeln('$executable is not on PATH.');
    return _Outcome.missing;
  }
  if (result.exitCode != 0) {
    stderr
      ..writeln('"$command" failed; the generated files were already written.')
      ..write(result.stdout)
      ..write(result.stderr);
    return _Outcome.failed;
  }
  return _Outcome.ok;
}
```

```dart
  writePlan(root, plan);
  for (final path in plan.created.keys) {
    stdout.writeln('created   $path');
  }
  for (final path in plan.modified.keys) {
    stdout.writeln('modified  $path');
  }
  var ok = true;
  for (final (index, command) in plan.commands.indexed) {
    stdout.writeln('> ${command.join(' ')}');
    final outcome = await _run(command.first, command.sublist(1));
    if (outcome == _Outcome.ok) continue;
    ok = outcome == _Outcome.missing && ok;
    stdout.writeln(
      '\nRun these yourself, in order, then dart format and flutter gen-l10n:',
    );
    for (final rest in plan.commands.skip(index)) {
      stdout.writeln('  ${rest.join(' ')}');
    }
    stdout.writeln(
      'To undo the generation instead, revert the files listed above with git.',
    );
    break;
  }
  final format = await _run('dart', ['format', ...plan.dartFiles]);
  if (format == _Outcome.missing) {
    stdout.writeln('Run it yourself: dart format ${plan.dartFiles.join(' ')}');
  }
  ok = format != _Outcome.failed && ok;
  if (plan.modified.keys.any((path) => path.endsWith('.arb'))) {
    final l10n = await _run('flutter', ['gen-l10n']);
    if (l10n == _Outcome.missing) {
      stdout.writeln('Run it yourself: flutter gen-l10n');
    }
    ok = l10n != _Outcome.failed && ok;
  }
  stdout.writeln('\nNext steps:');
  for (final (index, step) in plan.nextSteps.indexed) {
    stdout.writeln('${index + 1}. $step');
  }
  if (!ok) exitCode = 1;
```

A failed database command sets exit code 1; a missing executable keeps exit code 0 (as today) but prints the remaining commands.

- [ ] **Step 7: Run all generator tests**

Run: `flutter test --no-pub test/tool`
Expected: pass. The existing plain-mode tests prove the output is unchanged; add one more assertion to the first test in the file: `expect(plan.created.keys, isNot(contains(contains('/local/'))));`.

- [ ] **Step 8: Commit**

```powershell
dart format tool test/tool; flutter analyze --fatal-infos --fatal-warnings
git add tool test/tool
git commit -m "feat(generator): feature modes, template overlays and post-write commands" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: `--cached`

**Files:**
- Create: `tool/templates/feature_cached/lib/features/__plural__/data/local/__plural___tables.dart.tmpl`
- Create: `tool/templates/feature_cached/lib/features/__plural__/data/local/__plural___dao.dart.tmpl`
- Create: `tool/templates/feature_cached/lib/features/__plural__/data/cached___plural___repository.dart.tmpl`
- Create: `tool/templates/feature_cached/lib/features/__plural__/presentation/__plural___controller.dart.tmpl`
- Create: `tool/templates/feature_cached/lib/features/__plural__/presentation/__plural___screen.dart.tmpl`
- Create: `tool/templates/feature_cached/test/features/__plural__/__plural___dao_test.dart.tmpl`
- Create: `tool/templates/feature_cached/test/features/__plural__/cached___plural___repository_test.dart.tmpl`
- Create: `tool/templates/feature_cached/test/features/__plural__/__plural___screen_test.dart.tmpl`
- Modify: `tool/generate.dart`
- Test: `test/tool/generate_test.dart`

**Interfaces:**
- Consumes: `ReadCache`, `ReadCacheStore`, `StoredRow` (Task 2); `MemoryReadCacheStore` (Task 2, via `../../support/memory_read_cache_store.dart`); `AppSavedDataBanner` (Task 4); `addDatabaseFeature`, `checkDatabaseNames`, `currentSchemaVersion` (Task 6); `FeatureMode`, `renderFeatureTemplates`, `GenerationPlan.commands` (Task 7); Task 1 rulings.
- Produces: for `<plural> <singular>`, classes `{{Singular}}Records`, `{{Singular}}Lists`, `{{Singular}}ListEntries` (data classes `{{Singular}}Record`, `{{Singular}}List`, `{{Singular}}ListEntry`), `{{Plural}}Dao` (getter `{{pluralCamel}}Dao` on `AppDatabase`), `Cached{{Plural}}Repository`, `{{pluralCamel}}FreshnessProvider`. Constant `databaseCommands` (`List<List<String>>`) in `generate.dart`, reused by Task 9.

- [ ] **Step 1: Write the failing generator test**

Add to `test/tool/generate_test.dart`:

```dart
  test('--cached adds the cache and wires the database', () {
    final root = fakeProject();
    final version = currentSchemaVersion(
      File('${root.path}/$appDatabaseFile').readAsStringSync(),
      file: appDatabaseFile,
    );
    final plan = generateFeature(
      root,
      'bedrock_probe_orders',
      'bedrock_probe_order',
      templates: templates,
      mode: FeatureMode.cached,
    );
    const lib = 'lib/features/bedrock_probe_orders';
    expect(plan.created.keys, containsAll([
      '$lib/data/local/bedrock_probe_orders_tables.dart',
      '$lib/data/local/bedrock_probe_orders_dao.dart',
      '$lib/data/cached_bedrock_probe_orders_repository.dart',
      '$lib/data/sample_bedrock_probe_orders_repository.dart',
      'test/features/bedrock_probe_orders/bedrock_probe_orders_dao_test.dart',
      'test/features/bedrock_probe_orders/cached_bedrock_probe_orders_repository_test.dart',
    ]));
    expect(
      plan.created['$lib/presentation/bedrock_probe_orders_screen.dart'],
      contains('AppSavedDataBanner('),
    );
    final all = plan.created.values.join('\n');
    expect(all, isNot(contains('{{')));

    final database = plan.modified[appDatabaseFile]!;
    expect(database, contains('int get schemaVersion => ${version + 1};'));
    for (final name in [
      'BedrockProbeOrderRecords,',
      'BedrockProbeOrderLists,',
      'BedrockProbeOrderListEntries,',
      'BedrockProbeOrdersDao,',
    ]) {
      expect(database, contains(name));
    }
    expect(
      database,
      contains(
        "import 'package:my_app/features/bedrock_probe_orders/data/local/bedrock_probe_orders_dao.dart';",
      ),
    );
    expect(plan.commands, databaseCommands);
    expect(plan.nextSteps, contains(contains('cache keeps working')));
  });

  test('--cached refuses a table class that already exists', () {
    final root = fakeProject();
    File('${root.path}/lib/x.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('class BedrockProbeOrderRecords {}');
    expectRefusal(
      root,
      () => generateFeature(
        root,
        'bedrock_probe_orders',
        'bedrock_probe_order',
        templates: templates,
        mode: FeatureMode.cached,
      ),
    );
  });

  test('--cached refuses a missing database anchor', () {
    final root = fakeProject();
    editFile(
      root,
      appDatabaseFile,
      (s) => s.replaceFirst(databaseTablesAnchor, ''),
    );
    expectRefusal(
      root,
      () => generateFeature(
        root,
        'bedrock_probe_orders',
        'bedrock_probe_order',
        templates: templates,
        mode: FeatureMode.cached,
      ),
    );
  });
```

If Task 1 ruled `PRIMARY`, also assert `expect(database, contains('from${version}To${version + 1}: (m, schema) async {'));` and that `schema.bedrockProbeOrderRecords` and `schema.bedrockProbeOrderLists` appear before `schema.bedrockProbeOrderListEntries`.

- [ ] **Step 2: Run it to see it fail**

Run: `flutter test --no-pub test/tool/generate_test.dart`
Expected: FAIL (`databaseCommands` undefined; no overlay templates).

- [ ] **Step 3: Tables template**

`.../data/local/__plural___tables.dart.tmpl`:

```dart
import 'package:drift/drift.dart';

/// One row per {{singularWords}} the app has fetched.
class {{Singular}}Records extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();

  /// When this row was written, for freshness and pruning.
  DateTimeColumn get cachedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// One row per cached list query (its first page), so an empty result is
/// cached too.
class {{Singular}}Lists extends Table {
  TextColumn get queryKey => text()();
  IntColumn get total => integer()();
  DateTimeColumn get cachedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {queryKey};
}

/// The order of the {{pluralWords}} on a cached first page.
class {{Singular}}ListEntries extends Table {
  TextColumn get queryKey => text().references(
    {{Singular}}Lists,
    #queryKey,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get position => integer()();
  TextColumn get itemId => text().references(
    {{Singular}}Records,
    #id,
    onDelete: KeyAction.cascade,
  )();

  @override
  Set<Column<Object>> get primaryKey => {queryKey, position};
}
```

- [ ] **Step 4: DAO template**

`.../data/local/__plural___dao.dart.tmpl`:

```dart
import 'package:drift/drift.dart';
import 'package:{{package}}/app/database/app_database.dart';
import 'package:{{package}}/core/state/paged_list.dart';
import 'package:{{package}}/core/storage/cached.dart';
import 'package:{{package}}/core/storage/read_cache.dart';
import 'package:{{package}}/features/{{plural}}/data/local/{{plural}}_tables.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

part '{{plural}}_dao.g.dart';

/// Local copies of {{pluralWords}}: the first page of each list query and
/// every {{singularWords}} the app fetched (docs/local-persistence.md).
@DriftAccessor(
  tables: [{{Singular}}Records, {{Singular}}Lists, {{Singular}}ListEntries],
)
class {{Plural}}Dao extends DatabaseAccessor<AppDatabase>
    with _${{Plural}}DaoMixin
    implements ReadCacheStore<{{Singular}}> {
  {{Plural}}Dao(super.attachedDatabase);

  /// Cached list queries kept; the oldest is dropped beyond this.
  static const maxQueries = 20;

  /// Rows no list uses are pruned after this.
  static const keepFor = Duration(days: 7);

  @override
  Future<void> saveFirstPage(
    String queryKey,
    PageSlice<{{Singular}}> slice,
    DateTime now,
  ) => transaction(() async {
    for (final value in slice.items) {
      await into({{singularCamel}}Records).insertOnConflictUpdate(_record(value, now));
    }
    await into({{singularCamel}}Lists).insertOnConflictUpdate(
      {{Singular}}ListsCompanion.insert(
        queryKey: queryKey,
        total: slice.total,
        cachedAt: now,
      ),
    );
    await (delete(
      {{singularCamel}}ListEntries,
    )..where((e) => e.queryKey.equals(queryKey))).go();
    await batch(
      (b) => b.insertAll({{singularCamel}}ListEntries, [
        for (final (position, value) in slice.items.indexed)
          {{Singular}}ListEntriesCompanion.insert(
            queryKey: queryKey,
            position: position,
            itemId: value.id,
          ),
      ]),
    );
    await _evict(now);
  });

  @override
  Future<CachedPage<{{Singular}}>?> readFirstPage(String queryKey) async {
    final list = await (select(
      {{singularCamel}}Lists,
    )..where((l) => l.queryKey.equals(queryKey))).getSingleOrNull();
    if (list == null) return null;
    final query =
        select({{singularCamel}}ListEntries).join([
            innerJoin(
              {{singularCamel}}Records,
              {{singularCamel}}Records.id.equalsExp({{singularCamel}}ListEntries.itemId),
            ),
          ])
          ..where({{singularCamel}}ListEntries.queryKey.equals(queryKey))
          ..orderBy([OrderingTerm.asc({{singularCamel}}ListEntries.position)]);
    final rows = await query.get();
    return CachedPage(
      items: [for (final row in rows) _value(row.readTable({{singularCamel}}Records))],
      total: list.total,
      cachedAt: list.cachedAt,
    );
  }

  @override
  Future<StoredRow<{{Singular}}>?> readRow(String id) =>
      _byId(id).getSingleOrNull().then(_stored);

  @override
  Stream<StoredRow<{{Singular}}>?> watchRow(String id) =>
      _byId(id).watchSingleOrNull().map(_stored);

  @override
  Future<void> saveRow({{Singular}} value, DateTime now) async {
    await into({{singularCamel}}Records).insertOnConflictUpdate(_record(value, now));
  }

  @override
  Future<void> deleteRow(String id) async {
    await (delete({{singularCamel}}Records)..where((r) => r.id.equals(id))).go();
  }

  @override
  Future<void> clearListOrders() async {
    await delete({{singularCamel}}Lists).go();
  }

  SimpleSelectStatement<${{Singular}}RecordsTable, {{Singular}}Record> _byId(
    String id,
  ) => select({{singularCamel}}Records)..where((r) => r.id.equals(id));

  Future<void> _evict(DateTime now) async {
    final keys =
        await (select({{singularCamel}}Lists)
              ..orderBy([(l) => OrderingTerm.desc(l.cachedAt)]))
            .map((l) => l.queryKey)
            .get();
    if (keys.length > maxQueries) {
      await (delete(
        {{singularCamel}}Lists,
      )..where((l) => l.queryKey.isIn(keys.skip(maxQueries)))).go();
    }
    final used = selectOnly({{singularCamel}}ListEntries)
      ..addColumns([{{singularCamel}}ListEntries.itemId]);
    await (delete({{singularCamel}}Records)..where(
          (r) =>
              r.cachedAt.isSmallerThanValue(now.subtract(keepFor)) &
              r.id.isNotInQuery(used),
        ))
        .go();
  }

  static StoredRow<{{Singular}}>? _stored({{Singular}}Record? row) =>
      row == null ? null : (value: _value(row), cachedAt: row.cachedAt);

  static {{Singular}} _value({{Singular}}Record row) =>
      {{Singular}}(id: row.id, name: row.name);

  static {{Singular}}RecordsCompanion _record({{Singular}} value, DateTime now) =>
      {{Singular}}RecordsCompanion.insert(
        id: value.id,
        name: value.name,
        cachedAt: now,
      );
}
```

- [ ] **Step 5: Cached repository template**

`.../data/cached___plural___repository.dart.tmpl`:

```dart
import 'package:{{package}}/core/logging/app_logger.dart';
import 'package:{{package}}/core/state/paged_list.dart';
import 'package:{{package}}/core/storage/cached.dart';
import 'package:{{package}}/core/storage/freshness.dart';
import 'package:{{package}}/core/storage/read_cache.dart';
import 'package:{{package}}/core/utils/typedefs.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_query.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

/// {{pluralSentence}} through [remote], keeping page 1 of each query and
/// every fetched {{singularWords}} in the local database
/// (docs/local-persistence.md).
class Cached{{Plural}}Repository implements {{Plural}}Repository {
  Cached{{Plural}}Repository({
    required this.remote,
    required ReadCacheStore<{{Singular}}> store,
    required this.freshness,
    required int Function() generation,
    AppLogger? logger,
    DateTime Function()? now,
  }) : _cache = ReadCache<{{Singular}}>(
         store: store,
         freshness: freshness,
         generation: generation,
         label: '{{pluralSentence}}',
         logger: logger,
         now: now,
       );

  final {{Plural}}Repository remote;
  final FreshnessPolicy freshness;
  final ReadCache<{{Singular}}> _cache;

  /// The query's URL parameters, sorted (`ReadCache.keyOf`).
  static String cacheKey({{Plural}}Query query) =>
      ReadCache.keyOf({{Plural}}Query.codec.encode(query));

  /// A failing read is logged and returns null, so it never fails the list.
  Future<CachedPage<{{Singular}}>?> readCachedFirstPage({{Plural}}Query query) =>
      _cache.readFirstPage(cacheKey(query));

  @override
  FutureResult<PageSlice<{{Singular}}>> list(
    {{Plural}}Query query, {
    required int page,
    required int pageSize,
  }) => _cache.list(
    cacheKey(query),
    page: page,
    fetch: () => remote.list(query, page: page, pageSize: pageSize),
  );

  @override
  FutureResult<{{Singular}}> getById(String id) =>
      _cache.get(id, fetch: () => remote.getById(id));
}
```

- [ ] **Step 6: Controller template**

`.../presentation/__plural___controller.dart.tmpl`:

```dart
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show AsyncNotifierProviderFamily;
import 'package:{{package}}/app/database/database_providers.dart';
import 'package:{{package}}/app/router/app_router.dart' show authEnabledProvider;
import 'package:{{package}}/core/di/providers.dart';
import 'package:{{package}}/core/state/paged_list.dart';
import 'package:{{package}}/core/state/paged_list_controller.dart';
import 'package:{{package}}/core/storage/cached.dart';
import 'package:{{package}}/core/storage/freshness.dart';
import 'package:{{package}}/core/utils/typedefs.dart';
import 'package:{{package}}/features/{{plural}}/data/cached_{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/data/sample_{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_query.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

/// How long cached {{pluralWords}} stay usable: shown without a request for a
/// minute, shown and refreshed for a week, ignored after that.
final {{pluralCamel}}FreshnessProvider = Provider<FreshnessPolicy>(
  (ref) => FreshnessPolicy(
    maxAge: const Duration(minutes: 1),
    maxStale: const Duration(days: 7),
  ),
);

/// The remote source, behind the local cache when ENABLE_DATABASE is on.
/// Replace [Sample{{Plural}}Repository] with a `BaseApi` repository; the
/// cache keeps working.
final {{pluralCamel}}RepositoryProvider = Provider<{{Plural}}Repository>((ref) {
  final remote = Sample{{Plural}}Repository();
  final database = ref.watch(appDatabaseProvider);
  if (database == null) return remote;
  final session = ref.watch(authEnabledProvider)
      ? ref.watch(sessionManagerProvider)
      : null;
  return Cached{{Plural}}Repository(
    remote: remote,
    store: database.{{pluralCamel}}Dao,
    freshness: ref.watch({{pluralCamel}}FreshnessProvider),
    generation: () => session?.generation ?? 0,
    logger: ref.watch(loggerProvider),
  );
});

/// One list per query (docs/state-and-navigation.md).
final AsyncNotifierProviderFamily<
  {{Plural}}Controller,
  PagedList<{{Singular}}>,
  {{Plural}}Query
>
{{pluralCamel}}ListProvider = AsyncNotifierProvider.autoDispose
    .family<{{Plural}}Controller, PagedList<{{Singular}}>, {{Plural}}Query>(
      {{Plural}}Controller.new,
      // The screen offers an explicit retry, and RetryInterceptor retries
      // requests; provider retry would hide the error behind loading.
      retry: (_, _) => null,
    );

class {{Plural}}Controller
    extends PagedListController<{{Singular}}, {{Plural}}Query> {
  {{Plural}}Controller(super.query);

  @override
  FutureResult<PageSlice<{{Singular}}>> fetchPage(
    {{Plural}}Query query,
    int page,
    int pageSize,
  ) => ref
      .read({{pluralCamel}}RepositoryProvider)
      .list(query, page: page, pageSize: pageSize);

  @override
  Object idOf({{Singular}} item) => item.id;

  @override
  FutureOr<CachedPage<{{Singular}}>?> readCachedFirstPage({{Plural}}Query query) {
    final repository = ref.read({{pluralCamel}}RepositoryProvider);
    return repository is Cached{{Plural}}Repository
        ? repository.readCachedFirstPage(query)
        : null;
  }

  @override
  Freshness freshnessOf(CachedPage<{{Singular}}> page) {
    final repository = ref.read({{pluralCamel}}RepositoryProvider);
    return repository is Cached{{Plural}}Repository
        ? repository.freshness.of(page.cachedAt)
        : Freshness.stale;
  }
}
```

- [ ] **Step 7: Screen template**

`.../presentation/__plural___screen.dart.tmpl`: copy `tool/templates/feature/lib/features/__plural__/presentation/__plural___screen.dart.tmpl`, add the import `package:{{package}}/shared/widgets/feedback/app_saved_data_banner.dart`, and replace the `data:` callback with:

```dart
              data: (list) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppSavedDataBanner(
                    cachedAt: list.cachedAt,
                    revalidateError: list.revalidateError,
                    onRetry: controller.refresh,
                  ),
                  if (list.items.isEmpty)
                    AppEmptyState(title: l10n.{{pluralCamel}}Empty)
                  else ...[
                    for (final item in list.items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: AppCard(
                          padding: EdgeInsets.zero,
                          child: AppListTile(title: item.name),
                        ),
                      ),
                    if (list.loadMoreError != null)
                      AppErrorView(
                        exception: list.loadMoreError,
                        onRetry: controller.loadMore,
                        retryLabel: l10n.actionRetry,
                      )
                    else if (list.isLoadingMore)
                      const AppProgressIndicator()
                    else if (list.hasMore)
                      AppButton(
                        label: l10n.{{pluralCamel}}More,
                        onPressed: controller.loadMore,
                      ),
                  ],
                ],
              ),
```

- [ ] **Step 8: DAO test template**

`test/features/__plural__/__plural___dao_test.dart.tmpl`:

```dart
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:{{package}}/app/database/app_database.dart';
import 'package:{{package}}/core/state/paged_list.dart';
import 'package:{{package}}/features/{{plural}}/data/local/{{plural}}_dao.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

{{Singular}} _value(String id) => {{Singular}}(id: id, name: 'Row $id');

void main() {
  final now = DateTime(2026, 12, 5, 12);
  late AppDatabase database;
  late {{Plural}}Dao dao;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    dao = database.{{pluralCamel}}Dao;
  });
  tearDown(() => database.close());

  test('a saved first page reads back in order with its total', () async {
    await dao.saveFirstPage(
      'q=a',
      PageSlice(items: [_value('2'), _value('1')], total: 7),
      now,
    );
    final page = (await dao.readFirstPage('q=a'))!;
    expect(page.items.map((v) => v.id), ['2', '1']);
    expect(page.total, 7);
    expect(page.cachedAt, now);
    expect(await dao.readFirstPage('other'), isNull);
  });

  test('an empty first page is cached', () async {
    await dao.saveFirstPage('q=none', const PageSlice(items: [], total: 0), now);
    expect((await dao.readFirstPage('q=none'))!.items, isEmpty);
  });

  test('saving a query again replaces its order', () async {
    await dao.saveFirstPage(
      '',
      PageSlice(items: [_value('1'), _value('2')], total: 2),
      now,
    );
    await dao.saveFirstPage('', PageSlice(items: [_value('3')], total: 1), now);
    expect((await dao.readFirstPage(''))!.items.map((v) => v.id), ['3']);
  });

  test('the oldest query is dropped beyond maxQueries', () async {
    for (var i = 0; i <= {{Plural}}Dao.maxQueries; i++) {
      await dao.saveFirstPage(
        'q=$i',
        PageSlice(items: [_value('$i')], total: 1),
        now.add(Duration(seconds: i)),
      );
    }
    expect(await dao.readFirstPage('q=0'), isNull);
    expect(await dao.readFirstPage('q=${{{Plural}}Dao.maxQueries}'), isNotNull);
  });

  test('old rows no list uses are pruned; listed rows stay', () async {
    final old = now.subtract({{Plural}}Dao.keepFor + const Duration(days: 1));
    await dao.saveFirstPage('q=a', PageSlice(items: [_value('used')], total: 1), old);
    await dao.saveRow(_value('old'), old);
    await dao.saveFirstPage('q=b', PageSlice(items: [_value('new')], total: 1), now);
    expect(await dao.readRow('old'), isNull);
    expect(await dao.readRow('used'), isNotNull);
  });

  test('rows save, read, watch and delete', () async {
    final names = dao.watchRow('1').map((row) => row?.value.name);
    final expectation = expectLater(names, emitsInOrder([null, 'Row 1', null]));
    await pumpEventQueue();
    await dao.saveRow(_value('1'), now);
    expect((await dao.readRow('1'))!.cachedAt, now);
    await pumpEventQueue();
    await dao.deleteRow('1');
    await expectation;
  });

  test('clearListOrders forgets pages and keeps rows', () async {
    await dao.saveFirstPage('', PageSlice(items: [_value('1')], total: 1), now);
    await dao.clearListOrders();
    expect(await dao.readFirstPage(''), isNull);
    expect(await dao.readRow('1'), isNotNull);
  });
}
```

Note `'q=${{{Plural}}Dao.maxQueries}'`: after filling, this is `'q=${PriceListsDao.maxQueries}'`. `fillPlaceholders` replaces `{{Plural}}` inside `${{{Plural}}...}` correctly because it matches the inner `{{Plural}}`; the leftover-placeholder check runs on the result. Confirm in Step 13.

- [ ] **Step 9: Cached repository test template**

`test/features/__plural__/cached___plural___repository_test.dart.tmpl`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:{{package}}/core/error/app_exception.dart';
import 'package:{{package}}/core/result/result.dart';
import 'package:{{package}}/core/state/paged_list.dart';
import 'package:{{package}}/core/storage/freshness.dart';
import 'package:{{package}}/core/utils/typedefs.dart';
import 'package:{{package}}/features/{{plural}}/data/cached_{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_query.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

import '../../support/memory_read_cache_store.dart';

const _one = {{Singular}}(id: '1', name: 'One');

class _Remote implements {{Plural}}Repository {
  Result<PageSlice<{{Singular}}>> listResult = const Success(
    PageSlice(items: [_one], total: 1),
  );
  Result<{{Singular}}> getResult = const Success(_one);
  void Function()? during;

  @override
  FutureResult<PageSlice<{{Singular}}>> list(
    {{Plural}}Query query, {
    required int page,
    required int pageSize,
  }) async {
    during?.call();
    return listResult;
  }

  @override
  FutureResult<{{Singular}}> getById(String id) async {
    during?.call();
    return getResult;
  }
}

void main() {
  late _Remote remote;
  late MemoryReadCacheStore<{{Singular}}> store;
  late int generation;
  late Cached{{Plural}}Repository repository;

  setUp(() {
    remote = _Remote();
    store = MemoryReadCacheStore((value) => value.id);
    generation = 0;
    repository = Cached{{Plural}}Repository(
      remote: remote,
      store: store,
      freshness: FreshnessPolicy(
        maxAge: const Duration(minutes: 1),
        maxStale: const Duration(days: 7),
      ),
      generation: () => generation,
    );
  });
  tearDown(() => store.dispose());

  test('page 1 is saved and read back; later pages are not', () async {
    await repository.list(const {{Plural}}Query(), page: 1, pageSize: 20);
    final cached = await repository.readCachedFirstPage(const {{Plural}}Query());
    expect(cached!.items.single.name, 'One');

    store.pages.clear();
    await repository.list(const {{Plural}}Query(), page: 2, pageSize: 20);
    expect(store.pages, isEmpty);
  });

  test('a failed refresh keeps the saved page', () async {
    await repository.list(const {{Plural}}Query(), page: 1, pageSize: 20);
    remote.listResult = const Failure(NetworkException('offline'));
    final result = await repository.list(
      const {{Plural}}Query(),
      page: 1,
      pageSize: 20,
    );
    expect(result.errorOrNull, isA<NetworkException>());
    expect(
      (await repository.readCachedFirstPage(const {{Plural}}Query()))!.items,
      hasLength(1),
    );
  });

  test('a response from an earlier session is not saved', () async {
    remote.during = () => generation++;
    await repository.list(const {{Plural}}Query(), page: 1, pageSize: 20);
    await repository.getById('1');
    expect(store.pages, isEmpty);
    expect(store.rows, isEmpty);
  });

  test('getById saves the row and a 404 deletes it', () async {
    await repository.getById('1');
    expect(store.rows['1'], isNotNull);
    remote.getResult = const Failure(NotFoundException('gone'));
    await repository.getById('1');
    expect(store.rows['1'], isNull);
  });

  test('a failing store read falls back to null', () async {
    store.failReads = true;
    expect(
      await repository.readCachedFirstPage(const {{Plural}}Query()),
      isNull,
    );
  });

  test('the cache key follows the URL parameters', () {
    expect(Cached{{Plural}}Repository.cacheKey(const {{Plural}}Query()), '');
    expect(
      Cached{{Plural}}Repository.cacheKey(const {{Plural}}Query(search: 'a b')),
      'q=a+b',
    );
  });
}
```

- [ ] **Step 10: Screen test template**

`test/features/__plural__/__plural___screen_test.dart.tmpl`: copy the base screen test template and make these changes:
1. Add imports `package:{{package}}/core/storage/cached.dart`, `package:{{package}}/core/storage/freshness.dart`, `package:{{package}}/features/{{plural}}/data/cached_{{plural}}_repository.dart`, `package:{{package}}/features/{{plural}}/domain/{{plural}}_repository.dart` (already present) and `import '../../support/memory_read_cache_store.dart';`.
2. Give `pumpScreen` an optional `{{Plural}}Repository? repository` parameter; when given, override `{{pluralCamel}}RepositoryProvider` with it instead of the fake (the fake is still returned for request assertions in the other tests).
3. Add these tests:

```dart
  testWidgets('shows saved {{pluralWords}} with the notice when a refresh fails', (
    tester,
  ) async {
    final store = MemoryReadCacheStore<{{Singular}}>((value) => value.id);
    addTearDown(store.dispose);
    store.pages[Cached{{Plural}}Repository.cacheKey(const {{Plural}}Query())] =
        CachedPage(
          items: const [{{Singular}}(id: '1', name: 'Saved')],
          total: 1,
          cachedAt: DateTime.now().subtract(const Duration(minutes: 5)),
        );
    final repository = Cached{{Plural}}Repository(
      remote: _Fake{{Plural}}Repository([
        const Failure(NetworkException('offline')),
      ]),
      store: store,
      freshness: FreshnessPolicy(
        maxAge: const Duration(minutes: 1),
        maxStale: const Duration(days: 7),
      ),
      generation: () => 0,
    );
    await pumpScreen(tester, const [], repository: repository);
    expect(find.text('Saved'), findsOneWidget);
    expect(find.textContaining('Showing saved data from'), findsOneWidget);
  });

  testWidgets('shows no notice for network data', (tester) async {
    await pumpScreen(tester, [Success(_page(['Alpha']))]);
    expect(find.textContaining('Showing saved data'), findsNothing);
  });
```

In `pumpScreen`, build the fake only when `repository` is null: `final fake = _Fake{{Plural}}Repository(responses);` and return `fake`; with an empty `responses` list the fake is never called.

- [ ] **Step 11: Wire `--cached` in `generate.dart`**

Add near the top:

```dart
/// Run after a database mode writes its files (docs/generators.md).
const databaseCommands = [
  ['dart', 'run', 'build_runner', 'build', '--delete-conflicting-outputs'],
  ['dart', 'run', 'drift_dev', 'make-migrations'],
  ['dart', 'run', 'build_runner', 'build', '--delete-conflicting-outputs'],
];
```

In `generateFeature`, after `checkCreateTargets(root, created.keys);`:

```dart
  final singularPascal = values['Singular']!;
  final tables = switch (mode) {
    FeatureMode.plain => const <String>[],
    FeatureMode.cached => [
      '${singularPascal}Records',
      '${singularPascal}Lists',
      '${singularPascal}ListEntries',
    ],
    FeatureMode.local => ['${singularPascal}Records'],
  };
  final dao = '${pascal}Dao';
  if (mode != FeatureMode.plain) {
    checkDatabaseNames(root, [
      ...tables,
      for (final table in tables) _dataClassOf(table),
      dao,
    ]);
  }
```

Then, after building `modified` for routes and before the ARB loop:

```dart
  if (mode != FeatureMode.plain) {
    final tablesFile = mode == FeatureMode.cached
        ? '${plural}_tables.dart'
        : '${plural}_table.dart';
    final local = 'package:${values['package']}/features/$plural/data/local';
    modified[appDatabaseFile] = addDatabaseFeature(
      _read(root, appDatabaseFile),
      file: appDatabaseFile,
      imports: [
        "import '$local/$tablesFile';",
        "import '$local/${plural}_dao.dart';",
      ],
      tables: tables,
      dao: dao,
    );
  }
```

Add the helper (Drift's default data class name: `PriceListRecords` → `PriceListRecord`, `PriceListListEntries` → `PriceListListEntry`):

```dart
String _dataClassOf(String table) => table.endsWith('Entries')
    ? '${table.substring(0, table.length - 7)}Entry'
    : table.substring(0, table.length - 1);
```

Pass `commands: mode == FeatureMode.plain ? const [] : databaseCommands` to `GenerationPlan`. For `--cached`, replace `apiTip` with:

```dart
  final apiTip = mode == FeatureMode.cached
      ? 'Replace Sample${pascal}Repository (the remote in '
            '${camel}RepositoryProvider) with a BaseApi-backed repository; '
            'the cache keeps working (docs/local-persistence.md).'
      : 'Replace Sample${pascal}Repository with a BaseApi-backed repository '
            '(see lib/features/items/data/item_repository_impl.dart).';
```

If Task 1 ruled `FALLBACK`: pass `includeStep: false` to `addDatabaseFeature`, add to `GenerationPlan` a field `final Map<String, String> afterMigrations;` (default `const {}`) holding `{appDatabaseFile: <the same source with includeStep: true>}`, and in `main` write `afterMigrations` right after the `make-migrations` command succeeds (match by `command.contains('make-migrations')`). If Task 1 ruled `TEST_OVERWRITTEN`: read `test/drift/app_database/migration_test.dart` in `main` before the commands and write it back after `make-migrations`. Add a generator test for whichever applies.

- [ ] **Step 12: Run the generator tests**

Run: `flutter test --no-pub test/tool`
Expected: pass.

- [ ] **Step 13: Prove a generated `--cached` feature end to end**

```powershell
git status --short
dart run tool/generate.dart feature price_lists price_list --cached
flutter analyze --fatal-infos --fatal-warnings; dart run tool/check_architecture.dart; dart run tool/check_design_tokens.dart
flutter test --no-pub test/features/price_lists test/drift test/l10n_test.dart
```

Expected: the generator prints the three database commands as run, analyze is clean, tests pass, `drift_schemas/app_database/drift_schema_v3.json` exists. Then remove the generated feature, since it must not be committed:

```powershell
git checkout -- lib/app lib/l10n drift_schemas test/drift; git clean -fd lib/features/price_lists test/features/price_lists drift_schemas test/drift
git status --short
```

The checkout is limited to the paths the generator touches, so this task's uncommitted `tool/` and `test/tool/` changes survive. Expected after cleanup: only this task's template, `generate.dart` and generator-test changes remain. Fix templates and repeat until the generated feature passes with no manual edits.

- [ ] **Step 14: Commit**

```powershell
dart format tool test/tool
git add tool test/tool
git commit -m "feat(generator): --cached mode" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 9: `--local`

**Files:**
- Create under `tool/templates/feature_local/`:
  - `lib/features/__plural__/domain/__singular__.dart.tmpl`
  - `lib/features/__plural__/domain/__plural___repository.dart.tmpl`
  - `lib/features/__plural__/data/local/__plural___table.dart.tmpl`
  - `lib/features/__plural__/data/local/__plural___dao.dart.tmpl`
  - `lib/features/__plural__/data/local___plural___repository.dart.tmpl`
  - `lib/features/__plural__/data/unavailable___plural___repository.dart.tmpl`
  - `lib/features/__plural__/presentation/__plural___controller.dart.tmpl`
  - `lib/features/__plural__/presentation/__plural___screen.dart.tmpl`
  - `lib/features/__plural__/presentation/__singular___form_screen.dart.tmpl`
  - `test/features/__plural__/fake___plural___repository.dart.tmpl`
  - `test/features/__plural__/__plural___dao_test.dart.tmpl`
  - `test/features/__plural__/local___plural___repository_test.dart.tmpl`
  - `test/features/__plural__/__plural___screen_test.dart.tmpl`
  - `test/features/__plural__/__singular___form_screen_test.dart.tmpl`
- Modify: `tool/generate.dart`
- Test: `test/tool/generate_test.dart`

**Interfaces:**
- Consumes: Tasks 5-8 (`databaseCommands`, `addDatabaseFeature`, `_dataClassOf`, overlays).
- Produces: `{{Singular}}`, `{{Singular}}Draft`, `{{Plural}}Repository` (CRUD), `{{Singular}}Records` (data class `{{Singular}}Record`), `{{Plural}}Dao` (`page`, `count`, `byId`, `add`, `rename`, `remove`; named so they do not clash with Drift's `update`/`delete`), `Local{{Plural}}Repository`, `Unavailable{{Plural}}Repository`, `{{pluralCamel}}DatabaseAvailableProvider`, `{{singularCamel}}Provider`, `{{Singular}}FormScreen`, `{{Singular}}EditRoute`, `Fake{{Plural}}Repository` (test support). Routes `Routes.{{singularCamel}}New`/`NewName`/`Edit`/`EditName`/`{{singularCamel}}EditPath(id)`. ARB keys `{{pluralCamel}}` + `Title, Empty, Search, More, New, Edit, Name, NameInvalid, Save, Delete, DeleteConfirm, Add, Unavailable`.

- [ ] **Step 1: Write the failing generator test**

```dart
  test('--local adds CRUD routes, 13 keys and drops the sample repository', () {
    final root = fakeProject();
    final plan = generateFeature(
      root,
      'bedrock_probe_notes',
      'bedrock_probe_note',
      templates: templates,
      mode: FeatureMode.local,
    );
    const lib = 'lib/features/bedrock_probe_notes';
    expect(
      plan.created.keys,
      isNot(contains('$lib/data/sample_bedrock_probe_notes_repository.dart')),
    );
    expect(plan.created.keys, containsAll([
      '$lib/data/local/bedrock_probe_notes_table.dart',
      '$lib/data/local/bedrock_probe_notes_dao.dart',
      '$lib/data/local_bedrock_probe_notes_repository.dart',
      '$lib/data/unavailable_bedrock_probe_notes_repository.dart',
      '$lib/presentation/bedrock_probe_note_form_screen.dart',
      'test/features/bedrock_probe_notes/fake_bedrock_probe_notes_repository.dart',
      'test/features/bedrock_probe_notes/bedrock_probe_note_form_screen_test.dart',
    ]));
    expect(plan.created.values.join('\n'), isNot(contains('{{')));

    final routes = plan.modified[routesFile]!;
    expect(routes, contains("static const bedrockProbeNoteNew = '/bedrock-probe-notes/new';"));
    expect(routes, contains("static const bedrockProbeNoteEdit = '/bedrock-probe-notes/:id/edit';"));
    expect(routes, contains('static String bedrockProbeNoteEditPath(String id)'));
    final router = plan.modified[routerFile]!;
    expect(
      router.indexOf('path: Routes.bedrockProbeNoteNew,'),
      lessThan(router.indexOf('path: Routes.bedrockProbeNoteEdit,')),
    );
    final policies = plan.modified[routePolicyFile]!;
    expect(policies, contains('RoutePolicy(Routes.bedrockProbeNoteNew),'));
    expect(policies, contains('RoutePolicy(Routes.bedrockProbeNoteEdit),'));

    final en = jsonDecode(
      plan.modified[arbs.firstWhere((a) => a.endsWith('_en.arb'))]!,
    ) as Map<String, dynamic>;
    final keys = en.keys.where((k) => k.startsWith('bedrockProbeNotes'));
    expect(keys, hasLength(13));
    expect(
      en['bedrockProbeNotesDeleteConfirm'],
      'Delete this bedrock probe note? It is stored only on this device and '
      'cannot be recovered.',
    );
    expect(plan.modified[appDatabaseFile], contains('BedrockProbeNoteRecords,'));
    expect(plan.commands, databaseCommands);
    expect(plan.nextSteps, contains(contains('ENABLE_DATABASE=true')));
  });
```

- [ ] **Step 2: Run it to see it fail**

Run: `flutter test --no-pub test/tool/generate_test.dart`
Expected: FAIL.

- [ ] **Step 3: Domain templates**

`domain/__singular__.dart.tmpl`:

```dart
/// A {{singularWords}}, stored only on this device. Add the fields you need
/// (and a migration step for the new columns).
class {{Singular}} {
  const {{Singular}}({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// The longest name the repository accepts.
const {{singularCamel}}NameMaxLength = 120;

/// What the form edits.
class {{Singular}}Draft {
  const {{Singular}}Draft({required this.name});

  final String name;
}
```

`domain/__plural___repository.dart.tmpl`:

```dart
import 'package:{{package}}/core/state/paged_list.dart';
import 'package:{{package}}/core/utils/typedefs.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_query.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

/// {{pluralSentence}} stored on this device. Implementations return a Result
/// and never throw.
abstract interface class {{Plural}}Repository {
  FutureResult<PageSlice<{{Singular}}>> list(
    {{Plural}}Query query, {
    required int page,
    required int pageSize,
  });

  FutureResult<{{Singular}}> getById(String id);

  FutureResult<{{Singular}}> create({{Singular}}Draft draft);

  FutureResult<{{Singular}}> update(String id, {{Singular}}Draft draft);

  FutureResult<void> delete(String id);
}
```

- [ ] **Step 4: Table and DAO templates**

`data/local/__plural___table.dart.tmpl`:

```dart
import 'package:drift/drift.dart';

/// {{pluralSentence}}, stored only on this device and wiped when a session
/// ends (docs/local-persistence.md).
class {{Singular}}Records extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}
```

`data/local/__plural___dao.dart.tmpl`:

```dart
import 'package:drift/drift.dart';
import 'package:{{package}}/app/database/app_database.dart';
import 'package:{{package}}/features/{{plural}}/data/local/{{plural}}_table.dart';

part '{{plural}}_dao.g.dart';

/// Storage for {{pluralWords}} (docs/local-persistence.md).
@DriftAccessor(tables: [{{Singular}}Records])
class {{Plural}}Dao extends DatabaseAccessor<AppDatabase>
    with _${{Plural}}DaoMixin {
  {{Plural}}Dao(super.attachedDatabase);

  /// Newest first. [search] matches anywhere in the name; `%` and `_` match
  /// literally.
  Future<List<{{Singular}}Record>> page(
    String search, {
    required int limit,
    required int offset,
  }) {
    final query = select({{singularCamel}}Records)
      ..orderBy([
        (r) => OrderingTerm.desc(r.updatedAt),
        (r) => OrderingTerm.desc(r.id),
      ])
      ..limit(limit, offset: offset);
    if (search.isNotEmpty) query.where((r) => _matches(r.name, search));
    return query.get();
  }

  Future<int> count(String search) async {
    final amount = {{singularCamel}}Records.id.count();
    final query = selectOnly({{singularCamel}}Records)..addColumns([amount]);
    if (search.isNotEmpty) {
      query.where(_matches({{singularCamel}}Records.name, search));
    }
    return await query.map((row) => row.read(amount)).getSingle() ?? 0;
  }

  Future<{{Singular}}Record?> byId(int id) => (select(
    {{singularCamel}}Records,
  )..where((r) => r.id.equals(id))).getSingleOrNull();

  Future<{{Singular}}Record> add(String name, DateTime now) async {
    final id = await into({{singularCamel}}Records).insert(
      {{Singular}}RecordsCompanion.insert(
        name: name,
        createdAt: now,
        updatedAt: now,
      ),
    );
    return (await byId(id))!;
  }

  /// The renamed row, or null when [id] does not exist.
  Future<{{Singular}}Record?> rename(int id, String name, DateTime now) async {
    final changed =
        await (update({{singularCamel}}Records)..where((r) => r.id.equals(id)))
            .write(
              {{Singular}}RecordsCompanion(
                name: Value(name),
                updatedAt: Value(now),
              ),
            );
    return changed == 0 ? null : byId(id);
  }

  /// Whether a row was deleted.
  Future<bool> remove(int id) async =>
      await (delete({{singularCamel}}Records)..where((r) => r.id.equals(id)))
          .go() >
      0;

  static Expression<bool> _matches(Expression<String> name, String search) {
    final escaped = search
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    return name.like('%$escaped%', escapeChar: r'\');
  }
}
```

- [ ] **Step 5: Repository templates**

`data/local___plural___repository.dart.tmpl`:

```dart
import 'package:{{package}}/app/database/app_database.dart';
import 'package:{{package}}/core/error/app_exception.dart';
import 'package:{{package}}/core/logging/app_logger.dart';
import 'package:{{package}}/core/result/result.dart';
import 'package:{{package}}/core/state/paged_list.dart';
import 'package:{{package}}/core/utils/typedefs.dart';
import 'package:{{package}}/features/{{plural}}/data/local/{{plural}}_dao.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_query.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

/// {{pluralSentence}} in the local database. A storage error is logged with
/// its type only (its text can carry row contents) and returned as
/// `UnknownException(code: 'LOCAL_STORAGE')`.
class Local{{Plural}}Repository implements {{Plural}}Repository {
  Local{{Plural}}Repository(this.dao, {this.logger, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const maxNameLength = {{singularCamel}}NameMaxLength;

  final {{Plural}}Dao dao;
  final AppLogger? logger;
  final DateTime Function() _now;

  @override
  FutureResult<PageSlice<{{Singular}}>> list(
    {{Plural}}Query query, {
    required int page,
    required int pageSize,
  }) => _guard(() async {
    final rows = await dao.page(
      query.search,
      limit: pageSize,
      offset: (page - 1) * pageSize,
    );
    return Success(
      PageSlice(
        items: [for (final row in rows) _entity(row)],
        total: await dao.count(query.search),
      ),
    );
  });

  @override
  FutureResult<{{Singular}}> getById(String id) async {
    final key = int.tryParse(id);
    if (key == null) return _notFound(id);
    return _guard(() async {
      final row = await dao.byId(key);
      return row == null ? _notFound(id) : Success(_entity(row));
    });
  }

  @override
  FutureResult<{{Singular}}> create({{Singular}}Draft draft) async {
    final invalid = _validate(draft);
    if (invalid != null) return Failure(invalid);
    return _guard(
      () async => Success(_entity(await dao.add(draft.name.trim(), _now()))),
    );
  }

  @override
  FutureResult<{{Singular}}> update(String id, {{Singular}}Draft draft) async {
    final invalid = _validate(draft);
    if (invalid != null) return Failure(invalid);
    final key = int.tryParse(id);
    if (key == null) return _notFound(id);
    return _guard(() async {
      final row = await dao.rename(key, draft.name.trim(), _now());
      return row == null ? _notFound(id) : Success(_entity(row));
    });
  }

  @override
  FutureResult<void> delete(String id) async {
    final key = int.tryParse(id);
    if (key == null) return _notFound(id);
    return _guard(
      () async =>
          await dao.remove(key) ? const Success<void>(null) : _notFound(id),
    );
  }

  static ValidationException? _validate({{Singular}}Draft draft) {
    final name = draft.name.trim();
    if (name.isNotEmpty && name.length <= maxNameLength) return null;
    return const ValidationException(
      'The name must be 1 to 120 characters.',
      errors: {
        'name': ['invalid'],
      },
    );
  }

  static Result<T> _notFound<T>(String id) =>
      Failure(NotFoundException('No {{singularWords}} with id $id'));

  FutureResult<T> _guard<T>(Future<Result<T>> Function() body) async {
    try {
      return await body();
    } on Object catch (error, stackTrace) {
      logger?.error(
        '{{pluralSentence}} storage failed',
        stackTrace: stackTrace,
        context: {'errorType': '${error.runtimeType}'},
      );
      return Failure(
        const UnknownException('Local storage failed.', code: 'LOCAL_STORAGE'),
      );
    }
  }

  static {{Singular}} _entity({{Singular}}Record row) => {{Singular}}(
    id: '${row.id}',
    name: row.name,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );
}
```

`data/unavailable___plural___repository.dart.tmpl`:

```dart
import 'package:{{package}}/core/error/app_exception.dart';
import 'package:{{package}}/core/result/result.dart';
import 'package:{{package}}/core/state/paged_list.dart';
import 'package:{{package}}/core/utils/typedefs.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_query.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

/// Used when ENABLE_DATABASE is off: {{pluralWords}} have nowhere to live, so
/// every call fails. The screens show `{{pluralCamel}}Unavailable` instead.
class Unavailable{{Plural}}Repository implements {{Plural}}Repository {
  static const _error = UnknownException(
    'The local database is turned off.',
    code: 'DATABASE_DISABLED',
  );

  @override
  FutureResult<PageSlice<{{Singular}}>> list(
    {{Plural}}Query query, {
    required int page,
    required int pageSize,
  }) async => Failure(_error);

  @override
  FutureResult<{{Singular}}> getById(String id) async => Failure(_error);

  @override
  FutureResult<{{Singular}}> create({{Singular}}Draft draft) async =>
      Failure(_error);

  @override
  FutureResult<{{Singular}}> update(String id, {{Singular}}Draft draft) async =>
      Failure(_error);

  @override
  FutureResult<void> delete(String id) async => Failure(_error);
}
```

- [ ] **Step 6: Controller template**

`presentation/__plural___controller.dart.tmpl`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show AsyncNotifierProviderFamily, FutureProviderFamily;
import 'package:{{package}}/app/database/database_providers.dart';
import 'package:{{package}}/core/di/providers.dart';
import 'package:{{package}}/core/result/result.dart';
import 'package:{{package}}/core/state/paged_list.dart';
import 'package:{{package}}/core/state/paged_list_controller.dart';
import 'package:{{package}}/core/utils/typedefs.dart';
import 'package:{{package}}/features/{{plural}}/data/local_{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/data/unavailable_{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_query.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

/// Whether the local database is on (ENABLE_DATABASE). The screens show
/// `{{pluralCamel}}Unavailable` when it is off.
final {{pluralCamel}}DatabaseAvailableProvider = Provider<bool>(
  (ref) => ref.watch(appDatabaseProvider) != null,
);

/// {{pluralSentence}} stored only on this device (docs/local-persistence.md).
final {{pluralCamel}}RepositoryProvider = Provider<{{Plural}}Repository>((ref) {
  final database = ref.watch(appDatabaseProvider);
  if (database == null) return Unavailable{{Plural}}Repository();
  return Local{{Plural}}Repository(
    database.{{pluralCamel}}Dao,
    logger: ref.watch(loggerProvider),
  );
});

/// One list per query (docs/state-and-navigation.md). Invalidate the family
/// after a write: `ref.invalidate({{pluralCamel}}ListProvider)`.
final AsyncNotifierProviderFamily<
  {{Plural}}Controller,
  PagedList<{{Singular}}>,
  {{Plural}}Query
>
{{pluralCamel}}ListProvider = AsyncNotifierProvider.autoDispose
    .family<{{Plural}}Controller, PagedList<{{Singular}}>, {{Plural}}Query>(
      {{Plural}}Controller.new,
      retry: (_, _) => null,
    );

class {{Plural}}Controller
    extends PagedListController<{{Singular}}, {{Plural}}Query> {
  {{Plural}}Controller(super.query);

  @override
  FutureResult<PageSlice<{{Singular}}>> fetchPage(
    {{Plural}}Query query,
    int page,
    int pageSize,
  ) => ref
      .read({{pluralCamel}}RepositoryProvider)
      .list(query, page: page, pageSize: pageSize);

  @override
  Object idOf({{Singular}} item) => item.id;
}

/// One {{singularWords}}, for the edit screen.
final FutureProviderFamily<{{Singular}}, String> {{singularCamel}}Provider =
    FutureProvider.autoDispose.family<{{Singular}}, String>((ref, id) async {
      final result = await ref.watch({{pluralCamel}}RepositoryProvider).getById(id);
      return switch (result) {
        Success(:final value) => value,
        Failure(:final error) => throw error,
      };
    }, retry: (_, _) => null);
```

- [ ] **Step 7: List screen template**

`presentation/__plural___screen.dart.tmpl`: copy the base screen template, add imports for `app_floating_action_button.dart`, `app_icon/app_icon.dart`, `app_icon/app_icons.dart`, then:
1. At the top of `build`, after `final l10n = context.l10n;`:

```dart
    if (!ref.watch({{pluralCamel}}DatabaseAvailableProvider)) {
      return AppScaffold(
        title: l10n.{{pluralCamel}}Title,
        onBack: () => context.go(Routes.home),
        body: AppEmptyState(title: l10n.{{pluralCamel}}Unavailable),
      );
    }
```

2. Add to the main `AppScaffold`:

```dart
      floatingActionButton: AppFloatingActionButton(
        tooltip: l10n.{{pluralCamel}}Add,
        onPressed: () => context.pushNamed(Routes.{{singularCamel}}NewName),
        child: const AppIcon(AppIcons.add),
      ),
```

3. Make each row open the edit screen:

```dart
                              child: AppListTile(
                                title: item.name,
                                onTap: () => context.pushNamed(
                                  Routes.{{singularCamel}}EditName,
                                  pathParameters: {'id': item.id},
                                ),
                              ),
```

- [ ] **Step 8: Form screen template**

`presentation/__singular___form_screen.dart.tmpl`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:{{package}}/app/router/navigation.dart';
import 'package:{{package}}/app/router/routes.dart';
import 'package:{{package}}/core/error/app_exception.dart';
import 'package:{{package}}/core/result/result.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';
import 'package:{{package}}/features/{{plural}}/presentation/{{plural}}_controller.dart';
import 'package:{{package}}/shared/extensions/context_x.dart';
import 'package:{{package}}/shared/theme/enums/app_tone.dart';
import 'package:{{package}}/shared/theme/resources/app_spacing.dart';
import 'package:{{package}}/shared/widgets/app_button/app_button.dart';
import 'package:{{package}}/shared/widgets/feedback/app_loading_indicator.dart';
import 'package:{{package}}/shared/widgets/forms/app_text_field.dart';
import 'package:{{package}}/shared/widgets/forms/app_unsaved_changes_guard.dart';
import 'package:{{package}}/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:{{package}}/shared/widgets/lists/app_async_view.dart';
import 'package:{{package}}/shared/widgets/overlays/app_confirm_dialog.dart';
import 'package:{{package}}/shared/widgets/states/app_error_view.dart';

/// Creates a {{singularWords}}, or edits and deletes [{{singularCamel}}].
class {{Singular}}FormScreen extends ConsumerStatefulWidget {
  const {{Singular}}FormScreen({this.{{singularCamel}}, super.key});

  final {{Singular}}? {{singularCamel}};

  @override
  ConsumerState<{{Singular}}FormScreen> createState() => _{{Singular}}FormState();
}

class _{{Singular}}FormState extends ConsumerState<{{Singular}}FormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.{{singularCamel}}?.name,
  );
  late final String _initialName;
  bool _busy = false;
  bool _nameRejected = false;
  AppException? _error;

  bool get _isDirty => _name.text.trim() != _initialName;

  @override
  void initState() {
    super.initState();
    _initialName = _name.text.trim();
    _name.addListener(_onEdit);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _onEdit() => setState(() => _nameRejected = false);

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _error = null);
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final repository = ref.read({{pluralCamel}}RepositoryProvider);
    final draft = {{Singular}}Draft(name: _name.text.trim());
    final existing = widget.{{singularCamel}};
    final result = existing == null
        ? await repository.create(draft)
        : await repository.update(existing.id, draft);
    if (!mounted) return;
    switch (result) {
      case Success():
        ref.invalidate({{pluralCamel}}ListProvider);
        if (existing != null) ref.invalidate({{singularCamel}}Provider(existing.id));
        context.popOrGoHome(true);
      case Failure(:final error):
        setState(() {
          _busy = false;
          _nameRejected =
              error is ValidationException && error.errors.containsKey('name');
          _error = _nameRejected ? null : error;
        });
    }
  }

  Future<void> _delete(String id) async {
    final l10n = context.l10n;
    final confirmed = await showAppConfirmDialog(
      context,
      title: l10n.{{pluralCamel}}Delete,
      message: l10n.{{pluralCamel}}DeleteConfirm,
      confirmLabel: l10n.{{pluralCamel}}Delete,
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref.read({{pluralCamel}}RepositoryProvider).delete(id);
    if (!mounted) return;
    switch (result) {
      case Success():
        // {{singularCamel}}Provider(id) auto-disposes with this screen;
        // invalidating it would refetch a deleted row and flash an error.
        ref.invalidate({{pluralCamel}}ListProvider);
        context.popOrGoHome(true);
      case Failure(:final error):
        setState(() {
          _busy = false;
          _error = error;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final existing = widget.{{singularCamel}};
    return AppUnsavedChangesGuard(
      dirty: _isDirty,
      busy: _busy,
      onDiscard: () => context.popOrGoHome(),
      child: AppScaffold(
        title: existing == null ? l10n.{{pluralCamel}}New : l10n.{{pluralCamel}}Edit,
        onBack: () => context.go(Routes.home),
        body: Form(
          key: _form,
          child: ListView(
            children: [
              AppTextField(
                controller: _name,
                label: l10n.{{pluralCamel}}Name,
                isRequired: true,
                enabled: !_busy,
                maxLength: {{singularCamel}}NameMaxLength,
                errorText: _nameRejected ? l10n.{{pluralCamel}}NameInvalid : null,
                validator: (value) {
                  final name = value?.trim() ?? '';
                  return name.isEmpty || name.length > {{singularCamel}}NameMaxLength
                      ? l10n.{{pluralCamel}}NameInvalid
                      : null;
                },
              ),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                AppErrorView(exception: _error),
              ],
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: l10n.{{pluralCamel}}Save,
                isLoading: _busy,
                onPressed: _save,
              ),
              if (existing != null) ...[
                const SizedBox(height: AppSpacing.md),
                AppButton(
                  label: l10n.{{pluralCamel}}Delete,
                  variant: AppButtonVariant.outlined,
                  tone: AppTone.error,
                  onPressed: _busy ? null : () => _delete(existing.id),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Loads the {{singularWords}}, then shows the form.
class {{Singular}}EditRoute extends ConsumerWidget {
  const {{Singular}}EditRoute({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = {{singularCamel}}Provider(id);
    final value = ref.watch(provider);
    final loaded = value.value;
    if (loaded != null) return {{Singular}}FormScreen({{singularCamel}}: loaded);
    return AppScaffold(
      title: context.l10n.{{pluralCamel}}Edit,
      onBack: () => context.go(Routes.home),
      body: AppAsyncView<{{Singular}}>(
        value: value,
        onRetry: () => ref.invalidate(provider),
        loadingBuilder: (_) => const AppLoadingIndicator(),
        data: (_) => const SizedBox.shrink(),
      ),
    );
  }
}
```

- [ ] **Step 9: Test templates**

`test/features/__plural__/fake___plural___repository.dart.tmpl`:

```dart
import 'package:{{package}}/core/error/app_exception.dart';
import 'package:{{package}}/core/result/result.dart';
import 'package:{{package}}/core/state/paged_list.dart';
import 'package:{{package}}/core/utils/typedefs.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_query.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

final _at = DateTime(2026, 12, 5);

{{Singular}} fake{{Singular}}(String id, String name) =>
    {{Singular}}(id: id, name: name, createdAt: _at, updatedAt: _at);

/// {{pluralSentence}} in a list, newest first, for widget tests.
class Fake{{Plural}}Repository implements {{Plural}}Repository {
  Fake{{Plural}}Repository([List<{{Singular}}>? rows]) : rows = rows ?? [];

  final List<{{Singular}}> rows;
  var _next = 100;

  @override
  FutureResult<PageSlice<{{Singular}}>> list(
    {{Plural}}Query query, {
    required int page,
    required int pageSize,
  }) async => Success(PageSlice(items: List.of(rows), total: rows.length));

  @override
  FutureResult<{{Singular}}> getById(String id) async {
    for (final row in rows) {
      if (row.id == id) return Success(row);
    }
    return Failure(NotFoundException('No row $id'));
  }

  @override
  FutureResult<{{Singular}}> create({{Singular}}Draft draft) async {
    final row = fake{{Singular}}('${_next++}', draft.name);
    rows.insert(0, row);
    return Success(row);
  }

  @override
  FutureResult<{{Singular}}> update(String id, {{Singular}}Draft draft) async {
    final index = rows.indexWhere((row) => row.id == id);
    if (index < 0) return Failure(NotFoundException('No row $id'));
    final row = fake{{Singular}}(id, draft.name);
    rows
      ..removeAt(index)
      ..insert(0, row);
    return Success(row);
  }

  @override
  FutureResult<void> delete(String id) async {
    rows.removeWhere((row) => row.id == id);
    return const Success<void>(null);
  }
}
```

Shared harness used by both widget tests (put it at the top of each test file, after the imports):

```dart
Future<void> pump(
  WidgetTester tester,
  Fake{{Plural}}Repository repository, {
  bool available = true,
  String location = Routes.{{pluralCamel}},
}) async {
  final router = GoRouter(
    initialLocation: location,
    routes: [
      GoRoute(path: Routes.home, builder: (_, _) => const SizedBox.shrink()),
      GoRoute(
        path: Routes.{{pluralCamel}},
        builder: (_, state) => {{Plural}}Screen(
          query: {{Plural}}Query.codec.decode(state.uri.queryParameters),
        ),
      ),
      GoRoute(
        path: Routes.{{singularCamel}}New,
        name: Routes.{{singularCamel}}NewName,
        builder: (_, _) => const {{Singular}}FormScreen(),
      ),
      GoRoute(
        path: Routes.{{singularCamel}}Edit,
        name: Routes.{{singularCamel}}EditName,
        builder: (_, state) =>
            {{Singular}}EditRoute(id: state.pathParameters['id']!),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        {{pluralCamel}}RepositoryProvider.overrideWithValue(repository),
        {{pluralCamel}}DatabaseAvailableProvider.overrideWithValue(available),
        onlineStatusProvider.overrideWith((ref) => const Stream<bool>.empty()),
      ],
      child: MaterialApp.router(
        theme: AppTheme.of(),
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await tester.pumpAndSettle();
}
```

Imports for both widget tests: `flutter/material.dart`, `flutter_riverpod/flutter_riverpod.dart`, `flutter_test/flutter_test.dart`, `go_router/go_router.dart`, `{{package}}/app/router/routes.dart`, `{{package}}/core/di/providers.dart`, `{{package}}/features/{{plural}}/domain/{{plural}}_query.dart`, `.../presentation/{{plural}}_controller.dart`, `.../presentation/{{plural}}_screen.dart`, `.../presentation/{{singular}}_form_screen.dart`, `{{package}}/l10n/generated/app_localizations.dart`, `{{package}}/shared/theme/app_theme.dart`, and `import 'fake_{{plural}}_repository.dart';`. The form test also imports `{{package}}/shared/widgets/forms/app_unsaved_changes_guard.dart`; the screen test imports `{{package}}/shared/widgets/app_floating_action_button/app_floating_action_button.dart`.

`__plural___screen_test.dart.tmpl` body:

```dart
void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  testWidgets('shows each {{singularWords}}', (tester) async {
    await pump(
      tester,
      Fake{{Plural}}Repository([
        fake{{Singular}}('2', 'Beta'),
        fake{{Singular}}('1', 'Alpha'),
      ]),
    );
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
  });

  testWidgets('shows the empty state', (tester) async {
    await pump(tester, Fake{{Plural}}Repository());
    expect(find.text(l10n.{{pluralCamel}}Empty), findsOneWidget);
  });

  testWidgets('with the database off shows only the unavailable state', (
    tester,
  ) async {
    await pump(tester, Fake{{Plural}}Repository(), available: false);
    expect(find.text(l10n.{{pluralCamel}}Unavailable), findsOneWidget);
    expect(find.byType(AppFloatingActionButton), findsNothing);
  });

  testWidgets('the add button opens the form', (tester) async {
    await pump(tester, Fake{{Plural}}Repository());
    await tester.tap(find.byTooltip(l10n.{{pluralCamel}}Add));
    await tester.pumpAndSettle();
    expect(find.text(l10n.{{pluralCamel}}New), findsOneWidget);
  });
}
```

`__singular___form_screen_test.dart.tmpl` body:

```dart
void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  Future<void> openNew(WidgetTester tester) async {
    await tester.tap(find.byTooltip(l10n.{{pluralCamel}}Add));
    await tester.pumpAndSettle();
  }

  testWidgets('creating a {{singularWords}} saves it and returns to the list', (
    tester,
  ) async {
    final repository = Fake{{Plural}}Repository();
    await pump(tester, repository);
    await openNew(tester);
    await tester.enterText(find.byType(TextField), 'Alpha');
    await tester.tap(find.text(l10n.{{pluralCamel}}Save));
    await tester.pumpAndSettle();
    expect(repository.rows.single.name, 'Alpha');
    expect(find.text(l10n.{{pluralCamel}}Title), findsOneWidget);
    expect(find.text('Alpha'), findsOneWidget);
  });

  testWidgets('an empty name shows the validation message', (tester) async {
    await pump(tester, Fake{{Plural}}Repository());
    await openNew(tester);
    await tester.tap(find.text(l10n.{{pluralCamel}}Save));
    await tester.pumpAndSettle();
    expect(find.text(l10n.{{pluralCamel}}NameInvalid), findsOneWidget);
  });

  testWidgets('editing renames the {{singularWords}}', (tester) async {
    final repository = Fake{{Plural}}Repository([fake{{Singular}}('1', 'Alpha')]);
    await pump(tester, repository);
    await tester.tap(find.text('Alpha'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.{{pluralCamel}}Edit), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Beta');
    await tester.tap(find.text(l10n.{{pluralCamel}}Save));
    await tester.pumpAndSettle();
    expect(repository.rows.single.name, 'Beta');
    expect(find.text('Beta'), findsOneWidget);
  });

  testWidgets('delete asks first; dismissing keeps the row', (tester) async {
    final repository = Fake{{Plural}}Repository([fake{{Singular}}('1', 'Alpha')]);
    await pump(tester, repository);
    await tester.tap(find.text('Alpha'));
    await tester.pumpAndSettle();

    await tester.tap(find.text(l10n.{{pluralCamel}}Delete));
    await tester.pumpAndSettle();
    expect(find.text(l10n.{{pluralCamel}}DeleteConfirm), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(repository.rows, hasLength(1));

    await tester.tap(find.text(l10n.{{pluralCamel}}Delete));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.{{pluralCamel}}Delete).last);
    await tester.pumpAndSettle();
    expect(repository.rows, isEmpty);
    expect(find.text(l10n.{{pluralCamel}}Empty), findsOneWidget);
  });

  testWidgets('typing makes the form dirty', (tester) async {
    await pump(tester, Fake{{Plural}}Repository());
    await openNew(tester);
    AppUnsavedChangesGuard guard() =>
        tester.widget(find.byType(AppUnsavedChangesGuard));
    expect(guard().dirty, isFalse);
    await tester.enterText(find.byType(TextField), 'Alpha');
    await tester.pump();
    expect(guard().dirty, isTrue);
  });
}
```

If `AppConfirmDialog` is not barrier-dismissible, replace the `tapAt` with tapping its cancel button (read `lib/shared/widgets/overlays/app_confirm_dialog.dart` for its label key).

`__plural___dao_test.dart.tmpl`:

```dart
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:{{package}}/app/database/app_database.dart';
import 'package:{{package}}/features/{{plural}}/data/local/{{plural}}_dao.dart';

void main() {
  final now = DateTime(2026, 12, 5, 12);
  late AppDatabase database;
  late {{Plural}}Dao dao;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    dao = database.{{pluralCamel}}Dao;
  });
  tearDown(() => database.close());

  test('add then read back', () async {
    final row = await dao.add('Alpha', now);
    expect((await dao.byId(row.id))!.name, 'Alpha');
    expect(row.createdAt, now);
  });

  test('page is newest first and pages with limit and offset', () async {
    await dao.add('Old', now);
    await dao.add('New', now.add(const Duration(minutes: 1)));
    expect((await dao.page('', limit: 10, offset: 0)).map((r) => r.name), [
      'New',
      'Old',
    ]);
    expect((await dao.page('', limit: 1, offset: 1)).single.name, 'Old');
    expect(await dao.count(''), 2);
  });

  test('search matches anywhere, with % and _ taken literally', () async {
    await dao.add('50% off', now);
    await dao.add('500 off', now);
    await dao.add('a_b', now);
    await dao.add('axb', now);
    expect((await dao.page('0%', limit: 10, offset: 0)).single.name, '50% off');
    expect((await dao.page('a_', limit: 10, offset: 0)).single.name, 'a_b');
    expect(await dao.count('off'), 2);
  });

  test('rename and remove report a missing row', () async {
    final row = await dao.add('Alpha', now);
    final later = now.add(const Duration(minutes: 1));
    expect((await dao.rename(row.id, 'Beta', later))!.updatedAt, later);
    expect(await dao.rename(999, 'X', later), isNull);
    expect(await dao.remove(row.id), isTrue);
    expect(await dao.remove(row.id), isFalse);
  });
}
```

`local___plural___repository_test.dart.tmpl`:

```dart
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:{{package}}/app/database/app_database.dart';
import 'package:{{package}}/core/error/app_exception.dart';
import 'package:{{package}}/core/logging/app_logger.dart';
import 'package:{{package}}/core/logging/log_entry.dart';
import 'package:{{package}}/core/logging/log_transport.dart';
import 'package:{{package}}/features/{{plural}}/data/local_{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/data/unavailable_{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_query.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';
import 'package:talker_flutter/talker_flutter.dart' show Talker;

class _Capture implements LogTransport {
  final entries = <LogEntry>[];

  @override
  LogLevel get minLevel => LogLevel.debug;

  @override
  void log(LogEntry entry) => entries.add(entry);
}

void main() {
  var clock = DateTime(2026, 12, 5, 12);
  late AppDatabase database;
  late _Capture capture;
  late Local{{Plural}}Repository repository;

  setUp(() {
    clock = DateTime(2026, 12, 5, 12);
    database = AppDatabase(NativeDatabase.memory());
    capture = _Capture();
    repository = Local{{Plural}}Repository(
      database.{{pluralCamel}}Dao,
      logger: AppLogger(talker: Talker())..addTransport(capture),
      now: () => clock,
    );
  });
  tearDown(() => database.close());

  const draft = {{Singular}}Draft(name: '  Alpha  ');

  test('create trims the name, then list and getById find it', () async {
    final created = (await repository.create(draft)).valueOrNull!;
    expect(created.name, 'Alpha');
    final page = (await repository.list(
      const {{Plural}}Query(),
      page: 1,
      pageSize: 20,
    )).valueOrNull!;
    expect(page.items.single.id, created.id);
    expect(page.total, 1);
    expect((await repository.getById(created.id)).valueOrNull?.name, 'Alpha');
  });

  test('list searches and pages', () async {
    for (final name in ['Alpha', 'Beta', 'Alphabet']) {
      clock = clock.add(const Duration(minutes: 1));
      await repository.create({{Singular}}Draft(name: name));
    }
    final found = (await repository.list(
      const {{Plural}}Query(search: 'alp'),
      page: 1,
      pageSize: 1,
    )).valueOrNull!;
    expect(found.total, 2);
    expect(found.items.single.name, 'Alphabet');
    final second = (await repository.list(
      const {{Plural}}Query(search: 'alp'),
      page: 2,
      pageSize: 1,
    )).valueOrNull!;
    expect(second.items.single.name, 'Alpha');
  });

  test('a blank or overlong name is a ValidationException', () async {
    for (final name in ['   ', 'x' * ({{singularCamel}}NameMaxLength + 1)]) {
      final error = (await repository.create({{Singular}}Draft(name: name))).errorOrNull;
      expect(error, isA<ValidationException>());
      expect((error! as ValidationException).errors, contains('name'));
    }
  });

  test('unknown and non-numeric ids are NotFoundException', () async {
    for (final id in ['999', 'abc']) {
      expect((await repository.getById(id)).errorOrNull, isA<NotFoundException>());
      expect((await repository.update(id, draft)).errorOrNull, isA<NotFoundException>());
      expect((await repository.delete(id)).errorOrNull, isA<NotFoundException>());
    }
  });

  test('update renames and moves it first; delete removes it', () async {
    final first = (await repository.create(draft)).valueOrNull!;
    clock = clock.add(const Duration(minutes: 1));
    await repository.create(const {{Singular}}Draft(name: 'Beta'));
    clock = clock.add(const Duration(minutes: 1));
    await repository.update(first.id, const {{Singular}}Draft(name: 'Gamma'));
    final names = (await repository.list(
      const {{Plural}}Query(),
      page: 1,
      pageSize: 20,
    )).valueOrNull!.items.map((row) => row.name);
    expect(names, ['Gamma', 'Beta']);
    expect((await repository.delete(first.id)).isSuccess, isTrue);
    expect((await repository.getById(first.id)).errorOrNull, isA<NotFoundException>());
  });

  test('a storage error is logged by type and returns LOCAL_STORAGE', () async {
    await database.close();
    final error = (await repository.list(
      const {{Plural}}Query(),
      page: 1,
      pageSize: 20,
    )).errorOrNull;
    expect(error, isA<UnknownException>());
    expect(error!.code, 'LOCAL_STORAGE');
    expect(error.cause, isNull);
    expect(capture.entries.single.message, '{{pluralSentence}} storage failed');
    database = AppDatabase(NativeDatabase.memory()); // for tearDown
  });

  test('the unavailable repository fails every call', () async {
    final unavailable = Unavailable{{Plural}}Repository();
    final results = [
      await unavailable.list(const {{Plural}}Query(), page: 1, pageSize: 20),
      await unavailable.getById('1'),
      await unavailable.create(draft),
      await unavailable.update('1', draft),
      await unavailable.delete('1'),
    ];
    for (final result in results) {
      expect(result.errorOrNull?.code, 'DATABASE_DISABLED');
    }
  });
}
```

If a closed Drift database does not throw on the next query, replace the `database.close()` setup with a DAO subclass whose `page` throws `StateError('secret')` and assert the same things.

- [ ] **Step 10: Wire `--local` in `generate.dart`**

Mode-specific routes and keys. Replace the route-constant snippet, GoRoute snippet, policy snippet and `entries` with values computed per mode. For `FeatureMode.local` (with `singularCamel = values['singularCamel']!`, `singularKebab = values['singularKebab']!`, `singularPascal = values['Singular']!`):

```dart
  final localRouteConstants =
      "static const ${singularCamel}New = '/$kebab/new';\n"
      "static const ${singularCamel}NewName = '$singularKebab-new';\n"
      "static const ${singularCamel}Edit = '/$kebab/:id/edit';\n"
      "static const ${singularCamel}EditName = '$singularKebab-edit';\n"
      "static String ${singularCamel}EditPath(String id) =>\n"
      "    '/$kebab/\${Uri.encodeComponent(id)}/edit';";
  final localGoRoutes =
      'GoRoute(\n'
      '  path: Routes.${singularCamel}New,\n'
      '  name: Routes.${singularCamel}NewName,\n'
      '  builder: (_, _) => const ${singularPascal}FormScreen(),\n'
      '),\n'
      'GoRoute(\n'
      '  path: Routes.${singularCamel}Edit,\n'
      '  name: Routes.${singularCamel}EditName,\n'
      '  builder: (_, state) =>\n'
      "      ${singularPascal}EditRoute(id: state.pathParameters['id']!),\n"
      '),';
  final localPolicies =
      'RoutePolicy(Routes.${singularCamel}New),\n'
      'RoutePolicy(Routes.${singularCamel}Edit),';
```

Append these (after the list-route snippets, newline-separated) to the three anchor inserts when `mode == FeatureMode.local`, and add the router import `package:${values['package']}/features/$plural/presentation/${singular}_form_screen.dart`. Extend the existing-route refusal: also refuse when `routes` matches `static const ${singularCamel}New\b` or `static const ${singularCamel}Edit\b`.

ARB entries for `--local` (base four plus):

```dart
    if (mode == FeatureMode.local) ...{
      '${camel}New': 'New $singularWords',
      '${camel}Edit': 'Edit $singularWords',
      '${camel}Name': 'Name',
      '${camel}NameInvalid': 'Enter a name of 1 to 120 characters',
      '${camel}Save': 'Save',
      '${camel}Delete': 'Delete $singularWords',
      '${camel}DeleteConfirm':
          'Delete this $singularWords? It is stored only on this device and '
          'cannot be recovered.',
      '${camel}Add': 'Add $singularWords',
      '${camel}Unavailable':
          '${sentenceCase(pluralWords)} are not available in this build',
    },
```

with `final singularWords = values['singularWords']!;`. Next steps for `--local` replace `apiTip` with:

```dart
      'Set ENABLE_DATABASE=true in every .env that ships $pluralWords (it is '
          'off in .env.prod and .env.example); with it off the screen shows '
          '${camel}Unavailable.',
      'Rows live only on this device and are wiped when a session ends '
          '(sign-out or expiry); see docs/local-persistence.md.',
```

and `authTip` mentions all three routes: `'With auth enabled, /$kebab, /$kebab/new and /$kebab/:id/edit are public; to protect them, give their entries in lib/app/router/route_policy.dart a permission or signedIn: true.'`.

- [ ] **Step 11: Run the generator tests**

Run: `flutter test --no-pub test/tool`
Expected: pass.

- [ ] **Step 12: Prove a generated `--local` feature end to end**

```powershell
dart run tool/generate.dart feature field_notes field_note --local
flutter analyze --fatal-infos --fatal-warnings; dart run tool/check_architecture.dart; dart run tool/check_design_tokens.dart
flutter test --no-pub test/features/field_notes test/drift test/l10n_test.dart test/shared
git checkout -- lib/app lib/l10n drift_schemas test/drift; git clean -fd lib/features/field_notes test/features/field_notes drift_schemas test/drift
git status --short
```

Expected: clean analyze, passing tests, then only this task's changes remain. Fix templates until no manual edit is needed. Also run with `--cached` and `--local` in sequence (`price_lists` then `field_notes`) to prove two database features stack (v3 then v4), then clean up the same way.

- [ ] **Step 13: Inspect the generated screens**

With a generated `field_notes` still in place (repeat Step 12's generate), run the app on the Android emulator (`flutter run -d emulator-5554 --dart-define-from-file=.env.dev` or as `docs/testing.md` says), open `/field-notes` by temporarily calling `context.pushNamed(Routes.fieldNotesName)` from the debugger or a deep link `adb shell am start -a android.intent.action.VIEW -d "bedrock://app/field-notes"`, and check: large text (system font size max), the keyboard over the form, safe areas, and reduced motion. Record findings in the ledger, fix templates, then clean up as in Step 12.

- [ ] **Step 14: Commit**

```powershell
dart format tool test/tool
git add tool test/tool
git commit -m "feat(generator): --local mode" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 10: `verify_generators` covers every mode

**Files:**
- Modify: `tool/verify_generators.dart`

- [ ] **Step 1: Add the two features**

In `_steps`, after the `purchase_orders` step:

```dart
  [
    'dart',
    'run',
    'tool/generate.dart',
    'feature',
    'price_lists',
    'price_list',
    '--cached',
  ],
  [
    'dart',
    'run',
    'tool/generate.dart',
    'feature',
    'field_notes',
    'field_note',
    '--local',
  ],
```

Update the file's header comment: "generates a plain, a `--cached` and a `--local` feature and a component".

- [ ] **Step 2: Run it**

Run: `dart run tool/verify_generators.dart` (background; expect about 6-8 minutes)
Expected: every step passes, including `flutter test` with the migration tests for v1 → v4.

- [ ] **Step 3: Commit**

```powershell
dart format tool
git add tool/verify_generators.dart
git commit -m "test(generator): verify the cached and local modes end to end" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 11: Docs, changelog, full verification

**Files:**
- Modify: `docs/generators.md`, `docs/local-persistence.md`, `CHANGELOG.md`, `docs/superpowers/2026-12-01-react-gap-roadmap.md`, `docs/rules/*` (only if `check_rulebook` requires)

- [ ] **Step 1: `docs/generators.md`**

- Commands block: add the two mode lines.
- New section `## Database modes` after `## Feature`: what `--cached` and `--local` add (the two file tables from spec §3, with `price_lists` / `field_notes` examples), the `app_database.dart` edits, the three post-write commands and that their output (snapshot, steps file, schema test files) is committed, the failure output (remaining commands, revert with git), and that `--local` rows are wiped at sign-out and need `ENABLE_DATABASE`.
- Refusals: add both flags / unknown flag, a missing or duplicated database anchor, `schemaVersion` not found exactly once, an existing table/DAO/data class name.
- Verifying: three features and about 6-8 minutes.
- Changing the templates: mention `feature_cached/`, `feature_local/` overlays and the new placeholders `{{singularCamel}}`, `{{singularKebab}}`, `{{pluralSentence}}`.

- [ ] **Step 2: `docs/local-persistence.md`**

Add an item after "Adding a table": "**Generated features.** `tool/generate.dart feature <plural> <singular> --cached` makes a feature that caches like Items, through `ReadCache` (`lib/core/storage/read_cache.dart`); `--local` makes a device-only CRUD feature. Both add their tables and a migration step for you (docs/generators.md). Local rows are wiped when a session ends, like every table, and a `--local` feature shows a not-available state when `ENABLE_DATABASE` is off." Update item 4 to say Items uses `ReadCache`.

- [ ] **Step 3: CHANGELOG**

Add at the top (newest first), matching the existing heading style:

```markdown
## 2026-12-05 — Generator database modes

- `dart run tool/generate.dart feature <plural> <singular> --cached` scaffolds a list that caches like Items (page 1 per query and every fetched row, fresh for 1 minute, shown for up to 7 days, saved-data notice). `--local` scaffolds a device-only list with a create/edit form and delete. Both add their Drift tables and DAO to `AppDatabase`, raise the schema version, write the migration step and run build_runner and `make-migrations`, so the snapshot and schema tests come with them.
- `--local` rows are wiped when a session ends, like every table; with `ENABLE_DATABASE` off the feature shows a not-available state.
- `ReadCache` (core) holds the stale-while-revalidate logic; Items uses it with unchanged behavior.
- `AppSavedDataBanner` is now a shared widget (catalog: Feedback).
- `verify_generators` generates a plain, a cached and a local feature.
- Breaking for custom code:
  - `ItemsDao.readItem`/`watchItem`/`saveItem`/`deleteItem` are now `readRow`/`watchRow`/`saveRow`/`deleteRow`; `CachedItem` is `StoredRow<Item>`.
  - `SavedDataBanner` (Items) is `AppSavedDataBanner` in `lib/shared/widgets/feedback/`.
  - `anchors` in `tool/generator/wiring.dart` maps a file to a list of markers.
```

- [ ] **Step 4: Full verification**

```powershell
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze --fatal-infos --fatal-warnings
flutter test --no-pub
dart run tool/check_architecture.dart; dart run tool/check_design_tokens.dart; dart run tool/check_material_icons.dart; dart run tool/check_native_config.dart; dart run tool/check_rulebook.dart
dart run build_runner build --delete-conflicting-outputs; dart run drift_dev make-migrations; flutter gen-l10n; git status --short
dart run tool/verify_generators.dart
```

Expected: format clean; analyze "No issues found!"; tests pass except the two known Windows `AppEmptyState` goldens; every check ok; no diff after the generators; `verify_generators` passes.

- [ ] **Step 5: Integration flows on the emulator**

Run the integration flows on the Pixel_9 emulator as `docs/testing.md` describes (5 flows, including "cached Items open offline with the saved-data notice"). Expected: 5 of 5 pass. iOS is not run (no macOS); say so in the report. Do not use the physical device RF8N80AB0DF.

- [ ] **Step 6: Roadmap**

Set row 7 to `| 7 | Generator database modes (--cached, --local) | Done on branch (PR pending) | [spec](specs/2026-12-05-generator-database-modes-design.md) | [plan](plans/2026-12-05-generator-database-modes.md) | 2026-12-05 |`, update the status line, and add a "Sub-project 7 (2026-12-05)" carry-forward entry: `ReadCache` in core; overlays; database anchors; `databaseCommands`; Task 1 rulings; deferred items (offline writes/outbox, detail screen, per-user partitions, retrofitting a mode).

- [ ] **Step 7: Commit**

```powershell
git add docs CHANGELOG.md
git commit -m "docs: generator database modes guide, changelog and roadmap" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

Stop here. Pushing and opening the PR wait for the owner's go-ahead.
