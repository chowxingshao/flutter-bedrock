# Error handling and logging

How Flutter Bedrock reports failures to the user and to you, without leaking secrets.

## The log pipeline

Every log goes through `AppLogger` (`lib/core/logging/app_logger.dart`):

1. The message, the optional `context` map and any error are **redacted once** (`Redactor`).
2. The redacted text goes to Talker, so the in-app log viewer never shows a secret.
3. The same data, as a `LogEntry`, goes to every registered `LogTransport` at or above its `minLevel`.

```dart
logger.info('Loaded items', context: {'count': items.length});
logger.error('Save failed', error: e, stackTrace: st, context: {'id': id});
logger.handle(e, st, message: 'Unexpected');
```

The same error object reported twice (for example by `FlutterError.onError` and the zone) is sent once; a later report at a higher level still goes through. A transport that throws is isolated from the others.

Riverpod provider failures are routed through `AppLogger.handle` (`AppProviderFailureObserver`), so they are redacted and reach transports; the Talker Riverpod observer no longer prints failure data.

The Dio Talker logger writes to Talker directly and does not reach transports. It hides `Authorization`, `Cookie`, `Set-Cookie` and `X-Api-Key` and never logs bodies, but it logs request URLs as-is, so query parameters are **not** redacted. It is off in prod via `ENABLE_LOGGING=false`; avoid secrets in query strings. The push service logs notification payloads, which carry no credentials.

Limits of redaction: stack traces are passed through unredacted (they normally hold only file paths and symbols), and redaction of values nested more than one bracket level deep under a sensitive key is not guaranteed.

If the crash-reporting factory throws, the failure is logged and the app starts without crash reporting.

## Redaction rules

- **Keys:** a map value is replaced with `[REDACTED]` when its key, lower-cased with non-alphanumerics removed, contains `password`, `token`, `authorization`, `cookie`, `secret` or `apikey`.
- **Text:**
  - `Bearer …` credentials, JWT-shaped strings and cookie headers.
  - `Basic …` credentials, only when the token looks like a credential (8+ base64 characters with a digit, an upper-case letter or `+ / =`), so "basic settings" is left alone.
  - URL userinfo: `https://user:pass@host` becomes `https://[REDACTED]@host`.
  - Pairs with a sensitive key, in the forms `key=value`, `key: value`, `"key": "value"`, `'key': 'v'` and escaped `\"key\":\"v\"`.
  - The value may be unquoted (including several words after `key:`), quoted, a JSON number, bool or null, a `[...]` list (such as a header map) or a `{...}` object.
- Cycles become `[Circular]`, nesting beyond 8 levels `[Truncated]`, anything that cannot be processed `[unredactable]`.

Add project-specific keys by constructing the logger with `AppLogger(redactor: const Redactor(extraKeys: ['national_id']))` in `lib/core/di/injector.dart`.

## Crash reporting

No SDK ships. To add one:

1. Set `ENABLE_CRASH_REPORTING=true` in the flavor's `.env`.
2. Add the SDK to `pubspec.yaml` with an exact version.
3. Initialise it and return its transport from `buildCrashTransports` in `lib/app/composition/crash_reporting.dart`. The function only runs when the flag is on, so the SDK never starts while disabled.

### Sentry

Imports omitted (`dart:async` for `unawaited`, plus the SDK packages).

```dart
// pubspec: sentry_flutter: <exact version>
Future<List<LogTransport>> buildCrashTransports(Env env) async {
  await SentryFlutter.init((options) {
    options.dsn = const String.fromEnvironment('SENTRY_DSN');
    options.environment = env.flavor.name;
    options.sendDefaultPii = false;
  });
  return [SentryTransport()];
}

class SentryTransport implements LogTransport {
  @override
  LogLevel get minLevel => LogLevel.info;

  @override
  void log(LogEntry entry) {
    if (entry.level == LogLevel.error && entry.errorType != null) {
      unawaited(Sentry.captureException(
        RedactedError(entry.errorType!, entry.errorMessage ?? ''),
        stackTrace: entry.stackTrace,
        withScope: (scope) => scope.setContexts('log', {
          'message': entry.message,
          ...entry.context,
        }),
      ));
    } else {
      unawaited(Sentry.addBreadcrumb(Breadcrumb(
        message: entry.message,
        data: entry.context,
        level: entry.level == LogLevel.warning
            ? SentryLevel.warning
            : SentryLevel.info,
      )));
    }
  }
}
```

### Firebase Crashlytics

Firebase is initialised in `bootstrap.dart` only when push is enabled, so initialise it here if needed.

Imports omitted (`dart:async` for `unawaited`, plus the SDK packages).

