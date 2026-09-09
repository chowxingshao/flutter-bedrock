# 03 · Core Infrastructure

Everything under [`lib/core/`](../lib/core/) is cross-cutting infrastructure with
**no UI**. This document walks each piece. Networking, persistence, and auth are
large enough to have their own documents (04, 05, 06); here we cover the rest.

## `result/` — Result\<T>

[`result.dart`](../lib/core/result/result.dart) defines a Dart 3 **sealed**
type:

```dart
sealed class Result<T> {
  const factory Result.success(T value) = Success<T>;
  const factory Result.failure(AppException error) = Failure<T>;
}
final class Success<T> extends Result<T> { final T value; }
final class Failure<T> extends Result<T> { final AppException error; }
```

Ergonomic helpers (extension `ResultX`): `isSuccess`, `isFailure`, `valueOrNull`,
`errorOrNull`, `when(success:, failure:)`, `map(transform)`,
`getOrElse(orElse)`. Because it is sealed, a `switch` over it is exhaustive —
the compiler forces you to handle the failure branch.

```dart
final result = await repo.getProfile();
switch (result) {
  case Success(:final value): show(value);
  case Failure(:final error): showError(error.message);
}
```

## `error/` — typed exceptions

[`app_exception.dart`](../lib/core/error/app_exception.dart) is a sealed
hierarchy. Every variant carries `message` (user-safe), optional `code` (a
machine-readable backend error code), `cause`, and `stackTrace`.

| Variant                 | When                                       |
| ------------------------ | ------------------------------------------ |
| `NetworkException`      | No connectivity / host unreachable         |
| `TimeoutException`      | Connect/receive timeout                    |
| `UnauthorizedException` | HTTP 401 — session missing/expired         |
| `ForbiddenException`    | HTTP 403 — authenticated but not permitted |
| `ConflictException`     | HTTP 409 — conflicts with server state     |
| `MaintenanceException`  | HTTP 503 — backend temporarily unavailable |
| `ServerException`       | HTTP 5xx (carries `statusCode`)            |
| `ValidationException`   | HTTP 400 / 422 (carries field `errors` + raw `details`) |
| `NotFoundException`     | HTTP 404                                    |
| `CancelledException`    | Request cancelled                          |
| `UnknownException`      | Unclassified — treat as a bug              |

[`error_mapper.dart`](../lib/core/error/error_mapper.dart) — `mapDioException()`
translates a `DioException` into the right variant. It makes **no assumption**
about your backend's error-body shape — it maps purely by HTTP status code
and tries a handful of common JSON conventions (`message`/`error`/`detail`,
a `title` field, an `errors: { field: [...] }` map) to surface a server
message when present, falling back to a generic message otherwise. This is
the single place that knows about HTTP details; adjust its extraction
helpers to match your backend's actual error contract. `MaintenanceException`
is mapped from a bare HTTP 503 by default — this template ships no
maintenance-monitor/poller to go with it (see below), so swap that mapping
out if your backend never returns 503 for maintenance.

## `config/` — environment & flavors

- [`flavor.dart`](../lib/core/config/flavor.dart) — `enum Flavor { dev, staging, prod }`
  with `envFileName`, `label`, `isProd`.
- [`env.dart`](../lib/core/config/env.dart) — `Env.load(flavor)` reads the
  flavor's `.env` (via flutter_dotenv) once at bootstrap; the rest of the app
  reads typed getters: `apiBaseUrl`, `connectTimeout`, `receiveTimeout`,
  `enableLogging`. Access via `Env.instance` (throws if read before `load`) or
  `Env.maybeInstance` (nullable, for code that must degrade gracefully, e.g. a
  DTO mapper under test).

`.env.dev`, `.env.staging`, `.env.prod` are committed (non-secret config only)
and bundled as assets. `.env.example` documents the keys. **Never put real
secrets in these files** — they are bundled into the binary.

## `logging/` — AppLogger

