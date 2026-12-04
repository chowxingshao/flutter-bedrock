# Local Database Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The optional Drift database becomes a tested pattern: feature-owned tables in an app-owned database, committed schema snapshots with migration tests, an Items read cache (stale-while-revalidate, online writes), a `watch()`-driven detail provider, and a crash-safe wipe when a session ends.

**Architecture:** `AppDatabase` moves from `lib/core/storage/` to `lib/app/database/` and lists the tables and DAO the Items feature owns (`lib/features/items/data/local/`). `composeDatabase` (app composition) opens it only when `ENABLE_DATABASE` is on, wipes leftover data, and registers a `SessionManager` session-end hook that wipes all tables. Core gains only table-agnostic pieces: `FreshnessPolicy`, `Cached`/`CachedPage`, a cache hook on `PagedListController`, and session-end hooks. `CachedItemRepository` wraps `ItemRepositoryImpl`, saves page 1 of each query and fetched items, skips writes when the session generation changed, and exposes a `watch(id)` stream for the detail screen.

**Tech Stack:** Flutter 3.44.6, Dart 3.12.2, Drift 2.31.0 + drift_dev 2.31.0 (`make-migrations`), drift_flutter, sqlite3 2.9.4 (host tests: `winsqlite3.dll` on Windows, `libsqlite3.so` on Linux), Riverpod 3.2.1, GetIt 9, mocktail, intl.

**Spec:** `docs/superpowers/specs/2026-12-04-local-database-design.md`

## Global Constraints

- Android/iOS only. Branch `feat/local-database`. Do not push, open a PR, merge or release without the owner's explicit go-ahead.
- `lib/core` must not import `features`, `app`, `demo` or `catalog` (`dart run tool/check_architecture.dart`). Features may import `lib/app`.
- Riverpod exposes state/services; GetIt stays at infrastructure/composition boundaries. Network access goes through `BaseApi`. Domain repositories return `Result`.
- Optional services must not initialize while disabled: with `ENABLE_DATABASE=false` no `AppDatabase` is constructed and Items behaves exactly as before.
- Every user-facing string goes in `app_en.arb`, `app_ms.arb`, `app_zh.arb`; run `flutter gen-l10n`. Generated output (`*.g.dart`, `*.steps.dart`, `drift_schemas/**`, `test/drift/**/generated/**`, l10n) is committed, never hand-edited.
- Screens use shared controls (`AppBanner`, `AppButton`, `AppIcon`), semantic tokens (`AppSpacing`) and `AppIcons`.
- Never log secrets or cached payloads.
- No new dependencies; no unrelated upgrades (drift, drift_dev, drift_flutter, sqlite3 stay at their resolved versions).
- Freshness for Items: fresh under 1 minute, stale up to 7 days, expired after. At most 20 cached queries; unreferenced item rows older than 7 days are pruned.
- CHANGELOG entry dated in Kuala Lumpur time. Every commit ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Never delete or rename `// bedrock:anchor` lines. The feature generator is not changed (that is sub-project 7); `dart run tool/verify_generators.dart` must still pass.
- Report unavailable device/macOS checks honestly.

---

## File map

| File | Task | Responsibility |
| --- | --- | --- |
| `drift_schemas/app_database/drift_schema_v1.json` (new) | 1 | snapshot of today's schema |
| `test/core/storage/app_database_test.dart` (new; moved in 4) | 1, 4 | in-memory database tests |
| `.github/workflows/ci.yml` | 1 | host SQLite on Linux when missing |
| `lib/core/storage/freshness.dart` (new) | 2 | `Freshness`, `FreshnessPolicy` |
| `lib/core/storage/cached.dart` (new) | 2 | `Cached<T>`, `CachedPage<T>` |
| `lib/core/session/session_manager.dart` | 3 | `addSessionEndHook` |
| `lib/core/storage/key_value_store.dart` | 3 | `PrefKeys.databaseWipePending` |
| `lib/app/database/app_database.dart` (moved) | 4, 5 | database, migrations, `wipeUserData` |
| `lib/app/database/cache_entries.dart` (new) | 4 | generic JSON cache table |
| `lib/app/database/database_providers.dart` (new) | 4 | `appDatabaseProvider` |
| `lib/app/composition/database_composition.dart` (new) | 4 | `composeDatabase` |
| `lib/core/di/injector.dart`, `lib/core/di/providers.dart`, `lib/bootstrap.dart` | 4 | stop naming the database in core; compose it |
| `lib/features/items/data/local/item_tables.dart` (new) | 5 | `ItemRecords`, `ItemLists`, `ItemListEntries` |
| `lib/features/items/data/local/items_dao.dart` (new) | 5 | `ItemsDao` |
| `build.yaml` (new), `lib/app/database/app_database.steps.dart` (generated), `test/drift/**` | 5 | migration tooling and tests |
| `tool/check_coverage.dart`, `docs/rules/architecture.md` | 5 | generated `.steps.dart`; schema rule |
| `lib/core/state/paged_list.dart`, `lib/core/state/paged_list_controller.dart` | 6 | cache hook, `cachedAt`, `revalidateError` |
| `lib/features/items/data/cached_item_repository.dart` (new) | 7 | cached repository and `watch(id)` |
| `lib/features/items/presentation/controllers/items_controller.dart` | 8 | providers, hook, `itemProvider` stream |
| `lib/features/items/presentation/widgets/saved_data_banner.dart` (new) | 8 | saved-data notice |
| `lib/features/items/presentation/screens/items_screen.dart`, `item_detail_screen.dart`, `item_form_screen.dart` | 8 | banner; `Cached<Item>` |
| `lib/l10n/app_{en,ms,zh}.arb` + generated | 8 | `cachedDataNotice` |
| `.env.dev`, `.env.staging` | 8 | `ENABLE_DATABASE=true` |
| `lib/demo/mock_dio_adapter.dart`, `integration_test/bedrock_test.dart` | 9 | `MockScenario.offline`; offline flow |
| `docs/**`, `CHANGELOG.md` | 10 | guides, changelog, roadmap |

---

### Task 0: Baseline

**Files:** none changed.

- [ ] **Step 1: Toolchain and branch**

Run: `flutter --version` → expect `Flutter 3.44.6`. Run: `git status -sb` → expect `## feat/local-database`, clean (the spec and this plan are already committed). Anything else: STOP and report.

- [ ] **Step 2: Baseline tests and guards**

Run: `flutter pub get` (expect no `pubspec.lock` change), then `flutter test --no-pub`.
Expected: everything passes except the two Windows-only `AppEmptyState` goldens (`test/goldens/shared_widgets_golden_test.dart`), which fail on Windows by design (`docs/testing.md`). Record the pass count.
Run: `flutter analyze --fatal-infos --fatal-warnings`, `dart run tool/check_architecture.dart`, `dart run tool/check_design_tokens.dart`, `dart run tool/check_material_icons.dart`, `dart run tool/check_native_config.dart`, `dart run tool/check_rulebook.dart`. Expected: all clean.

---

### Task 1: Record schema v1 and prove host SQLite

**Files:**
- Create: `drift_schemas/app_database/drift_schema_v1.json` (generated)
- Create: `test/core/storage/app_database_test.dart`
- Modify: `.github/workflows/ci.yml` (Analyze & test job, before `- name: Test`)

**Interfaces:**
- Consumes: `AppDatabase([QueryExecutor?])`, `putCache`, `readCache`, `deleteCache`, `clearCache` (existing, `lib/core/storage/app_database.dart`).
- Produces: the v1 snapshot that Task 5's `make-migrations` uses as the starting point.

- [ ] **Step 1: Dump v1 from the unchanged database**

Run: `dart run drift_dev schema dump lib/core/storage/app_database.dart drift_schemas/app_database/drift_schema_v1.json`
Expected: the file exists and contains `"version":` … and a `cache_entries` table with columns `key`, `value`, `updated_at`. Do not edit it.

- [ ] **Step 2: Write the in-memory database test**

```dart
// test/core/storage/app_database_test.dart
import 'package:drift/native.dart';
import 'package:flutter_bedrock/core/storage/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase database;

  setUp(() => database = AppDatabase(NativeDatabase.memory()));
  tearDown(() => database.close());

  test('cache entries round-trip, update, and delete', () async {
    expect(await database.readCache('k'), isNull);
    await database.putCache('k', 'v1');
    await database.putCache('k', 'v2');
    expect((await database.readCache('k'))!.value, 'v2');
    await database.deleteCache('k');
    expect(await database.readCache('k'), isNull);
  });

  test('clearCache removes every entry', () async {
    await database.putCache('a', '1');
    await database.putCache('b', '2');
    await database.clearCache();
    expect(await database.readCache('a'), isNull);
    expect(await database.readCache('b'), isNull);
  });
}
```

- [ ] **Step 3: Run it**

Run: `flutter test --no-pub test/core/storage/app_database_test.dart`
Expected: PASS (2 tests). This proves sqlite3 loads on Windows (`winsqlite3.dll`). If it fails with `Failed to load dynamic library`, STOP and report the message.

- [ ] **Step 4: Linux host SQLite in CI**

In `.github/workflows/ci.yml`, in the `Analyze & test` job, insert directly above `      - name: Test`:

```yaml
      # Database tests open an in-memory SQLite through package:sqlite3, which
      # needs libsqlite3.so on the host. Install it only when the runner lacks it.
      - name: Ensure host SQLite
        run: |
          if ! ldconfig -p | grep -q 'libsqlite3.so '; then
            sudo apt-get update
            sudo apt-get install -y libsqlite3-dev
          fi
```

Any other job that runs `flutter test` over the whole suite (search `ci.yml` for `flutter test`) gets the same step above its test step.

- [ ] **Step 5: Commit**

```bash
git add drift_schemas test/core/storage/app_database_test.dart .github/workflows/ci.yml
git commit -m "test(database): record schema v1 and test the cache on an in-memory database" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Freshness policy and cached value types

**Files:**
- Create: `lib/core/storage/freshness.dart`
- Create: `lib/core/storage/cached.dart`
- Test: `test/core/storage/freshness_test.dart`

**Interfaces:**
- Produces:
  - `enum Freshness { fresh, stale, expired }`
  - `class FreshnessPolicy { FreshnessPolicy({required Duration maxAge, required Duration maxStale, DateTime Function()? now}); final Duration maxAge; final Duration maxStale; Freshness of(DateTime cachedAt); }`
  - `class CachedPage<T> { const CachedPage({required List<T> items, required int total, required DateTime cachedAt}); }`
  - `class Cached<T> { const Cached(T value, {DateTime? cachedAt, AppException? revalidateError}); final T value; final DateTime? cachedAt; final AppException? revalidateError; }`

- [ ] **Step 1: Write the failing test**

```dart
// test/core/storage/freshness_test.dart
import 'package:flutter_bedrock/core/storage/freshness.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 4, 12);
  final policy = FreshnessPolicy(
    maxAge: const Duration(minutes: 1),
    maxStale: const Duration(days: 7),
    now: () => now,
  );

  test('younger than maxAge is fresh', () {
    expect(policy.of(now), Freshness.fresh);
    expect(policy.of(now.subtract(const Duration(seconds: 59))), Freshness.fresh);
  });

  test('from maxAge up to maxStale is stale', () {
    expect(policy.of(now.subtract(const Duration(minutes: 1))), Freshness.stale);
    expect(
      policy.of(now.subtract(const Duration(days: 7, seconds: -1))),
      Freshness.stale,
    );
  });

  test('maxStale or older is expired', () {
    expect(policy.of(now.subtract(const Duration(days: 7))), Freshness.expired);
    expect(policy.of(now.subtract(const Duration(days: 30))), Freshness.expired);
  });

  test('a time in the future counts as fresh', () {
    expect(policy.of(now.add(const Duration(hours: 1))), Freshness.fresh);
  });
}
```

- [ ] **Step 2: Run it to see it fail**

Run: `flutter test --no-pub test/core/storage/freshness_test.dart`
Expected: FAIL — `Target of URI doesn't exist: 'package:flutter_bedrock/core/storage/freshness.dart'`.

