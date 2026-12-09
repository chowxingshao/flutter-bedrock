# Architecture rules

Each rule shows an Incorrect and a Correct form. Enforced rules name their check; the rest are conventions reviewers watch for. Background: [architecture](../architecture.md).

## Core never imports examples

`lib/core` must not import `features`, `demo` or `catalog`, so core stays reusable when the examples are deleted.

Incorrect:

```dart
// lib/core/network/base_api.dart
import 'package:flutter_bedrock/features/items/domain/item.dart';
```

Correct:

```dart
// lib/core/network/base_api.dart
import 'package:flutter_bedrock/core/error/app_exception.dart';
```

**Enforced by:** `tool/check_architecture.dart` (case `core must not depend on examples`)

## Features do not reach into each other's data or domain

A feature imports another feature's presentation entry points at most, never its `data/` or `domain/`.

Incorrect:

```dart
// lib/features/orders/...
import 'package:flutter_bedrock/features/items/data/item_repository_impl.dart';
```

Correct:

```dart
// Share the type through lib/core or lib/shared instead.
import 'package:flutter_bedrock/core/state/paged_list.dart';
```

**Enforced by:** `tool/check_architecture.dart` (case `imports another feature layer`)

## The debug drawer stays in app composition

`lib/debug/` exists only in dev and staging builds. Only `lib/app/app.dart`, `lib/bootstrap.dart` and `lib/app/composition/` import it, each behind the const `debugToolsAvailable`, so prod builds compile it out (docs/debug-drawer.md).

Incorrect:

```dart
// lib/features/items/presentation/screens/items_screen.dart
import 'package:flutter_bedrock/debug/debug_tools.dart';
```

Correct:

```dart
// lib/app/app.dart
if (debugToolsAvailable && env != null && !env.flavor.isProd) {
  child = DebugDrawerHost(
    backButtonDispatcher: router.backButtonDispatcher,
    child: child,
  );
}
```

**Enforced by:** `tool/check_architecture.dart` (case `lib/debug is dev/staging only`)

## Repositories return Result

Domain repositories return `Result<T>` (`Success`/`Failure`), so callers handle errors with a `switch` instead of try/catch.

Incorrect:

```dart
Future<Item> create(ItemDraft draft);
```

Correct:

```dart
Future<Result<Item>> create(ItemDraft draft);
```

**Convention:** checked in review.

## Network access through BaseApi

HTTP goes through the configured Dio behind `BaseApi` or the generated client adapters, so interceptors (auth, retry, error mapping, redacted logging) always apply.

Incorrect:

```dart
final response = await Dio().get<Map<String, dynamic>>('https://api.example.com/items');
```

Correct:

```dart
final result = await api.post<Session>(
  ApiEndpoints.login,
  data: credentials,
  parser: Session.fromJson,
);
```

**Convention:** checked in review.

## Riverpod for state, GetIt at the edges

Screens and controllers read services and state through Riverpod providers. GetIt stays at infrastructure and composition boundaries.

Incorrect:

```dart
final repository = getIt<ItemsRepository>(); // inside a widget
```

Correct:

```dart
final repository = ref.read(itemsRepositoryProvider);
```

**Convention:** checked in review.

## Auth calls skip the refresh flow

Sign-in, sign-out and a `SessionRefresher`'s own requests pass `BaseApi.skipRefresh` (and `BaseApi.skipAuth` where no bearer token should be sent). Otherwise a 401 from the refresh call waits for itself, and a failed sign-out triggers a refresh. The same applies to any endpoint whose 401 is a business answer rather than an expired session, such as re-authentication or a password/PIN check: without `skipRefresh` a wrong password would refresh and replay, and the second 401 would sign the user out. Generated-client auth calls bypass `BaseApi`, so pass the same header maps through their `headers:` parameter (`headers: {...BaseApi.skipAuth, ...BaseApi.skipRefresh}`).

Incorrect:

```dart
await api.post('/auth/refresh', data: {'refreshToken': token}, parser: parse);
```

Correct:

```dart
await api.post(
  '/auth/refresh',
  headers: {...BaseApi.skipAuth, ...BaseApi.skipRefresh},
  data: {'refreshToken': token},
  parser: parse,
);
```

**Convention:** checked in review.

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
  beforeOpen: (details) async {
    await customStatement('PRAGMA foreign_keys = ON'); // keeps cascades on
  },
);
// then run: dart run drift_dev make-migrations
```

**Enforced by:** `test/drift/app_database/migration_test.dart`, `test/drift/schema_version_test.dart`
