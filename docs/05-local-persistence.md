# 05 · Local Persistence

The app has three storage mechanisms, each for a distinct job. Pick by the
nature of the data, not by habit.

| Store                    | Use for                                              | Backed by                  |
| ------------------------ | ---------------------------------------------------- | -------------------------- |
| `SecureStorage`          | Secrets: session token, remembered credentials       | `flutter_secure_storage`   |
| `KeyValueStore`          | Small non-sensitive prefs: locale, theme, flags      | `shared_preferences`       |
| `AppDatabase` (Drift)    | Structured/relational offline data, caches           | SQLite (`drift`)           |

> **Why `shared_preferences` instead of Hive?** It is first-party and actively
> maintained, and covers the key-value role without Hive's maintenance baggage.
> Drift handles anything relational. Hive/Isar remain valid alternatives if a
> future need arises.

## SecureStorage — secrets

[`secure_storage.dart`](../lib/core/storage/secure_storage.dart) wraps
`flutter_secure_storage` (platform keystore / Keychain). API: `read`, `write`,
`delete`, `clear` (`clear` wipes every key via `deleteAll()` — see the logout
note below). Keys are centralised in `SecureStorageKeys`:

- `sessionToken` — the opaque session token persisted by
  [`SessionManager`](../lib/core/session/session_manager.dart). This template
  makes no assumption about your backend's token shape (bearer JWT, opaque
  session id, cookie mirror, …); extend `SessionManager` if you need a
  refresh token / expiry / rotation on top of it.
- `savedEmail` / `savedPassword` — the remembered sign-in credentials, saved
  on every successful login. `savedEmail` enables prefill; `savedPassword`
  enables biometric quick re-login via
  [`BiometricService`](../lib/core/security/biometric_service.dart) (see
  [03 · Core Infrastructure](03-core-infrastructure.md)). Both are read/written through
  [`CredentialStore`](../lib/core/session/credential_store.dart), a small
  wrapper over `SecureStorage` — "remember me" is always on, and these
  survive an explicit sign-out (Instagram-style) so biometric login keeps
  working; only `CredentialStore.clearPassword()`/`clear()` remove them.

The session token itself is read/written only through `SessionManager` —
other app code should not read it directly. Secure storage is comparatively
slow; do not use it for general preferences.

## KeyValueStore — preferences

[`key_value_store.dart`](../lib/core/storage/key_value_store.dart) wraps
`shared_preferences`. API: `getString`/`setString`, `getBool`/`setBool`,
`remove`, `clear`. Keys live in `PrefKeys`: `localeCode`, `themeColor`,
`appFont`, `onboardingComplete`, and `apiBaseUrl` (the resolved API base URL,
mirrored here at bootstrap purely so the FCM background isolate — which has
no loaded `Env` — can still build a request when running a notification
action from the tray; see `core/notifications/push_notification_service.dart`
and `core/notifications/notification_action_executor.dart`). Created
asynchronously at bootstrap via `KeyValueStore.create()` and registered in
GetIt.

Example consumer:
[`LocaleController`](../lib/core/localization/locale_controller.dart) persists
the selected language here.

## AppDatabase — Drift (SQLite)

[`app_database.dart`](../lib/core/storage/app_database.dart) is the relational
store, registered as a GetIt singleton
(`getIt.registerSingleton<AppDatabase>(AppDatabase())` in
[`injector.dart`](../lib/core/di/injector.dart)) and opened via
`driftDatabase(name: 'app_cache')`. `schemaVersion` is currently `1`, with one
table:

```dart
class CacheEntries extends Table {
  TextColumn get key => text()();        // e.g. a cache key of your choosing
  TextColumn get value => text()();      // JSON-encoded payload
  DateTimeColumn get updatedAt => dateTime()();  // for TTL/staleness
  @override Set<Column> get primaryKey => {key};
}
```

with helper methods `putCache`, `readCache`, `deleteCache`, `clearCache`.

> ⚠️ **Reality check: this is illustrative scaffolding, not a working
> offline-first cache.** The class doc comment on `CacheEntries` says as much
> ("This exists to demonstrate the relational-cache pattern"), and it checks
> out: `grep -rn "CacheEntries\|readCache" lib/` turns up only the table's own
> definition, its generated Drift code (`app_database.g.dart`), and the four
> helper methods themselves — **no repository or data source anywhere in
> `lib/` calls `putCache`/`readCache`/`deleteCache`/`clearCache`**, and
> `injector.dart` only shows a *commented-out* example of a repository taking
> a dependency. The `_template` example feature (and any future feature you
> copy it from) talks to the network directly through `BaseApi` and returns
> fresh data — there is no cache-first read path anywhere in the app. Treat
> `CacheEntries` as a template to build from, not a description of current
> behaviour.

### Adding feature tables

Real features should add their own typed tables alongside `CacheEntries`,
list them in `@DriftDatabase(tables: [...])`, bump `schemaVersion`, and add a
migration. After editing tables, run `build_runner` to regenerate
`app_database.g.dart`. As of today, `CacheEntries` is still the only table in
the database — no feature has added one yet.

### Offline-first pattern (aspirational — not yet wired up)

If a repository adopts this pattern, it would read cache first, then refresh
from the network:

```dart
FutureResult<List<Example>> getExamples() async {
  final cached = await _db.readCache('examples');         // fast path
  // ... return cached immediately or fall through ...
  final fresh = await _remote.fetchExamples();             // BaseApi → Result
  return fresh.map((dtos) {
    _db.putCache('examples', encode(dtos));                // update cache
    return dtos.map((d) => d.toEntity()).toList();
  });
}
```

This is a sketch of the shape a future cache-first repository could take, not
existing code — no repository does this today (see the reality check above).
`core/error/app_exception.dart` also has no `CacheException` type yet; a real
implementation would need to add one (or map cache failures to the closest
existing `AppException`, e.g. `UnknownException`) so cache failures flow
through `Result` like any other error.

## Lifecycle

- All three stores are GetIt singletons created in
  [`injector.dart`](../lib/core/di/injector.dart).
- `disposeDependencies()` closes the Drift database on shutdown
  (`getIt<AppDatabase>().close()`) and resets GetIt.
- On **sign-out**, [`SessionManager.signOut()`](../lib/core/session/session_manager.dart)
  deletes just the `sessionToken` key from `SecureStorage` — it does not call
  `SecureStorage.clear()` (which would wipe every key, including the
  remembered credentials `CredentialStore` needs for biometric login to keep
  working), and nothing in the app currently calls `AppDatabase.clearCache()`;
  since no repository writes to `CacheEntries` in the first place (see above),
  there is nothing to clear yet. If a future cache-first repository starts
  writing real data there, sign-out should call `AppDatabase.clearCache()`
  alongside `SessionManager.signOut()`.

## Versions / constraints

Drift is pinned to `2.31.0` (with `drift_dev 2.31.0`, `drift_flutter ^0.2.8`) to
stay compatible with the analyzer version the current Flutter SDK allows — see
[12 · Developer Guide](12-developer-guide.md#dependency-version-constraints).