```dart
// pubspec: firebase_crashlytics: <exact version>
Future<List<LogTransport>> buildCrashTransports(Env env) async {
  if (Firebase.apps.isEmpty) await Firebase.initializeApp();
  await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
  return [CrashlyticsTransport()];
}

class CrashlyticsTransport implements LogTransport {
  @override
  LogLevel get minLevel => LogLevel.info;

  @override
  void log(LogEntry entry) {
    final crashlytics = FirebaseCrashlytics.instance;
    if (entry.level == LogLevel.error && entry.errorType != null) {
      unawaited(crashlytics.recordError(
        RedactedError(entry.errorType!, entry.errorMessage ?? ''),
        entry.stackTrace,
        reason: entry.message,
      ));
    } else {
      unawaited(crashlytics.log('${entry.level.name}: ${entry.message}'));
    }
  }
}
```

Both need their native setup (dSYM upload for iOS, the Crashlytics Gradle plugin for Android); follow the SDK's own guide.

## Build errors

In release and profile builds a widget that throws while building is replaced by `AppBuildErrorView`: a calm, localized message with no error details (the error is already logged). In a small slot, such as a list row, it shows only an icon. Debug builds keep Flutter's detailed red screen. Installed by `installErrorWidgetBuilder(verbose: kDebugMode)` in `bootstrap.dart`.

## Offline

Online means a network interface is up **and** the backend answers. `connectivity_plus` (7.3.1) reports the interface; with `ENABLE_REACHABILITY_CHECK=true` (the default) `ReachabilityConnectivityService` (`lib/core/network/connectivity/`) confirms the backend by requesting `API_BASE_URL` + `HEALTH_CHECK_PATH`: any HTTP reply, even a 404 or 500, counts as reachable; a connection error or timeout does not. It probes at the first read, when the interface comes up, on resume, and when a real request fails to connect; while unreachable it retries after 2s, 4s, 8s, 16s, 32s, then every 60s, and stops while the app is in the background. A request that gets any reply marks the backend reachable at once. A probe result older than the latest interface change or reported success is dropped, and an interface that comes back starts a fresh probe rather than joining one begun before the drop. `onlineStatusProvider` turns this into `true`/`false`, waiting 2 seconds before reporting offline (Android briefly drops the network during a Wi-Fi ↔ mobile handoff) and reporting online at once. With the flag off, online means only that an interface is up.

In mock mode, the debug drawer's Actions tab has "Simulate unreachable backend" ([debug drawer](debug-drawer.md)), which makes every request fail with a connection error so the banner can be seen; "Reset demo" there clears it.

Every `AppScaffold` shows `AppOfflineBanner` under the app bar while offline. Opt out with `AppScaffold(showOfflineBanner: false)`. To refresh when the connection returns:

```dart
ref.listen(onlineStatusProvider, (previous, next) {
  if (previous?.value == false && next.value == true) {
    ref.invalidate(itemsListProvider);
  }
});
```

Wi-Fi without internet still reads as online; requests then fail with `NetworkException` as before.

## Token refresh

`SessionRefreshInterceptor` logs three lines (see [authentication](authentication.md#session-refresh)): a debug line when it replays a request after a refresh, a warning when a refresh fails (the error type or code only), and a warning when a replayed request is still unauthorised. A refresher that throws something other than an `AppException` is logged as an error with the error type only, and a failed session expiry as a warning. Tokens, request bodies and query strings are never logged. `ErrorInterceptor` keeps an `AppException` already attached to the error rather than mapping it again.

## Maintenance (503)

`ErrorMapper` maps a 503 to `MaintenanceException`. `AppErrorView` shows it as localized maintenance text. Planned maintenance covers the whole app through the app gate ([app gates](app-gates.md)). A failed gate check logs a warning with the error type and status only.

## Certificate pinning

`CertificatePinningException` means a pinned host's certificate did not match. It is not retried, does not mark the app offline and keeps the session; `AppErrorView` shows localized "can't connect securely" text. See [security](security.md#certificate-pinning).

## Retries

`RetryInterceptor` retries a request at most twice when it fails with a connection error, a timeout, or a 502/503/504 response. The wait is 400 ms × 2ⁿ (capped at 4 s) with jitter; a `Retry-After` header of 4 s or less is honoured and a longer one stops retrying. Requests are not retried while offline or after they are cancelled. If a retry itself fails, that failure is passed back once rather than mapped and logged again. A retry re-runs `AuthInterceptor`, which is replay-safe: flags in `RequestOptions.extra` keep a `skipAuth` request unauthenticated on retries and drop a token it attached if the session ended in the meantime.

Only `GET` and `HEAD` retry by default. Opt another call in only when the endpoint is safe to repeat (idempotent `PUT`/`DELETE`, or a `POST` with an idempotency key):

```dart
await api.put('/items/$id', data: body, parser: Item.fromJson, retry: true);
```

Opt a `GET` out with `retry: false`. Uploads (`postMultipart`, `putMultipart`) and SSE streams are never retried.