- [ ] **Step 3: Implement**

```dart
// lib/core/storage/freshness.dart
/// How usable a cached value is.
enum Freshness {
  /// Show it; no request needed.
  fresh,

  /// Show it, and fetch a newer one in the background.
  stale,

  /// Too old to show; load from the network.
  expired,
}

/// Turns the time a value was cached into a [Freshness]
/// (docs/local-persistence.md).
class FreshnessPolicy {
  FreshnessPolicy({
    required this.maxAge,
    required this.maxStale,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  /// Younger than this is [Freshness.fresh].
  final Duration maxAge;

  /// Younger than this (and at least [maxAge]) is [Freshness.stale];
  /// anything older is [Freshness.expired].
  final Duration maxStale;

  final DateTime Function() _now;

  Freshness of(DateTime cachedAt) {
    final age = _now().difference(cachedAt);
    if (age < maxAge) return Freshness.fresh;
    if (age < maxStale) return Freshness.stale;
    return Freshness.expired;
  }
}
```

```dart
// lib/core/storage/cached.dart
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
```

- [ ] **Step 4: Run the test**

Run: `flutter test --no-pub test/core/storage/freshness_test.dart`
Expected: PASS (4 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/core/storage/freshness.dart lib/core/storage/cached.dart test/core/storage/freshness_test.dart
git commit -m "feat(core): freshness policy and cached value types" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Session-end hooks and the wipe flag key

**Files:**
- Modify: `lib/core/session/session_manager.dart` (`_end`, new `addSessionEndHook`)
- Modify: `lib/core/storage/key_value_store.dart` (`PrefKeys`)
- Test: `test/core/session/session_manager_test.dart` (append)

**Interfaces:**
- Produces:
  - `VoidCallback SessionManager.addSessionEndHook(Future<void> Function(SignOutReason reason) hook)` — returns an unregister callback.
  - `PrefKeys.databaseWipePending = 'flutter_bedrock.database_wipe_pending'`.

- [ ] **Step 1: Write the failing tests**

Append inside `main()` of `test/core/session/session_manager_test.dart` (it already has `storage`, `session`, and `setUp` stubbing `delete`):

```dart
  group('session-end hooks', () {
    test('run with the reason before listeners hear the sign-out', () async {
      final events = <String>[];
      session
        ..addSessionEndHook((reason) async => events.add('hook:${reason.name}'))
        ..addListener(() => events.add('notified'));

      await session.signOut();
      await session.expireSession();

      expect(events, ['hook:user', 'notified', 'hook:expired', 'notified']);
    });

    test('a throwing hook neither blocks sign-out nor later hooks', () async {
      final ran = <int>[];
      var notified = 0;
      session
        ..addSessionEndHook((_) async => throw StateError('boom'))
        ..addSessionEndHook((_) async => ran.add(2))
        ..addListener(() => notified++);

      await session.signOut();

      expect(ran, [2]);
      expect(notified, 1);
      expect(session.status, AuthStatus.unauthenticated);
    });

    test('an unregistered hook no longer runs', () async {
      var calls = 0;
      final unregister = session.addSessionEndHook((_) async => calls++);
      unregister();
      await session.signOut();
      expect(calls, 0);
    });
  });
```

- [ ] **Step 2: Run them to see them fail**

Run: `flutter test --no-pub test/core/session/session_manager_test.dart`
Expected: FAIL — `The method 'addSessionEndHook' isn't defined for the type 'SessionManager'`.

- [ ] **Step 3: Implement**

In `lib/core/session/session_manager.dart`, add a field after `int _generation = 0;`:

```dart
  final List<Future<void> Function(SignOutReason)> _endHooks = [];
```

Add this method after `acknowledgeSignOutReason()`:

```dart
  /// Runs [hook] every time a session ends (sign-out or expiry), after the
  /// tokens are cleared and before listeners (the router) hear about it, so
  /// work such as wiping cached user data finishes before the next screen or
  /// sign-in. A hook that throws is ignored here: log inside the hook. Returns
  /// a callback that unregisters it.
  VoidCallback addSessionEndHook(Future<void> Function(SignOutReason) hook) {
    _endHooks.add(hook);
    return () => _endHooks.remove(hook);
  }
```

Replace the `finally` block of `_end` so hooks run before the notification, even when deleting tokens fails:

```dart
    } finally {
      for (final hook in List.of(_endHooks)) {
        try {
          await hook(reason);
        } on Object {
          // A hook logs its own failure; it must never block the sign-out.
        }
      }
      // Memory already says signed out: listeners (the router) must hear it
      // even when storage fails.
      notifyListeners();
    }
```

In `lib/core/storage/key_value_store.dart`, add to `PrefKeys` after `apiBaseUrl`:

```dart

  /// Set while `composeDatabase` wipes user data; a leftover value means the
  /// wipe did not finish, and the next launch wipes before reading.
  static const databaseWipePending = 'flutter_bedrock.database_wipe_pending';
```

- [ ] **Step 4: Run the tests**

Run: `flutter test --no-pub test/core/session/`
Expected: PASS (all session tests, including the three new ones).

- [ ] **Step 5: Commit**

```bash
git add lib/core/session/session_manager.dart lib/core/storage/key_value_store.dart test/core/session/session_manager_test.dart
git commit -m "feat(session): session-end hooks run before listeners are notified" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Move the database to the app layer and compose it

The schema stays at v1 in this task; Task 5 adds the Items tables.

**Files:**
- Move: `lib/core/storage/app_database.dart` → `lib/app/database/app_database.dart` (and its `.g.dart`, regenerated)
- Create: `lib/app/database/cache_entries.dart`
- Create: `lib/app/database/database_providers.dart`
- Create: `lib/app/composition/database_composition.dart`
- Modify: `lib/core/di/injector.dart:12,38-40,82`, `lib/core/di/providers.dart:8,65-67`, `lib/bootstrap.dart`, `integration_test/bedrock_test.dart` (launch helper), `test/app/composition/app_services_test.dart:8`
- Move: `test/core/storage/app_database_test.dart` → `test/app/database/app_database_test.dart`
- Test: `test/app/composition/database_composition_test.dart`

**Interfaces:**
- Consumes: `SessionManager.addSessionEndHook`, `PrefKeys.databaseWipePending` (Task 3).
- Produces:
  - `AppDatabase.wipeUserData() → Future<void>`; `static const Set<String> AppDatabase.keptOnWipe`.
  - `appDatabaseProvider = Provider<AppDatabase?>` in `lib/app/database/database_providers.dart`.
  - `Future<AppDatabase?> composeDatabase({required bool enabled, required bool authEnabled, required SessionManager session, required KeyValueStore store, required AppLogger logger, QueryExecutor? executor})`.

- [ ] **Step 1: Move the files**

```bash
mkdir -p lib/app/database test/app/database
git mv lib/core/storage/app_database.dart lib/app/database/app_database.dart
git rm -q lib/core/storage/app_database.g.dart
git mv test/core/storage/app_database_test.dart test/app/database/app_database_test.dart
```

- [ ] **Step 2: Split the table and add `wipeUserData`**

```dart
// lib/app/database/cache_entries.dart
import 'package:drift/drift.dart';

/// A generic key/value cache of JSON payloads, for features that do not need
/// typed tables. Typed tables live in their feature (`data/local/`).
class CacheEntries extends Table {
  /// Logical cache key (e.g. `profile`).
  TextColumn get key => text()();

  /// Raw cached payload, typically JSON-encoded.
  TextColumn get value => text()();

  /// When this entry was last written, for freshness checks.
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
```

Replace `lib/app/database/app_database.dart` with:

```dart
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter_bedrock/app/database/cache_entries.dart';

part 'app_database.g.dart';

/// The app's SQLite database (Drift). Features own their tables and DAOs
/// (`lib/features/<name>/data/local/`); this class lists them.
///
/// Lifecycle: `composeDatabase` opens it only when ENABLE_DATABASE is on,
/// wipes it when a session ends (sign-out or expiry), and GetIt closes it in
/// `disposeDependencies`. See docs/local-persistence.md.
@DriftDatabase(tables: [CacheEntries])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 1;

  /// Tables [wipeUserData] keeps. Empty: every table holds user data.
  static const Set<String> keptOnWipe = {};

  /// Deletes every row of every table not in [keptOnWipe], in one
  /// transaction (children before parents).
  Future<void> wipeUserData() => transaction(() async {
    for (final table in allTables.toList().reversed) {
      if (keptOnWipe.contains(table.actualTableName)) continue;
      await delete(table).go();
    }
  });

  /// Upserts a cache entry.
  Future<void> putCache(String key, String value) async {
    await into(cacheEntries).insertOnConflictUpdate(
      CacheEntriesCompanion.insert(
        key: key,
        value: value,
        updatedAt: DateTime.now(),
      ),
    );
  }

  /// Reads a cache entry, or `null` if absent.
  Future<CacheEntry?> readCache(String key) {
    return (select(
      cacheEntries,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
  }

  /// Removes a single cache entry.
  Future<void> deleteCache(String key) async {
    await (delete(cacheEntries)..where((t) => t.key.equals(key))).go();
  }

  /// Clears the generic cache table.
  Future<void> clearCache() => delete(cacheEntries).go();

  static QueryExecutor _openConnection() => driftDatabase(name: 'app_cache');
}
```

Update the test import in `test/app/database/app_database_test.dart` to `package:flutter_bedrock/app/database/app_database.dart` and append:

```dart
  test('wipeUserData empties every table', () async {
    await database.putCache('a', '1');
    await database.wipeUserData();
    for (final table in database.allTables) {
      final rows = await database.select(table).get();
      expect(rows, isEmpty, reason: table.actualTableName);
    }
  });
```

- [ ] **Step 3: Providers and composition**

```dart
// lib/app/database/database_providers.dart
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The local database, or `null` when ENABLE_DATABASE is off (or the startup
/// wipe failed). Features fall back to the network when it is `null`.
final appDatabaseProvider = Provider<AppDatabase?>(
  (ref) => getIt.isRegistered<AppDatabase>() ? getIt<AppDatabase>() : null,
);
```

```dart
// lib/app/composition/database_composition.dart
import 'package:drift/drift.dart' show QueryExecutor;
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';

/// Opens the local database when [enabled] and registers it in GetIt (closed
/// by `disposeDependencies`). Call before `composeAuth`, so a restore that
/// expires the session already wipes.
///
/// - A wipe left unfinished by an earlier run ([PrefKeys.databaseWipePending])
///   runs before anything can read the data. If it fails, this launch runs
///   without the database (returns `null`) and the next launch tries again.
/// - With [authEnabled], every session end wipes all user data.
///
/// Returns `null` without constructing anything when [enabled] is false.
Future<AppDatabase?> composeDatabase({
  required bool enabled,
  required bool authEnabled,
  required SessionManager session,
  required KeyValueStore store,
  required AppLogger logger,
  QueryExecutor? executor,
}) async {
  if (!enabled) return null;
  final database = AppDatabase(executor);
  if (store.getBool(PrefKeys.databaseWipePending) ?? false) {
    try {
      await _wipe(database, store);
    } on Object catch (error, stackTrace) {
      logger.handle(
        error,
        stackTrace,
        message: 'Pending database wipe failed; running without the database',
      );
      await database.close();
      return null;
    }
  }
  VoidCallback? unregister;
  if (authEnabled) {
    unregister = session.addSessionEndHook((_) async {
      try {
        await _wipe(database, store);
      } on Object catch (error, stackTrace) {
        logger.handle(
          error,
          stackTrace,
          message: 'Database wipe failed; retried at next launch',
        );
      }
    });
  }
  getIt.registerSingleton<AppDatabase>(
    database,
    dispose: (db) async {
      unregister?.call();
      await db.close();
    },
  );
  return database;
}

Future<void> _wipe(AppDatabase database, KeyValueStore store) async {
  await store.setBool(PrefKeys.databaseWipePending, value: true);
  await database.wipeUserData();
  await store.remove(PrefKeys.databaseWipePending);
}
```

Add `import 'package:flutter/foundation.dart' show VoidCallback;` to the composition file.

- [ ] **Step 4: Remove the database from core**

- `lib/core/di/injector.dart`: delete `import 'package:flutter_bedrock/core/storage/app_database.dart';`, the block `if (env.capabilities.database) { getIt.registerSingleton<AppDatabase>(AppDatabase()); }`, and the line `if (getIt.isRegistered<AppDatabase>()) await getIt<AppDatabase>().close();` in `disposeDependencies` (GetIt's `dispose:` closes it now). Change the doc line `/// storage, database, session, repositories).` to `/// storage, session, repositories). The database is registered by composeDatabase.`
- `lib/core/di/providers.dart`: delete the `app_database.dart` import and the `appDatabaseProvider` declaration (it now lives in `lib/app/database/database_providers.dart`).
- `test/app/composition/app_services_test.dart`: change the import to `package:flutter_bedrock/app/database/app_database.dart`.

- [ ] **Step 5: Compose in bootstrap and in the integration helper**

In `lib/bootstrap.dart`, add `import 'package:flutter_bedrock/app/composition/database_composition.dart';` and `import 'package:flutter_bedrock/core/storage/key_value_store.dart';`, and insert directly above `final auth = await composeAuth(`:

```dart
      // Before composeAuth: a restore that expires the session must already
      // find the wipe hook registered.
      await composeDatabase(
        enabled: env.capabilities.database,
        authEnabled: env.capabilities.auth,
        session: getIt<SessionManager>(),
        store: getIt<KeyValueStore>(),
        logger: logger,
      );
```

Update step 5 of the doc comment above `bootstrap` to: `/// 5. Compose the database (when enabled) and auth (register the session refresher), then restore any persisted session before the first frame.`

In `integration_test/bedrock_test.dart`, `launch`: add `import 'package:flutter_bedrock/app/composition/database_composition.dart';` and `import 'package:flutter_bedrock/core/logging/app_logger.dart';`, then insert after `final store = getIt<KeyValueStore>();`:

```dart
    await composeDatabase(
      enabled: env.capabilities.database,
      authEnabled: auth,
      session: getIt<SessionManager>(),
      store: store,
      logger: getIt<AppLogger>(),
    );
```

- [ ] **Step 6: Write the composition tests**

```dart
// test/app/composition/database_composition_test.dart
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_bedrock/app/composition/database_composition.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockSecureStorage extends Mock implements SecureStorage {}

void main() {
  late KeyValueStore store;
  late SessionManager session;
  late Directory temp;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await KeyValueStore.create();
    final secure = _MockSecureStorage();
    when(() => secure.delete(any())).thenAnswer((_) async {});
    session = SessionManager(secure);
    temp = Directory.systemTemp.createTempSync('bedrock_db_');
  });

  tearDown(() async {
    await getIt.reset();
    temp.deleteSync(recursive: true);
  });

  Future<AppDatabase?> compose({
    bool enabled = true,
    bool authEnabled = true,
    NativeDatabase? executor,
  }) => composeDatabase(
    enabled: enabled,
    authEnabled: authEnabled,
    session: session,
    store: store,
    logger: AppLogger(),
    executor: executor ?? NativeDatabase.memory(),
  );

  File file() => File('${temp.path}/app.sqlite');

  test('disabled: nothing is constructed or registered', () async {
    expect(await compose(enabled: false), isNull);
    expect(getIt.isRegistered<AppDatabase>(), isFalse);
  });

  test('a session end wipes the database and clears the flag', () async {
    final database = (await compose())!;
    expect(getIt<AppDatabase>(), same(database));
    await database.putCache('k', 'v');

    await session.signOut();

    expect(await database.readCache('k'), isNull);
    expect(store.getBool(PrefKeys.databaseWipePending), isNull);
  });

  test('with auth off a session end wipes nothing', () async {
    final database = (await compose(authEnabled: false))!;
    await database.putCache('k', 'v');
    await session.signOut();
    expect(await database.readCache('k'), isNotNull);
  });

  test('a leftover wipe runs before the database is returned', () async {
    final first = AppDatabase(NativeDatabase(file()));
    await first.putCache('k', 'v');
    await first.close();
    await store.setBool(PrefKeys.databaseWipePending, value: true);

    final database = (await compose(executor: NativeDatabase(file())))!;

    expect(await database.readCache('k'), isNull);
    expect(store.getBool(PrefKeys.databaseWipePending), isNull);
  });

  test('a failing leftover wipe runs this launch without the database', () async {
    final first = AppDatabase(NativeDatabase(file()));
    await first.putCache('k', 'v');
    await first.customStatement(
      'CREATE TRIGGER keep_cache BEFORE DELETE ON cache_entries '
      "BEGIN SELECT RAISE(ABORT, 'wipe blocked'); END",
    );
    await first.close();
    await store.setBool(PrefKeys.databaseWipePending, value: true);

    expect(await compose(executor: NativeDatabase(file())), isNull);
    expect(getIt.isRegistered<AppDatabase>(), isFalse);
    expect(store.getBool(PrefKeys.databaseWipePending), isTrue);
  });

  test('resetting GetIt (disposeDependencies) closes the database', () async {
    final database = (await compose())!;
    await getIt.reset();
    await expectLater(database.readCache('k'), throwsA(anything));
  });
}
```

- [ ] **Step 7: Regenerate and run**

Run: `dart run build_runner build --delete-conflicting-outputs`
Expected: `lib/app/database/app_database.g.dart` is written; no other generated file changes (check `git status`).
Run: `flutter test --no-pub test/app/ test/core/`
Expected: PASS.
Run: `dart run tool/check_architecture.dart` and `flutter analyze --fatal-infos --fatal-warnings`
Expected: clean. `grep -rn "app_database" lib/core` prints nothing.

- [ ] **Step 8: Commit**

```bash
git add -A lib/app lib/core lib/bootstrap.dart integration_test test/app test/core
git commit -m "refactor(database): app-owned database composed in bootstrap, wiped on session end" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Items tables, DAO, schema v2 and migration tests

**Files:**
- Create: `lib/features/items/data/local/item_tables.dart`
- Create: `lib/features/items/data/local/items_dao.dart` (+ generated `items_dao.g.dart`)
- Create: `build.yaml`
- Modify: `lib/app/database/app_database.dart` (tables, DAO, version 2, migration)
- Generated: `lib/app/database/app_database.steps.dart`, `drift_schemas/app_database/drift_schema_v2.json`, `test/drift/app_database/**`
- Create: `test/drift/schema_version_test.dart`
- Modify: `tool/check_coverage.dart`, `test/tool/check_coverage_test.dart`, `analysis_options.yaml` (only if Step 7 needs it), `docs/rules/architecture.md`
- Test: `test/features/items/items_dao_test.dart`

**Interfaces:**
- Consumes: `PageSlice<T>` (`lib/core/state/paged_list.dart`), `CachedPage<T>` (Task 2), `Item` (`lib/features/items/domain/item.dart`).
- Produces (`ItemsDao`, reached as `AppDatabase.itemsDao`):
  - `typedef CachedItem = ({Item item, DateTime cachedAt});`
  - `static const int maxQueries = 20; static const Duration keepFor = Duration(days: 7);`
  - `Future<void> saveFirstPage(String queryKey, PageSlice<Item> slice, DateTime now)`
  - `Future<CachedPage<Item>?> readFirstPage(String queryKey)`
  - `Future<CachedItem?> readItem(String id)`, `Stream<CachedItem?> watchItem(String id)`
  - `Future<void> saveItem(Item item, DateTime now)`, `Future<void> deleteItem(String id)`, `Future<void> clearListOrders()`

Drift stores `DateTime` as whole seconds: compare times read back with values that have no milliseconds.

- [ ] **Step 1: Tables**

```dart
// lib/features/items/data/local/item_tables.dart
import 'package:drift/drift.dart';

/// One row per item the app has fetched.
class ItemRecords extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get description => text()();
  TextColumn get status => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  /// When this row was written, for freshness and pruning.
  DateTimeColumn get cachedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// One row per cached list query (its first page), so an empty result is
/// cached too.
class ItemLists extends Table {
  TextColumn get queryKey => text()();
  IntColumn get total => integer()();
  DateTimeColumn get cachedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {queryKey};
}

/// The order of the items on a cached first page.
class ItemListEntries extends Table {
  TextColumn get queryKey => text().references(
    ItemLists,
    #queryKey,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get position => integer()();
  TextColumn get itemId => text().references(
    ItemRecords,
    #id,
    onDelete: KeyAction.cascade,
  )();

  @override
  Set<Column<Object>> get primaryKey => {queryKey, position};
}
```

- [ ] **Step 2: Write the failing DAO tests**

```dart
// test/features/items/items_dao_test.dart
import 'package:drift/native.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/features/items/data/local/items_dao.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_test/flutter_test.dart';

Item _item(String id, {String? name}) => Item(
  id: id,
  name: name ?? 'Item $id',
  description: '',
  status: 'active',
  createdAt: DateTime(2026),
  updatedAt: DateTime(2026),
);

void main() {
  final now = DateTime(2026, 12, 4, 12);
  late AppDatabase database;
  late ItemsDao dao;

  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    dao = database.itemsDao;
  });
  tearDown(() => database.close());

  test('a saved first page reads back in order with its total', () async {
    await dao.saveFirstPage(
      'q=lamp',
      PageSlice(items: [_item('2'), _item('1')], total: 7),
      now,
    );

    final page = (await dao.readFirstPage('q=lamp'))!;
    expect(page.items.map((i) => i.id), ['2', '1']);
    expect(page.total, 7);
    expect(page.cachedAt, now);
    expect(await dao.readFirstPage('other'), isNull);
  });

  test('an empty first page is cached', () async {
    await dao.saveFirstPage('q=none', const PageSlice(items: [], total: 0), now);
    final page = (await dao.readFirstPage('q=none'))!;
    expect(page.items, isEmpty);
    expect(page.total, 0);
  });

  test('saving a query again replaces its order', () async {
    await dao.saveFirstPage('', PageSlice(items: [_item('1'), _item('2')], total: 2), now);
    await dao.saveFirstPage('', PageSlice(items: [_item('3')], total: 1), now);
    expect((await dao.readFirstPage(''))!.items.map((i) => i.id), ['3']);
  });

  test('only the 20 most recent queries are kept', () async {
    for (var i = 0; i < 21; i++) {
      await dao.saveFirstPage(
        'q=$i',
        PageSlice(items: [_item('$i')], total: 1),
        now.add(Duration(minutes: i)),
      );
    }
    expect(await dao.readFirstPage('q=0'), isNull);
    expect(await dao.readFirstPage('q=1'), isNotNull);
    expect(await dao.readFirstPage('q=20'), isNotNull);
  });

  test('old rows that no list uses are pruned when a page is saved', () async {
    await dao.saveItem(_item('old'), now.subtract(const Duration(days: 8)));
    await dao.saveFirstPage(
      'a',
      PageSlice(items: [_item('kept')], total: 1),
      now.subtract(const Duration(days: 8)),
    );
    await dao.saveFirstPage('b', PageSlice(items: [_item('new')], total: 1), now);

    expect(await dao.readItem('old'), isNull);
    expect(await dao.readItem('kept'), isNotNull);
  });

  test('watchItem follows saves and deletes', () async {
    final events = <String?>[];
    final sub = dao.watchItem('1').listen((row) => events.add(row?.item.name));
    addTearDown(sub.cancel);
    await pumpEventQueue();
    await dao.saveItem(_item('1', name: 'A'), now);
    await pumpEventQueue();
    await dao.saveItem(_item('1', name: 'B'), now);
    await pumpEventQueue();
    await dao.deleteItem('1');
    await pumpEventQueue();

    expect(events, [null, 'A', 'B', null]);
  });

  test('deleting an item removes it from cached pages', () async {
    await dao.saveFirstPage('', PageSlice(items: [_item('1'), _item('2')], total: 2), now);
    await dao.deleteItem('1');
    expect((await dao.readFirstPage(''))!.items.map((i) => i.id), ['2']);
  });

  test('clearListOrders forgets every page but keeps the rows', () async {
    await dao.saveFirstPage('', PageSlice(items: [_item('1')], total: 1), now);
    await dao.clearListOrders();
    expect(await dao.readFirstPage(''), isNull);
    expect(await dao.readItem('1'), isNotNull);
  });

  test('wipeUserData empties the Items tables', () async {
    await dao.saveFirstPage('', PageSlice(items: [_item('1')], total: 1), now);
    await database.wipeUserData();
    expect(await dao.readFirstPage(''), isNull);
    expect(await dao.readItem('1'), isNull);
  });
}
```

- [ ] **Step 3: Run them to see them fail**

Run: `flutter test --no-pub test/features/items/items_dao_test.dart`
Expected: FAIL — `items_dao.dart` does not exist.

- [ ] **Step 4: Implement the DAO**

```dart
// lib/features/items/data/local/items_dao.dart
import 'package:drift/drift.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/features/items/data/local/item_tables.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';

part 'items_dao.g.dart';

/// An item as the database stored it.
typedef CachedItem = ({Item item, DateTime cachedAt});

/// Local storage for Items: the first page of each list query and every item
/// the app fetched (docs/local-persistence.md).
@DriftAccessor(tables: [ItemRecords, ItemLists, ItemListEntries])
class ItemsDao extends DatabaseAccessor<AppDatabase> with _$ItemsDaoMixin {
  ItemsDao(super.attachedDatabase);

  /// Cached list queries kept; the oldest is dropped beyond this.
  static const maxQueries = 20;

  /// Item rows no list uses are pruned after this.
  static const keepFor = Duration(days: 7);

  /// Stores [slice] as the first page of [queryKey], replacing any earlier
  /// one, then drops the oldest queries beyond [maxQueries] and prunes rows
  /// older than [keepFor] that no list uses.
  Future<void> saveFirstPage(
    String queryKey,
    PageSlice<Item> slice,
    DateTime now,
  ) => transaction(() async {
    for (final item in slice.items) {
      await into(itemRecords).insertOnConflictUpdate(_record(item, now));
    }
    await into(itemLists).insertOnConflictUpdate(
      ItemListsCompanion.insert(
        queryKey: queryKey,
        total: slice.total,
        cachedAt: now,
      ),
    );
    await (delete(
      itemListEntries,
    )..where((e) => e.queryKey.equals(queryKey))).go();
    await batch(
      (b) => b.insertAll(itemListEntries, [
        for (final (position, item) in slice.items.indexed)
          ItemListEntriesCompanion.insert(
            queryKey: queryKey,
            position: position,
            itemId: item.id,
          ),
      ]),
    );
    await _evict(now);
  });

  Future<CachedPage<Item>?> readFirstPage(String queryKey) async {
    final list = await (select(
      itemLists,
    )..where((l) => l.queryKey.equals(queryKey))).getSingleOrNull();
    if (list == null) return null;
    final query =
        select(itemListEntries).join([
            innerJoin(
              itemRecords,
              itemRecords.id.equalsExp(itemListEntries.itemId),
            ),
          ])
          ..where(itemListEntries.queryKey.equals(queryKey))
          ..orderBy([OrderingTerm.asc(itemListEntries.position)]);
    final rows = await query.get();
    return CachedPage(
      items: [for (final row in rows) _item(row.readTable(itemRecords))],
      total: list.total,
      cachedAt: list.cachedAt,
    );
  }

  Future<CachedItem?> readItem(String id) =>
      _byId(id).getSingleOrNull().then(_cached);

  /// Emits the row now and after every change to it (`null` when absent).
  Stream<CachedItem?> watchItem(String id) =>
      _byId(id).watchSingleOrNull().map(_cached);

  Future<void> saveItem(Item item, DateTime now) async {
    await into(itemRecords).insertOnConflictUpdate(_record(item, now));
  }

  /// Deletes the row; its places on cached pages go with it.
  Future<void> deleteItem(String id) async {
    await (delete(itemRecords)..where((r) => r.id.equals(id))).go();
  }

  /// Forgets every cached page (positions and totals changed); rows stay.
  Future<void> clearListOrders() async {
    await delete(itemLists).go();
  }

  SimpleSelectStatement<$ItemRecordsTable, ItemRecord> _byId(String id) =>
      select(itemRecords)..where((r) => r.id.equals(id));

  Future<void> _evict(DateTime now) async {
    final keys = await (select(itemLists)
          ..orderBy([(l) => OrderingTerm.desc(l.cachedAt)]))
        .map((l) => l.queryKey)
        .get();
    if (keys.length > maxQueries) {
      await (delete(
        itemLists,
      )..where((l) => l.queryKey.isIn(keys.skip(maxQueries)))).go();
    }
    final used = selectOnly(itemListEntries)
      ..addColumns([itemListEntries.itemId]);
    await (delete(itemRecords)..where(
          (r) =>
              r.cachedAt.isSmallerThanValue(now.subtract(keepFor)) &
              r.id.isNotInQuery(used),
        ))
        .go();
  }

  static CachedItem? _cached(ItemRecord? row) =>
      row == null ? null : (item: _item(row), cachedAt: row.cachedAt);

  static Item _item(ItemRecord row) => Item(
    id: row.id,
    name: row.name,
    description: row.description,
    status: row.status,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );

  static ItemRecordsCompanion _record(Item item, DateTime now) =>
      ItemRecordsCompanion.insert(
        id: item.id,
        name: item.name,
        description: item.description,
        status: item.status,
        createdAt: item.createdAt,
        updatedAt: item.updatedAt,
        cachedAt: now,
      );
}
```

- [ ] **Step 5: Database v2 with the migration**

The steps file the migration needs is generated from the schema, so this happens in two passes: tables and version first (this step), the `migration` getter after generation (Step 6).

In `lib/app/database/app_database.dart`:
- Add imports: `import 'package:flutter_bedrock/features/items/data/local/item_tables.dart';`, `import 'package:flutter_bedrock/features/items/data/local/items_dao.dart';`.
- Change the annotation to:

```dart
@DriftDatabase(
  tables: [CacheEntries, ItemRecords, ItemLists, ItemListEntries],
  daos: [ItemsDao],
)
```

- Change `schemaVersion` to `2`. Do not add the `migration` getter yet.

The getter added in Step 6 (after `make-migrations` has written `app_database.steps.dart`):

```dart
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: stepByStep(
      from1To2: (m, schema) async {
        await m.createTable(schema.itemRecords);
        await m.createTable(schema.itemLists);
        await m.createTable(schema.itemListEntries);
      },
    ),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
```

Create `build.yaml` at the repository root:

```yaml
targets:
  $default:
    builders:
      drift_dev:
        options:
          databases:
            app_database: lib/app/database/app_database.dart
          schema_dir: drift_schemas/
          test_dir: test/drift/
```

- [ ] **Step 6: Generate**

Run: `dart run build_runner build --delete-conflicting-outputs`
Expected: `app_database.g.dart` and `items_dao.g.dart` written without errors.
Run: `dart run drift_dev make-migrations`
Expected: it writes `drift_schemas/app_database/drift_schema_v2.json` (v1 is untouched), `lib/app/database/app_database.steps.dart`, `test/drift/app_database/generated/schema.dart`, `schema_v1.dart`, `schema_v2.dart`, and `test/drift/app_database/migration_test.dart`.
Now add `import 'package:flutter_bedrock/app/database/app_database.steps.dart';` to `app_database.dart` and the `migration` getter shown in Step 5 after `schemaVersion`.
Run: `dart run build_runner build --delete-conflicting-outputs` again, then `dart run drift_dev make-migrations` again. Expected: no errors, and the second `make-migrations` changes nothing (`git status --short drift_schemas lib/app/database test/drift`).

- [ ] **Step 7: Fill the generated data-integrity test**

`test/drift/app_database/migration_test.dart` has a test `migration from v1 to v2 does not corrupt data` with empty lists and a `// TODO: Fill these lists` comment. Replace the comment and the two `cache_entries` list declarations (keep the generated row-class names; they are `v1.CacheEntriesData` / `v2.CacheEntriesData` in drift 2.31) with:

```dart
    // A v1 cache entry must still be there after the upgrade.
    final oldCacheEntriesData = <v1.CacheEntriesData>[
      v1.CacheEntriesData(key: 'k', value: 'v', updatedAt: DateTime(2026)),
    ];
    final expectedNewCacheEntriesData = <v2.CacheEntriesData>[
      v2.CacheEntriesData(key: 'k', value: 'v', updatedAt: DateTime(2026)),
    ];
```

Then write:

```dart
// test/drift/schema_version_test.dart
import 'dart:io';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the newest schema snapshot is the current schema version', () async {
    final pattern = RegExp(r'drift_schema_v(\d+)\.json$');
    final versions = Directory('drift_schemas/app_database')
        .listSync()
        .map((file) => pattern.firstMatch(file.path))
        .nonNulls
        .map((match) => int.parse(match.group(1)!));
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    expect(versions.reduce(max), database.schemaVersion);
  });
}
```

- [ ] **Step 8: Coverage treats `.steps.dart` as generated**

In `tool/check_coverage.dart` `isGeneratedSource`, add `normalized.endsWith('.steps.dart') ||` after the `.freezed.dart` line. In `test/tool/check_coverage_test.dart`, in `generated sources are recognised on any path style`, add:

```dart
    expect(isGeneratedSource('lib/app/database/app_database.steps.dart'), isTrue);
```

- [ ] **Step 9: Rule**

Append to `docs/rules/architecture.md`:

````markdown
## Schema changes ship a migration step and a snapshot

Raising `AppDatabase.schemaVersion` needs a `stepByStep` migration step for the new version and a new snapshot from `dart run drift_dev make-migrations` (it writes `drift_schemas/app_database/drift_schema_v<N>.json`, the steps file and the migration tests). Without them, installed apps keep the old tables and fail on the first query that uses the new ones. Downgrades are not supported.

Incorrect:

```dart
// lib/app/database/app_database.dart: a table added, version raised, no step
@override
int get schemaVersion => 3;
```

Correct:

```dart
@override
int get schemaVersion => 3;

@override
MigrationStrategy get migration => MigrationStrategy(
  onCreate: (m) => m.createAll(),
  onUpgrade: stepByStep(
    from1To2: (m, schema) async { /* ... */ },
    from2To3: (m, schema) async {
      await m.createTable(schema.orderRecords);
    },
  ),
);
// then run: dart run drift_dev make-migrations
```

**Enforced by:** `test/drift/app_database/migration_test.dart`, `test/drift/schema_version_test.dart`
````

- [ ] **Step 10: Run everything touched**

Run: `flutter test --no-pub test/features/items/items_dao_test.dart test/drift/ test/app/ test/tool/check_coverage_test.dart test/tool/docs_rulebook_test.dart`
Expected: PASS.
Run: `flutter analyze --fatal-infos --fatal-warnings`. If it reports issues only inside `lib/app/database/app_database.steps.dart` or `test/drift/**/generated/**`, add `- "**/*.steps.dart"` and `- "test/drift/**/generated/**"` to `analyzer: exclude:` in `analysis_options.yaml` and run again. Expected: clean.
Run: `dart format lib test` then `git diff --stat` (generated files are not reformatted by hand; if `dart format` changes a generated file, keep the formatted version so CI's format check passes, and note it in the report).
Run: `dart run tool/check_architecture.dart`, `dart run tool/check_rulebook.dart`. Expected: clean.

- [ ] **Step 11: Commit**

```bash
git add -A build.yaml drift_schemas lib/app/database lib/features/items/data/local test/drift test/features/items/items_dao_test.dart tool/check_coverage.dart test/tool/check_coverage_test.dart docs/rules/architecture.md analysis_options.yaml
git commit -m "feat(database): Items tables and DAO, schema v2 with migration tests" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Cache hook in PagedListController

**Files:**
- Modify: `lib/core/state/paged_list.dart` (`PagedList`)
- Modify: `lib/core/state/paged_list_controller.dart` (`build`, `loadMore`, `refresh`, new members)
- Test: `test/core/state/paged_list_controller_test.dart`

**Interfaces:**
- Consumes: `CachedPage<T>`, `Freshness` (Task 2).
- Produces:
  - `PagedList` gains `final DateTime? cachedAt` (rows came from the cache) and `final AppException? revalidateError` (the background fetch failed).
  - `FutureOr<CachedPage<T>?> PagedListController.readCachedFirstPage(Q query)` — default returns `null` synchronously.
  - `Freshness PagedListController.freshnessOf(CachedPage<T> page)` — default `Freshness.stale`.

- [ ] **Step 1: Extend the test harness and write the failing tests**

In `test/core/state/paged_list_controller_test.dart`:

Add imports `package:flutter_bedrock/core/storage/cached.dart` and `package:flutter_bedrock/core/storage/freshness.dart`. Add above `_Controller`:

```dart
class _CacheStore {
  _CacheStore({this.page, this.freshness = Freshness.stale});
  final CachedPage<_Row>? page;
  final Freshness freshness;
}

final _cacheProvider = Provider<_CacheStore>((ref) => _CacheStore());
```

Add to `_Controller`:

```dart
  @override
  FutureOr<CachedPage<_Row>?> readCachedFirstPage(String query) =>
      ref.read(_cacheProvider).page;

  @override
  Freshness freshnessOf(CachedPage<_Row> page) =>
      ref.read(_cacheProvider).freshness;
```

Change `_harness()` to `_harness({_CacheStore? cache})` and add to its overrides `if (cache != null) _cacheProvider.overrideWithValue(cache),`.

Add a helper and tests inside `main()`:

```dart
  CachedPage<_Row> cached(List<String> ids, {int total = 9}) => CachedPage(
    items: [for (final id in ids) _Row(id)],
    total: total,
    cachedAt: DateTime(2026),
  );

  test('a stale cached page shows at once, then the network page replaces it', () async {
    final t = _harness(cache: _CacheStore(page: cached(['c1'])));
    final shown = await t.container.read(_rows('q').future);
    expect(shown.items.map((row) => row.id), ['c1']);
    expect(shown.cachedAt, DateTime(2026));
    await _flush();
    expect(t.fetcher.calls, [('q', 1)]);

    t.fetcher.succeed(0, ['n1'], total: 1);
    await _flush();

    expect(_ids(t), ['n1']);
    expect(t.container.read(_rows('q')).value!.cachedAt, isNull);
  });

  test('a fresh cached page makes no request', () async {
    final t = _harness(
      cache: _CacheStore(page: cached(['c1']), freshness: Freshness.fresh),
    );
    await t.container.read(_rows('q').future);
    await _flush();
    expect(t.fetcher.calls, isEmpty);
    expect(_ids(t), ['c1']);
  });

  test('an expired cached page is ignored', () async {
    final t = _harness(
      cache: _CacheStore(page: cached(['c1']), freshness: Freshness.expired),
    );
    t.fetcher.succeed(0, ['n1'], total: 1);
    await t.container.read(_rows('q').future);
    expect(_ids(t), ['n1']);
  });

  test('a failed background fetch keeps the rows and records why', () async {
    final t = _harness(cache: _CacheStore(page: cached(['c1'])));
    await t.container.read(_rows('q').future);
    await _flush();
    t.fetcher.fail(0);
    await _flush();
    final list = t.container.read(_rows('q')).value!;
    expect(_ids(t), ['c1']);
    expect(list.cachedAt, DateTime(2026));
    expect(list.revalidateError, isA<NetworkException>());
  });

  test('a background page is dropped after loadMore', () async {
    final t = _harness(cache: _CacheStore(page: cached(['c1'])));
    await t.container.read(_rows('q').future);
    await _flush();
    final more = t.container.read(_rows('q').notifier).loadMore();
    t.fetcher.succeed(1, ['c2'], total: 9);
    await more;
    t.fetcher.succeed(0, ['n1'], total: 1);
    await _flush();
    expect(_ids(t), ['c1', 'c2']);
  });

  test('refresh skips the cache', () async {
    final t = _harness(
      cache: _CacheStore(page: cached(['c1']), freshness: Freshness.fresh),
    );
    await t.container.read(_rows('q').future);
    final refresh = t.container.read(_rows('q').notifier).refresh();
    await _flush();
    expect(t.fetcher.calls, [('q', 1)]);
    t.fetcher.succeed(0, ['n1'], total: 1);
    await refresh;
    expect(_ids(t), ['n1']);
  });

  test('coming back online refreshes after a failed background fetch', () async {
    final t = _harness(cache: _CacheStore(page: cached(['c1'])));
    await t.container.read(_rows('q').future);
    await _flush();
    t.fetcher.fail(0);
    await _flush();
    t.online.add(false);
    await _flush();
    t.online.add(true);
    await _flush();
    expect(t.fetcher.calls, [('q', 1), ('q', 1)]);
  });
```

- [ ] **Step 2: Run to see them fail**

Run: `flutter test --no-pub test/core/state/paged_list_controller_test.dart`
Expected: FAIL to compile — `readCachedFirstPage` does not override anything.

- [ ] **Step 3: `PagedList` fields**

In `lib/core/state/paged_list.dart`, add constructor parameters `this.cachedAt,` and `this.revalidateError,` after `this.loadMoreError,`, and fields after `loadMoreError`:

```dart
  /// When the rows were stored, if they came from a local cache; `null` for
  /// rows from the network.
  final DateTime? cachedAt;

  /// Why fetching a newer first page failed; the cached rows stay visible.
  final AppException? revalidateError;
```

- [ ] **Step 4: Controller**

In `lib/core/state/paged_list_controller.dart`, add imports `package:flutter_bedrock/core/storage/cached.dart` and `package:flutter_bedrock/core/storage/freshness.dart`. Add a paragraph to the class doc after the example:

```dart
/// A list with a local cache overrides [readCachedFirstPage] and
/// [freshnessOf]: a cached first page that is not expired is shown at once,
/// and a stale one is fetched again in the background (docs/local-persistence.md).
```

Add members after `Object idOf(T item);`:

```dart
  /// The cached first page for [query], or `null` (the default: no cache).
  /// Return synchronously when there is no cache so the first request starts
  /// in the same frame.
  FutureOr<CachedPage<T>?> readCachedFirstPage(Q query) => null;

  /// How usable [page] is. The default treats every cached page as stale.
  Freshness freshnessOf(CachedPage<T> page) => Freshness.stale;

  /// Set by [refresh]: the next build goes to the network.
  bool _forceNetwork = false;
```

Replace `build()` with:

```dart
  @override
  Future<PagedList<T>> build() async {
    cacheFor(ref, cacheDuration);
    ref.listen<AsyncValue<bool>>(onlineStatusProvider, (previous, next) {
      final reconnected = previous?.value == false && next.value == true;
      final failed = state.hasError || state.value?.revalidateError != null;
      if (reconnected && failed && !state.isLoading) {
        unawaited(refresh());
      }
    });
    final forceNetwork = _forceNetwork;
    _forceNetwork = false;
    if (!forceNetwork) {
      final pending = readCachedFirstPage(query);
      final cached = pending is Future<CachedPage<T>?>
          ? await pending
          : pending;
      if (cached != null) {
        final freshness = freshnessOf(cached);
        if (freshness != Freshness.expired) {
          final shown = PagedList<T>(
            items: _unique(cached.items),
            total: cached.total,
            page: 1,
            cachedAt: cached.cachedAt,
          );
          if (freshness == Freshness.stale) unawaited(_revalidate(shown));
          return shown;
        }
      }
    }
    final result = await fetchPage(query, 1, pageSize);
    return switch (result) {
      Success(:final value) => PagedList(
        items: _unique(value.items),
        total: value.total,
        page: 1,
      ),
      Failure(:final error) => throw error,
    };
  }

  /// Fetches page 1 behind the cached [shown] page. The result replaces it
  /// only while [shown] is still the state (no loadMore, refresh or rebuild
  /// since); a failure keeps the rows and records [PagedList.revalidateError].
  Future<void> _revalidate(PagedList<T> shown) async {
    // Let build() publish [shown] first.
    await Future<void>.delayed(Duration.zero);
    if (!ref.mounted || !identical(state.value, shown)) return;
    final result = await fetchPage(query, 1, pageSize);
    if (!ref.mounted ||
        state.isLoading ||
        state.hasError ||
        !identical(state.value, shown)) {
      return;
    }
    state = AsyncData(switch (result) {
      Success(:final value) => PagedList(
        items: _unique(value.items),
        total: value.total,
        page: 1,
      ),
      Failure(:final error) => PagedList(
        items: shown.items,
        total: shown.total,
        page: 1,
        cachedAt: shown.cachedAt,
        revalidateError: error,
      ),
    });
  }
```

In `loadMore`, carry the cache fields through every `PagedList(...)` it builds (the `loading` value, the success value and the failure value) by adding `cachedAt: current.cachedAt, revalidateError: current.revalidateError,` to each.

Replace `refresh()` with:

```dart
  /// Reloads the first page from the network (never the cache). A failure is
  /// shown through the provider's error state, so it is not rethrown to
  /// pull-to-refresh or retry buttons.
  Future<void> refresh() async {
    _forceNetwork = true;
    ref.invalidateSelf();
    try {
      await future;
    } on AppException {
      // Already surfaced as the provider's AsyncError.
    }
  }
```

(Riverpod 3 keeps the notifier instance across `invalidateSelf`, so `_forceNetwork` reaches the next `build`.)

- [ ] **Step 5: Run**

Run: `flutter test --no-pub test/core/state/ test/features/items/`
Expected: PASS — every existing test unchanged plus the seven new ones.

- [ ] **Step 6: Commit**

```bash
git add lib/core/state test/core/state/paged_list_controller_test.dart
git commit -m "feat(state): paged lists can show a cached first page and revalidate it" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: CachedItemRepository

**Files:**
- Create: `lib/features/items/data/cached_item_repository.dart`
- Test: `test/features/items/cached_item_repository_test.dart`

**Interfaces:**
- Consumes: `ItemsDao` (Task 5), `FreshnessPolicy`, `Cached`, `CachedPage` (Task 2), `ItemRepository` (`lib/features/items/domain/item.dart`), `AppLogger.handle`.
- Produces:
  - `CachedItemRepository({required ItemRepository remote, required ItemsDao dao, required FreshnessPolicy freshness, required int Function() generation, AppLogger? logger, DateTime Function()? now}) implements ItemRepository`
  - `final FreshnessPolicy freshness;`
  - `static String cacheKey(ItemQuery query)`
  - `Future<CachedPage<Item>?> readCachedFirstPage(ItemQuery query)`
  - `Stream<Cached<Item>> watch(String id)`

- [ ] **Step 1: Write the failing tests**

```dart
// test/features/items/cached_item_repository_test.dart
import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/core/storage/freshness.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/data/cached_item_repository.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_test/flutter_test.dart';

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
  Result<PageSlice<Item>> listResult = Success(PageSlice(items: [_item('1')], total: 1));
  final getResults = <String, Result<Item>>{};
  Completer<void>? gate;
  var getCalls = 0;

  @override
  FutureResult<PageSlice<Item>> list(ItemQuery query, {required int page, required int pageSize}) async {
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
  FutureResult<Item> create(ItemDraft draft) async => Success(_item('9', name: draft.name));

  @override
  FutureResult<Item> update(String id, ItemDraft draft) async => Success(_item(id, name: draft.name));

  @override
  FutureResult<void> delete(String id) async => const Success<void>(null);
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
      CachedItemRepository.cacheKey(const ItemQuery(search: 'a b', status: 'active')),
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

  test('get saves the item; a 404 deletes it', () async {
    remote.getResults['1'] = Success(_item('1'));
    await repository.get('1');
    expect(await database.itemsDao.readItem('1'), isNotNull);

    remote.getResults.remove('1');
    await repository.get('1');
    expect(await database.itemsDao.readItem('1'), isNull);
  });

  test('writes update the rows and forget cached pages', () async {
    await repository.list(const ItemQuery(), page: 1, pageSize: 20);
    await repository.update('1', const ItemDraft(name: 'Renamed'));
    expect((await database.itemsDao.readItem('1'))!.item.name, 'Renamed');
    expect(await repository.readCachedFirstPage(const ItemQuery()), isNull);

    await repository.create(const ItemDraft(name: 'New'));
    expect(await database.itemsDao.readItem('9'), isNotNull);

    await repository.delete('9');
    expect(await database.itemsDao.readItem('9'), isNull);
  });

  group('watch', () {
    test('a stale row shows, then the fetched row replaces it', () async {
      await database.itemsDao.saveItem(_item('1', name: 'Old'), now.subtract(const Duration(minutes: 5)));
      remote.getResults['1'] = Success(_item('1', name: 'New'));

      await expectLater(
        repository.watch('1'),
        emitsThrough(isA<Cached<Item>>().having((c) => c.value.name, 'name', 'New')),
      );
    });

    test('a fresh row makes no request', () async {
      await database.itemsDao.saveItem(_item('1'), now);
      final first = await repository.watch('1').first;
      expect(first.value.id, '1');
      await pumpEventQueue();
      expect(remote.getCalls, 0);
    });

    test('a failed fetch keeps the row and records why', () async {
      await database.itemsDao.saveItem(_item('1'), now.subtract(const Duration(minutes: 5)));
      remote.getResults['1'] = const Failure(NetworkException('offline'));

      await expectLater(
        repository.watch('1'),
        emitsThrough(
          isA<Cached<Item>>()
              .having((c) => c.revalidateError, 'revalidateError', isA<NetworkException>())
              .having((c) => c.cachedAt, 'cachedAt', isNotNull),
        ),
      );
    });

    test('no row and a failed fetch is an error', () async {
      remote.getResults['1'] = const Failure(NetworkException('offline'));
      await expectLater(repository.watch('1'), emitsError(isA<NetworkException>()));
    });

    test('an expired row is not shown; a 404 deletes it and errors', () async {
      await database.itemsDao.saveItem(_item('1'), now.subtract(const Duration(days: 8)));
      await expectLater(repository.watch('1'), emitsError(isA<NotFoundException>()));
      expect(await database.itemsDao.readItem('1'), isNull);
    });
  });
}
```

- [ ] **Step 2: Run to see them fail**

Run: `flutter test --no-pub test/features/items/cached_item_repository_test.dart`
Expected: FAIL — `cached_item_repository.dart` does not exist.

- [ ] **Step 3: Implement**

```dart
// lib/features/items/data/cached_item_repository.dart
import 'dart:async';

import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/core/storage/freshness.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/data/local/items_dao.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';

/// Items through [remote], keeping page 1 of each query and every fetched
/// item in the local database (docs/local-persistence.md). Writes stay
/// online; a successful one updates the rows and forgets cached pages.
class CachedItemRepository implements ItemRepository {
  CachedItemRepository({
    required this.remote,
    required this.dao,
    required this.freshness,
    required this.generation,
    this.logger,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final ItemRepository remote;
  final ItemsDao dao;
  final FreshnessPolicy freshness;

  /// The session generation (`SessionManager.generation`, or a constant with
  /// auth off). A response is written only if it is unchanged, so a request
  /// from an earlier session never fills the next one's cache.
  final int Function() generation;

  final AppLogger? logger;
  final DateTime Function() _now;

  /// The query's URL parameters sorted by key, e.g. `q=lamp&status=active`.
  static String cacheKey(ItemQuery query) {
    final params = ItemQuery.codec.encode(query);
    final keys = params.keys.toList()..sort();
    return [
      for (final key in keys)
        '$key=${Uri.encodeQueryComponent(params[key]!)}',
    ].join('&');
  }

  Future<CachedPage<Item>?> readCachedFirstPage(ItemQuery query) =>
      dao.readFirstPage(cacheKey(query));

  @override
  FutureResult<PageSlice<Item>> list(
    ItemQuery query, {
    required int page,
    required int pageSize,
  }) async {
    final started = generation();
    final result = await remote.list(query, page: page, pageSize: pageSize);
    if (page == 1 && result case Success(:final value)) {
      await _write(
        started,
        () => dao.saveFirstPage(cacheKey(query), value, _now()),
      );
    }
    return result;
  }

  @override
  FutureResult<Item> get(String id) async {
    final started = generation();
    final result = await remote.get(id);
    switch (result) {
      case Success(:final value):
        await _write(started, () => dao.saveItem(value, _now()));
      case Failure(:final error) when error is NotFoundException:
        await _write(started, () => dao.deleteItem(id));
      case Failure():
        break;
    }
    return result;
  }

  @override
  FutureResult<Item> create(ItemDraft draft) =>
      _saveAfter(remote.create(draft));

  @override
  FutureResult<Item> update(String id, ItemDraft draft) =>
      _saveAfter(remote.update(id, draft));

  @override
  FutureResult<void> delete(String id) async {
    final started = generation();
    final result = await remote.delete(id);
    if (result.isSuccess) {
      await _write(started, () async {
        await dao.deleteItem(id);
        await dao.clearListOrders();
      });
    }
    return result;
  }

  FutureResult<Item> _saveAfter(FutureResult<Item> request) async {
    final started = generation();
    final result = await request;
    if (result case Success(:final value)) {
      await _write(started, () async {
        await dao.saveItem(value, _now());
        await dao.clearListOrders();
      });
    }
    return result;
  }

  /// The item from the database, fetched again unless fresh.
  ///
  /// A cached row that is not expired is emitted at once. A failed fetch is
  /// reported on the row ([Cached.revalidateError]) or, with no usable row,
  /// as the stream's error. A 404 deletes the row.
  Stream<Cached<Item>> watch(String id) {
    final controller = StreamController<Cached<Item>>();
    StreamSubscription<CachedItem?>? rows;
    CachedItem? row;
    var fetched = false;
    AppException? failure;

    void emit() {
      if (controller.isClosed) return;
      final current = row;
      final error = failure;
      if (current != null &&
          freshness.of(current.cachedAt) != Freshness.expired) {
        controller.add(
          Cached(
            current.item,
            cachedAt: current.cachedAt,
            revalidateError: error,
          ),
        );
      } else if (fetched && error != null) {
        controller.addError(error);
      }
    }

    Future<void> fetch() async {
      final started = generation();
      final result = await remote.get(id);
      if (controller.isClosed) return;
      fetched = true;
      switch (result) {
        case Success(:final value):
          failure = null;
          final at = _now();
          if (await _write(started, () => dao.saveItem(value, at))) {
            row = (item: value, cachedAt: at);
            emit();
          } else if (!controller.isClosed) {
            controller.add(Cached(value));
          }
        case Failure(:final error):
          failure = error;
          if (error is NotFoundException) {
            await _write(started, () => dao.deleteItem(id));
            row = null;
          }
          emit();
      }
    }

    controller
      ..onListen = () {
        rows = dao.watchItem(id).listen((next) {
          row = next;
          emit();
        }, onError: controller.addError);
        unawaited(() async {
          final first = await dao.readItem(id);
          if (first != null &&
              freshness.of(first.cachedAt) == Freshness.fresh) {
            return;
          }
          await fetch();
        }());
      }
      ..onCancel = () => rows?.cancel();
    return controller.stream;
  }

  /// Runs [write] if the session is still the one that started the request.
  /// A failing write is logged and never fails the request.
  Future<bool> _write(int started, Future<void> Function() write) async {
    if (generation() != started) return false;
    try {
      await write();
      return true;
    } on Object catch (error, stackTrace) {
      logger?.handle(error, stackTrace, message: 'Items cache write failed');
      return false;
    }
  }
}
```

- [ ] **Step 4: Run**

Run: `flutter test --no-pub test/features/items/cached_item_repository_test.dart`
Expected: PASS (10 tests).

- [ ] **Step 5: Commit**

```bash
git add lib/features/items/data/cached_item_repository.dart test/features/items/cached_item_repository_test.dart
git commit -m "feat(items): cached repository with session-safe writes and a watched detail stream" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: Wire Items to the cache; saved-data banner

**Files:**
- Modify: `lib/features/items/presentation/controllers/items_controller.dart`
- Create: `lib/features/items/presentation/widgets/saved_data_banner.dart`
- Modify: `lib/features/items/presentation/screens/items_screen.dart`, `item_detail_screen.dart`, `item_form_screen.dart` (`ItemEditRoute`)
- Modify: `lib/l10n/app_en.arb`, `app_ms.arb`, `app_zh.arb` (+ `flutter gen-l10n`)
- Modify: `.env.dev`, `.env.staging`
- Test: `test/features/items/saved_data_banner_test.dart`, `test/features/items/items_cache_wiring_test.dart`

**Interfaces:**
- Consumes: `appDatabaseProvider` (Task 4), `CachedItemRepository` (Task 7), `PagedList.cachedAt/revalidateError` and the controller hook (Task 6), `authEnabledProvider` (`lib/app/router/app_router.dart`), `sessionManagerProvider`, `loggerProvider`, `baseApiProvider` (`lib/core/di/providers.dart`).
- Produces:
  - `itemsFreshnessProvider = Provider<FreshnessPolicy>`
  - `itemsRepositoryProvider` builds `CachedItemRepository` when the database is on.
  - `itemProvider` is `StreamProviderFamily<Cached<Item>, String>`.
  - `SavedDataBanner({required DateTime? cachedAt, required AppException? revalidateError, required VoidCallback onRetry})`.
  - l10n `cachedDataNotice(String time)`.

- [ ] **Step 1: String**

Add after `"actionRetry"` in `lib/l10n/app_en.arb`:

```json
  "cachedDataNotice": "Showing saved data from {time}",
  "@cachedDataNotice": {
    "description": "Shown above data read from the local database while it cannot be refreshed.",
    "placeholders": {
      "time": {
        "type": "String"
      }
    }
  },
```

`app_ms.arb`: `"cachedDataNotice": "Memaparkan data tersimpan dari {time}",`
`app_zh.arb`: `"cachedDataNotice": "正在显示 {time} 保存的数据",`

Run: `flutter gen-l10n`.

- [ ] **Step 2: Write the failing banner tests**

```dart
// test/features/items/saved_data_banner_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/features/items/presentation/widgets/saved_data_banner.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/online_status_scope.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_app.dart';

void main() {
  final at = DateTime(2026, 1, 2, 9, 30);

  testWidgets('shows the saved time and retries when a refresh failed', (tester) async {
    var retried = 0;
    await pumpApp(
      tester,
      SavedDataBanner(
        cachedAt: at,
        revalidateError: const NetworkException('offline'),
        onRetry: () => retried++,
      ),
    );
    expect(find.textContaining('Showing saved data from'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retried, 1);
  });

  testWidgets('shows while offline even without a failed refresh', (tester) async {
    await pumpApp(
      tester,
      OnlineStatusScope(
        isOnline: false,
        child: SavedDataBanner(cachedAt: at, revalidateError: null, onRetry: () {}),
      ),
    );
    expect(find.textContaining('Showing saved data from'), findsOneWidget);
  });

  testWidgets('hidden for network data, and for cached data while online', (tester) async {
    await pumpApp(
      tester,
      Column(
        children: [
          SavedDataBanner(cachedAt: null, revalidateError: const NetworkException('x'), onRetry: () {}),
          SavedDataBanner(cachedAt: at, revalidateError: null, onRetry: () {}),
        ],
      ),
    );
    expect(find.textContaining('Showing saved data'), findsNothing);
  });

  testWidgets('lays out with large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(
      tester,
      SavedDataBanner(cachedAt: at, revalidateError: const NetworkException('x'), onRetry: () {}),
    );
    expect(tester.takeException(), isNull);
  });
}
```

Run: `flutter test --no-pub test/features/items/saved_data_banner_test.dart` → FAIL (widget missing).

- [ ] **Step 3: The banner**

```dart
// lib/features/items/presentation/widgets/saved_data_banner.dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_banner/app_banner.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/online_status_scope.dart';
import 'package:intl/intl.dart';

/// "Showing saved data from {time}" above data read from the local database,
/// while it cannot be refreshed: the background fetch failed or the device is
/// offline. Shows nothing for network data or for cached data that refreshed.
class SavedDataBanner extends StatelessWidget {
  const SavedDataBanner({
    required this.cachedAt,
    required this.revalidateError,
    required this.onRetry,
    super.key,
  });

  final DateTime? cachedAt;
  final AppException? revalidateError;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final at = cachedAt;
    final offline = !OnlineStatusScope.isOnlineOf(context);
    if (at == null || (revalidateError == null && !offline)) {
      return const SizedBox.shrink();
    }
    final l = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    final now = DateTime.now();
    final today =
        at.year == now.year && at.month == now.month && at.day == now.day;
    final time = today
        ? DateFormat.jm(locale).format(at)
        : DateFormat.MMMd(locale).add_jm().format(at);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppBanner(
        message: l.cachedDataNotice(time),
        leading: const AppIcon(AppIcons.history),
        actions: [
          AppButton(
            label: l.actionRetry,
            variant: AppButtonVariant.text,
            fullWidth: false,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}
```

Run the banner tests → PASS.

- [ ] **Step 4: Providers and controller**

In `items_controller.dart`, replace the imports and `itemsRepositoryProvider`, add `itemsFreshnessProvider`, add the two overrides to `ItemsController`, and replace `itemProvider`:

```dart
import 'dart:async';

import 'package:flutter_bedrock/app/database/database_providers.dart';
import 'package:flutter_bedrock/app/router/app_router.dart' show authEnabledProvider;
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/core/state/paged_list_controller.dart';
import 'package:flutter_bedrock/core/storage/cached.dart';
import 'package:flutter_bedrock/core/storage/freshness.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/data/cached_item_repository.dart';
import 'package:flutter_bedrock/features/items/data/item_repository_impl.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart'
    show AsyncNotifierProviderFamily, StreamProviderFamily;

/// How long cached Items stay usable: shown without a request for a minute,
/// shown and refreshed for a week, ignored after that.
final itemsFreshnessProvider = Provider<FreshnessPolicy>(
  (ref) => FreshnessPolicy(
    maxAge: const Duration(minutes: 1),
    maxStale: const Duration(days: 7),
  ),
);

/// The API, behind the local cache when ENABLE_DATABASE is on.
final itemsRepositoryProvider = Provider<ItemRepository>((ref) {
  final remote = ItemRepositoryImpl(ref.watch(baseApiProvider));
  final database = ref.watch(appDatabaseProvider);
  if (database == null) return remote;
  final session = ref.watch(authEnabledProvider)
      ? ref.watch(sessionManagerProvider)
      : null;
  return CachedItemRepository(
    remote: remote,
    dao: database.itemsDao,
    freshness: ref.watch(itemsFreshnessProvider),
    generation: () => session?.generation ?? 0,
    logger: ref.watch(loggerProvider),
  );
});
```

In `ItemsController` add:

```dart
  @override
  FutureOr<CachedPage<Item>?> readCachedFirstPage(ItemQuery query) {
    final repository = ref.read(itemsRepositoryProvider);
    return repository is CachedItemRepository
        ? repository.readCachedFirstPage(query)
        : null;
  }

  @override
  Freshness freshnessOf(CachedPage<Item> page) {
    final repository = ref.read(itemsRepositoryProvider);
    return repository is CachedItemRepository
        ? repository.freshness.of(page.cachedAt)
        : Freshness.stale;
  }
```

Replace `itemProvider`:

```dart
/// One item, shared by the detail and edit screens. With the database on it
/// follows the stored row ([CachedItemRepository.watch]); otherwise it is one
/// network fetch. `cachedAt`/`revalidateError` drive the saved-data banner.
final StreamProviderFamily<Cached<Item>, String> itemProvider = StreamProvider
    .autoDispose
    .family<Cached<Item>, String>((ref, id) {
      final repository = ref.watch(itemsRepositoryProvider);
      if (repository is CachedItemRepository) return repository.watch(id);
      return Stream.fromFuture(
        repository
            .get(id)
            .then(
              (result) => switch (result) {
                Success(:final value) => Cached(value),
                Failure(:final error) => throw error,
              },
            ),
      );
    }, retry: (_, _) => null);
```

- [ ] **Step 5: Screens**

`item_detail_screen.dart`: import `package:flutter_bedrock/core/storage/cached.dart` and `.../presentation/widgets/saved_data_banner.dart`. Change `AppAsyncView<Item>` to `AppAsyncView<Cached<Item>>`, and its `data:` to:

```dart
        data: (entry) {
          final item = entry.value;
          return AppListView(
            children: [
              SavedDataBanner(
                cachedAt: entry.cachedAt,
                revalidateError: entry.revalidateError,
                onRetry: () => ref.invalidate(provider),
              ),
              Text(item.name, style: Theme.of(context).textTheme.headlineSmall),
              // ... the rest of the existing children, unchanged, reading `item`
            ],
          );
        },
```

`item_form_screen.dart` `ItemEditRoute`: `final item = value.value?.value;` and `AppAsyncView<Cached<Item>>(` (import `cached.dart`). The `ref.invalidate(itemProvider(item.id))` after a save stays.

`items_screen.dart`: import the banner, and change the `data:` builder of `AppAsyncView<PagedList<Item>>` so the banner sits above both the empty state and the rows:

```dart
              data: (list) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SavedDataBanner(
                    cachedAt: list.cachedAt,
                    revalidateError: list.revalidateError,
                    onRetry: controller.refresh,
                  ),
                  if (list.items.isEmpty)
                    AppEmptyState(title: l.itemsEmpty)
                  else ...[
                    for (final item in list.items) _ItemRow(item: item),
                    _LoadMoreFooter(list: list, onLoadMore: controller.loadMore),
                  ],
                ],
              ),
```

- [ ] **Step 6: Wiring test**

```dart
// test/features/items/items_cache_wiring_test.dart
import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/app/database/database_providers.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/items/data/cached_item_repository.dart';
import 'package:flutter_bedrock/features/items/data/item_repository_impl.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';

void main() {
  ProviderContainer container(AppDatabase? database) {
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = MockDioAdapter(MockBackend());
    final c = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(database),
        baseApiProvider.overrideWithValue(BaseApi(dio)),
        loggerProvider.overrideWithValue(fakeLogger),
        onlineStatusProvider.overrideWith((ref) => const Stream<bool>.empty()),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('without a database Items uses the network repository', () {
    expect(container(null).read(itemsRepositoryProvider), isA<ItemRepositoryImpl>());
  });

  test('with a database the list is cached and shown from the cache next time', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final first = container(database);
    expect(first.read(itemsRepositoryProvider), isA<CachedItemRepository>());
    first.listen(itemsListProvider(const ItemQuery()), (_, _) {});
    await first.read(itemsListProvider(const ItemQuery()).future);

    final second = container(database);
    second.listen(itemsListProvider(const ItemQuery()), (_, _) {});
    final list = await second.read(itemsListProvider(const ItemQuery()).future);
    expect(list.cachedAt, isNotNull);
    expect(list.items.map((i) => i.name), contains('Desk lamp'));
  });

  test('itemProvider emits the item through the database', () async {
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final c = container(database);
    c.listen(itemProvider('1'), (_, _) {});
    final entry = await c.read(itemProvider('1').future);
    expect(entry.value.name, 'Desk lamp');
    expect(await database.itemsDao.readItem('1'), isNotNull);
  });
}
```

Note: `authEnabledProvider` reads `Env.maybeInstance`, which is `null` in tests, so auth is off and the generation is constant.

- [ ] **Step 7: Demo setting**

Set `ENABLE_DATABASE=true` in `.env.dev` and `.env.staging`. Leave `.env.prod` and `.env.example` at `false`.

- [ ] **Step 8: Run**

Run: `flutter test --no-pub test/features/items/ test/l10n_test.dart test/app/`
Expected: PASS (existing Items tests unchanged: their repository overrides are not `CachedItemRepository`, so no cache is involved).
Run: `flutter analyze --fatal-infos --fatal-warnings`, `dart run tool/check_design_tokens.dart`, `dart run tool/check_material_icons.dart`, `dart run tool/check_architecture.dart`. Expected: clean.

- [ ] **Step 9: Commit**

```bash
git add lib/features/items lib/l10n .env.dev .env.staging test/features/items
git commit -m "feat(items): read cache for lists and detail with a saved-data banner" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 9: Offline flow on the emulator

**Files:**
- Modify: `lib/demo/mock_dio_adapter.dart` (`MockScenario.offline`)
- Modify: `test/demo/mock_dio_adapter_test.dart`
- Modify: `integration_test/bedrock_test.dart`

**Interfaces:**
- Consumes: `composeDatabase` (Task 4), `itemsFreshnessProvider` (Task 8).
- Produces: `MockScenario.offline` — every request fails as a dropped connection.

- [ ] **Step 1: Failing adapter test**

Append to `test/demo/mock_dio_adapter_test.dart`:

```dart
  test('the offline scenario fails like a dropped connection', () async {
    final dio = Dio(BaseOptions(baseUrl: 'https://mock.bedrock.invalid'))
      ..httpClientAdapter = MockDioAdapter(
        MockBackend(),
        scenario: MockScenario.offline,
      );
    await expectLater(
      dio.get<Object?>('/items'),
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.connectionError,
        ),
      ),
    );
  });
```

Run it → FAIL (`offline` is not a `MockScenario`).

- [ ] **Step 2: Implement**

In `lib/demo/mock_dio_adapter.dart`: `enum MockScenario { normal, unauthorized, forbidden, serverError, offline }`. Directly after the second `if (_closed) throw StateError('Mock adapter is closed');` add:

```dart
    if (scenario == MockScenario.offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'Mock backend is offline',
      );
    }
```

and add `MockScenario.offline => null,` to the `failure` switch. Run the adapter tests → PASS.

- [ ] **Step 3: Integration helper and flow**

In `integration_test/bedrock_test.dart`, change `launch` to:

```dart
  Future<Future<void> Function()> launch(
    WidgetTester tester, {
    bool auth = false,
    bool database = false,
    bool wipeDatabase = true,
    MockScenario scenario = MockScenario.normal,
    List<Override> overrides = const [],
  }) async {
```

- Pass `'ENABLE_DATABASE': '$database'` in the `Env.load` overrides next to `ENABLE_AUTH`.
- Build the adapter with `MockDioAdapter(backend, scenario: scenario)`.
- After `composeDatabase(...)` (Task 4), add `if (database && wipeDatabase) await getIt<AppDatabase>().wipeUserData();` (import `package:flutter_bedrock/app/database/app_database.dart`).
- Move the body of the existing `addTearDown(() async { ... })` into a local `Future<void> shutdown()` guarded by `var closed = false; if (closed) return; closed = true;`, register it with `addTearDown(shutdown)`, add `...overrides` to the `ProviderScope` overrides, and `return shutdown;` at the end.

Import `package:flutter_bedrock/core/storage/freshness.dart`, `package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart` and `package:flutter_riverpod/misc.dart` with `show Override` (Riverpod 3 exports `Override` from `misc.dart`), then add:

```dart
  testWidgets('cached Items open offline with the saved-data notice', (tester) async {
    final shutdown = await launch(tester, database: true);
    expect(find.text('Desk lamp'), findsOneWidget);
    await shutdown();

    await launch(
      tester,
      database: true,
      wipeDatabase: false,
      scenario: MockScenario.offline,
      // Make the saved page stale, so the app tries the network, fails, and
      // says it is showing saved data.
      overrides: [
        itemsFreshnessProvider.overrideWithValue(
          FreshnessPolicy(maxAge: Duration.zero, maxStale: const Duration(days: 7)),
        ),
      ],
    );
    expect(find.text('Desk lamp'), findsOneWidget);
    expect(find.textContaining('Showing saved data from'), findsOneWidget);
  });
```

- [ ] **Step 4: Run on the emulator**

Start the Pixel_9 emulator (owner's AVD), then run: `flutter test integration_test/bedrock_test.dart -d emulator-5554`
Expected: all flows pass, including the new one. If no emulator can be started, record "not run" with the reason; do not claim it passed. iOS is not run (no macOS); record that.

- [ ] **Step 5: Commit**

```bash
git add lib/demo/mock_dio_adapter.dart test/demo/mock_dio_adapter_test.dart integration_test/bedrock_test.dart
git commit -m "test(items): cached Items open offline on a device" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 10: Docs, changelog, roadmap, full verification

**Files:**
- Modify: `docs/local-persistence.md`, `docs/security.md`, `docs/optional-capabilities.md`, `docs/core-infrastructure.md`, `docs/architecture.md`, `docs/state-and-navigation.md`, `docs/testing.md`, `CHANGELOG.md`, `docs/superpowers/2026-12-01-react-gap-roadmap.md`

- [ ] **Step 1: Database guide**

Replace the Drift paragraph of `docs/local-persistence.md` with a `## Database (Drift)` section covering, in this order:
1. **Turning it on**: `ENABLE_DATABASE` (on in dev/staging, off in prod and the example); `composeDatabase` opens it; with it off, nothing is constructed and features use the network.
2. **Layout**: `lib/app/database/app_database.dart` lists every table and DAO; a feature owns its tables and DAO in `lib/features/<name>/data/local/`; `CacheEntries` is a generic JSON cache for features without typed tables.
3. **Adding a table**: write the table and a `DatabaseAccessor<AppDatabase>` DAO in the feature, add both to `@DriftDatabase`, raise `schemaVersion`, add the `fromNToM` step, run `dart run build_runner build --delete-conflicting-outputs` then `dart run drift_dev make-migrations`, fill the generated data-integrity test, and commit the snapshot, the steps file and the tests (rule: [Schema changes ship a migration step and a snapshot](rules/architecture.md)). Downgrades are not supported.
4. **Freshness and the Items example**: `FreshnessPolicy` (fresh / stale / expired), `PagedListController.readCachedFirstPage` + `freshnessOf`, `CachedItemRepository` (page 1 per query, 20 queries, 7-day pruning, online writes that forget cached pages), and the saved-data banner.
5. **Reactive reads**: `ItemsDao.watchItem` → `CachedItemRepository.watch` → `itemProvider` (`StreamProvider`); the screen updates when the fetch writes the row.
6. **Session end**: every table is wiped on sign-out and expiry (`AppDatabase.keptOnWipe` opts a table out); the `flutter_bedrock.database_wipe_pending` flag makes an interrupted wipe finish at the next launch; a failing startup wipe runs that launch without the database; responses from an earlier session are not written (session `generation`). With auth off nothing is wiped.
7. **Encryption at rest**: not built in. When the threat model needs it (regulated data, shared devices), swap `sqlite3_flutter_libs` for `sqlcipher_flutter_libs` (they conflict; it is a build-time change that adds a few MB per ABI), generate a random key per install and keep it in `SecureStorage`, open with `PRAGMA key` in the executor's `setup`, and move an existing plaintext file with `sqlcipher_export` once. Either way, do not cache secrets (tokens, passwords, payment data) in tables.
8. **Tests**: host tests use `NativeDatabase.memory()` (Windows uses the built-in `winsqlite3.dll`; Linux needs `libsqlite3.so`, which CI installs when missing).

Keep the existing KeyValueStore and SecureStorage paragraphs.

- [ ] **Step 2: Other guides**

- `docs/security.md`: add a `## Local database` section: off by default; wiped on session end; no encryption at rest built in, see [local persistence](local-persistence.md#database-drift); never cache secrets.
- `docs/optional-capabilities.md`: Database row "Enable only after" → "Decide which features keep data offline; add tables, DAOs and migrations ([guide](local-persistence.md#database-drift))"; "To remove" → "drift, drift_flutter and drift_dev; `lib/app/database/`, `lib/app/composition/database_composition.dart` and its bootstrap call; feature `data/local/` folders and their cached repositories; `build.yaml`, `drift_schemas/`, `test/drift/`".
- `docs/core-infrastructure.md` and `docs/architecture.md`: the database is app-owned and composed in bootstrap; feature-owned tables; core holds only `FreshnessPolicy`, `Cached`/`CachedPage`, the list cache hook and session-end hooks.
- `docs/state-and-navigation.md`: a short "Cached lists" paragraph on `readCachedFirstPage` / `freshnessOf` / `PagedList.cachedAt` / `revalidateError`, and that `refresh()` always goes to the network.
- `docs/testing.md`: the in-memory database note from Step 1 item 8.

- [ ] **Step 3: Changelog**

Get the Kuala Lumpur time: `TZ=Asia/Kuala_Lumpur date '+%Y-%m-%d %H:%M'` (Git Bash). Add at the top of `CHANGELOG.md`, below the intro:

```markdown
## YYYY-MM-DD — Local database

- The optional Drift database (`ENABLE_DATABASE`, now on in dev and staging) is a working pattern: `AppDatabase` lives in `lib/app/database/` and lists the tables and DAOs each feature owns; `composeDatabase` opens it only when enabled.
- Migrations: schema snapshots in `drift_schemas/`, `stepByStep` steps from `dart run drift_dev make-migrations`, and migration tests in `test/drift/`. Schema v2 adds the Items tables. New rule: schema changes ship a migration step and a snapshot.
- Items keeps page 1 of each list query and every fetched item: cached data shows at once and refreshes in the background (fresh for 1 minute, shown for up to 7 days), works offline, and shows "Showing saved data from {time}" when it cannot refresh. Create, edit and delete still need a connection. The detail screen follows the stored row through a `watch()` stream.
- Signing out or a session expiring wipes every table; an interrupted wipe finishes at the next launch, and a response from an earlier session is never written.
- `FreshnessPolicy`, `Cached`, `CachedPage` and `SessionManager.addSessionEndHook` in core; `MockScenario.offline` for the demo transport. Encryption at rest is documented, not built in.
- Breaking for custom code:
  - `AppDatabase` moved from `lib/core/storage/` to `lib/app/database/`; `appDatabaseProvider` moved to `lib/app/database/database_providers.dart` and returns `AppDatabase?`.
  - `configureDependencies` no longer registers the database; `composeDatabase` does.
  - `itemProvider` is a `StreamProvider` family of `Cached<Item>` (read `.value`).
  - `PagedList` gains `cachedAt` and `revalidateError`; `PagedListController.refresh()` always goes to the network.
```

- [ ] **Step 4: Roadmap**

In `docs/superpowers/2026-12-01-react-gap-roadmap.md`: add to the status table `| 6 | Local database | Done on branch (PR pending) | [spec](specs/2026-12-04-local-database-design.md) | [plan](plans/2026-12-04-local-database.md) | YYYY-MM-DD |` and `| 7 | Generator database modes (--cached, --local) | Not started | | | |`; update the status line at the top to mention sub-project 6; add a "Sub-project 6" carry-forward entry (app-owned database and feature-owned tables; the make-migrations workflow; `FreshnessPolicy` and the list cache hook; session-end hooks and the wipe flag; `SavedDataBanner` lives in Items and sub-project 7 decides whether to promote it to shared; integration result; deferred items: offline writes, SQLCipher code, per-user partitions).

- [ ] **Step 5: Full verification**

Run each and record the result:
- `dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver`
- `dart run build_runner build --delete-conflicting-outputs` then `flutter gen-l10n` then `git status --short` (expect no changes)
- `dart run drift_dev make-migrations` then `git status --short` (expect no changes)
- `flutter analyze --fatal-infos --fatal-warnings`
- `flutter test --no-pub --coverage` (only the two Windows `AppEmptyState` goldens may fail) then `dart run tool/check_coverage.dart --min 75`
- `dart run tool/check_architecture.dart`, `check_design_tokens.dart`, `check_material_icons.dart`, `check_native_config.dart`, `check_rulebook.dart`
- `dart run tool/api_codegen.dart --check`
- `dart run tool/verify_generators.dart`

Expected: all clean. Report anything that is not, with its output.

- [ ] **Step 6: Commit**

```bash
git add docs CHANGELOG.md
git commit -m "docs: local database guide, changelog and roadmap" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

Do not push or open a PR: report to the owner and wait for the go-ahead.