[`app_logger.dart`](../lib/core/logging/app_logger.dart) wraps a single
[Talker](https://pub.dev/packages/talker_flutter) instance. The *same* instance
is shared with the Dio logger and the Riverpod observer, so logs, network calls,
and provider events appear in one chronological timeline — viewable in-app via
Talker's built-in screen.

API: `debug`, `info`, `warning`, `error(msg, [err, st])`,
`handle(error, [st, msg])`. The global error handlers call `handle`. These are
**level-based** helpers: each builds a `TalkerLog` tagged with its level
(`[info]`, `[warning]`, …) and lumps into that level's bucket in Talker's
screen.

### Custom log types (`logCustom`) — tagged, coloured, filterable

For a **category** of logs that deserves its own tag/colour/filter (not just a
level), define a `TalkerLog` subclass and emit it via `logger.talker.logCustom(...)`
instead of `logger.info(...)`. This is exactly how the integrations render
`[http-response]` (`talker_dio_logger`) and `[riverpod-update]`
(`talker_riverpod_logger`) — their own log types, not `info` calls. The
push-notification service (`core/notifications/push_notification_service.dart`)
does the same for its own events:

```dart
class _PushLog extends TalkerLog {
  _PushLog(Map<String, dynamic> data, {String tag = 'fcm-push', String? note})
    : _tag = tag,
      super(note == null ? _prettyPush(data) : '$note\n${_prettyPush(data)}');

  final String _tag;

  @override
  String get title => _tag;                        // → [fcm-push] / [fcm-tap] / …

  @override
  AnsiPen get pen => AnsiPen()..xterm(45);          // teal, distinct from HTTP logs
}

logger.talker.logCustom(_PushLog(data));            // call site: one line
```

`logCustom` and `info` share the same pipeline and console box; the difference is
that a custom type controls its **`title`** (the tag), **`pen`** (colour, via
`AnsiPen` — exported transitively through `talker_flutter`), and formatting — and
shows up as its **own toggleable category** in Talker's screen filter, rather
than piling into the generic "info" bucket.

Use `info`/`debug`/etc. for one-off generic messages; reach for a custom
`TalkerLog` + `logCustom` when a whole class of events should read as its own
tagged, coloured, filterable stream.

## `localization/` — LocaleController

[`locale_controller.dart`](../lib/core/localization/locale_controller.dart) is a
keep-alive `@riverpod` notifier holding the selected `Locale?` (`null` = follow
device). It persists the choice in `KeyValueStore` (`PrefKeys.localeCode`) and
is wired into `MaterialApp.router`'s `locale`. The `supportedLocales` constant
lists `en`, `ms`, `zh`. See [12 · Developer Guide](12-developer-guide.md#localization)
for adding strings/languages.

## `di/` — dependency injection

- [`injector.dart`](../lib/core/di/injector.dart) — `configureDependencies(env)`
  registers all GetIt singletons in order (storage → session → Dio → BaseApi):
  `Env`, `AppLogger`, `SecureStorage`, `AppDatabase`, `KeyValueStore`,
  `SessionManager`, `CredentialStore`, `BiometricService`, `Dio`, `BaseApi`,
  `PushNotificationService`. `disposeDependencies()` closes the DB on shutdown
  and resets GetIt. Feature repositories get registered here too (see the
  commented-out example in the file).
- [`providers.dart`](../lib/core/di/providers.dart) — Riverpod `Provider`s that
  surface those singletons to widgets/controllers: `loggerProvider`,
  `sessionManagerProvider`, `credentialStoreProvider`,
  `biometricServiceProvider`, `keyValueStoreProvider`, `baseApiProvider`,
  `pushNotificationServiceProvider` (plus two stream providers bridging its
  notification-tap/resolved events), `appDatabaseProvider`,
  `secureStorageProvider`.

See [02 · Architecture](02-architecture.md#state-management--dependency-injection)
for the GetIt-vs-Riverpod boundary.

## `utils/` — typedefs

[`typedefs.dart`](../lib/core/utils/typedefs.dart): `Json` (=
`Map<String, dynamic>`), `JsonParser<T>` (= `T Function(Json)`), and
`FutureResult<T>` (= `Future<Result<T>>`).

## The `shared/` design system (not under core)

Though not in `core/`, `lib/shared/` (theme tokens, reusable widgets, context
extensions) is foundational — it's documented in its own docs, not duplicated
here: [09 · Theme System](09-theme-system.md), [10 · Widget Catalog](10-widget-catalog.md),
and [11 · UI Conventions](11-ui-conventions.md).

One piece of `shared/` is infrastructure rather than design, so it stays here:

### Global loading overlay

[`loading_overlay.dart`](../lib/shared/widgets/feedback/loading_overlay.dart) pairs a
keep-alive `LoadingController` (reference-counted `bool`) with a `LoadingOverlay`
widget mounted once at the app root. Any controller can show/hide it:

```dart
final loading = ref.read(loadingControllerProvider.notifier);
loading.show();
try { await work(); } finally { loading.hide(); }
```

## Push notifications — opt-in and guarded

`core/notifications/` (`push_notification_service.dart`,
`notification_action_catalog.dart`, `notification_action_executor.dart`,
`push_action.dart`) wraps Firebase Cloud Messaging + local notifications
behind a small, typed surface (`PushNotificationService`). Push is entirely
**opt-in**: `Firebase.initializeApp()` is wrapped in a `try`/`catch` in
`bootstrap.dart`, so the app runs fine with no `google-services.json` /
`GoogleService-Info.plist` at all — add your own Firebase config to enable
it. `PushNotificationService.getToken()` exposes the FCM registration token;
registering it with your backend is a documented extension point — there is
no device-registration endpoint in this template.

## `security/` — BiometricService

[`biometric_service.dart`](../lib/core/security/biometric_service.dart) is a
small wrapper used together with `CredentialStore` (see
[05 · Local Persistence](05-local-persistence.md)) to offer biometric
quick-login. It has no backend dependency of its own.
