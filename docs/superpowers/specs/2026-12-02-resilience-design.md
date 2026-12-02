# Resilience — design

Sub-project 2 of the [React gap roadmap](../2026-12-01-react-gap-roadmap.md). Approved with the owner on 2026-12-02.

## Goal

Make failures in a Flutter Bedrock app calm for the user and safe to report:

1. A build error shows a friendly, localized view in release instead of a grey box.
2. Logs can be forwarded to a crash reporter through a pluggable transport that never starts while disabled.
3. Secrets are redacted before anything reaches the in-app log viewer or a transport.
4. The app notices when the device goes offline and says so.
5. Safe requests survive short network blips through bounded, jittered retries.

## Decisions

| Question | Decision |
| --- | --- |
| Scope | All four roadmap items: build-error view, crash-report slot, log redaction, offline banner + retry. |
| Offline signal | `connectivity_plus` 7.3.1 (7.3.2 needs dbus ^0.8, which conflicts with `file_picker` ^12.2.0), pinned exactly, behind a core `ConnectivityService` interface. Interface-level up/down, like the browser's `navigator.onLine`. |
| Retry scope | `GET`/`HEAD` by default; any other request only when the caller opts in. Per-request opt-out. |
| Banner placement | Inside `AppScaffold`, under the app bar, with an opt-out flag. |
| Crash SDK | Interface, no-op default and docs only. No Sentry/Crashlytics dependency ships. |
| Pipeline shape | `AppLogger` owns redaction and fan-out (approach A). Talker receives redacted output; transports receive structured, redacted `LogEntry`s. |
| Redaction | Key-based (as in React) **and** value-based text scrubbing, because Dart log payloads are mostly strings. |
| Crash wiring | `ENABLE_CRASH_REPORTING` capability, default `false`; the transport factory is never called while it is off. |

Out of scope: a real crash-reporting SDK, network breadcrumbs from the Dio/Riverpod Talker integrations, reachability pinging, refreshing features automatically on reconnect (sub-project 3), token refresh on 401.

## 1. Logging pipeline

### Units (`lib/core/logging/`)

**`log_entry.dart`**

- `enum LogLevel { debug, info, warning, error }`, ordered by severity.
- `LogEntry` with `level`, `message`, `timestamp`, `context` (`Map<String, Object?>`), `errorType` (`String?`, the error's `runtimeType` name), `errorMessage` (`String?`) and `stackTrace` (`StackTrace?`). Every string and context value in an entry is already redacted.
- The entry does **not** carry the raw error object: its `toString()` and fields may contain secrets, and omitting it is what makes "no unredacted value reaches a transport" testable. A transport that needs an exception object (Sentry) rebuilds one from `errorType`/`errorMessage` and passes `stackTrace`.

**`log_transport.dart`**

```dart
abstract interface class LogTransport {
  LogLevel get minLevel;
  void log(LogEntry entry);
}
```

Synchronous: SDK transports queue or send internally; the logger never awaits them.

**`redactor.dart`** — a pure `Redactor` class; never throws (anything it cannot process becomes `'[unredactable]'`).

- Sensitive key test: lower-case the key, strip every non-alphanumeric character, and check whether it *contains* any needle. Default needles: `password`, `token`, `authorization`, `cookie`, `secret`, `apikey`. So `api_key`, `X-Api-Key`, `accessToken`, `Set-Cookie` all match. Extra needles can be passed to the constructor.
- `Object? redactValue(Object? value)` — deep copy. Maps: values under sensitive keys become `'[REDACTED]'`, others recurse (non-string keys are stringified for the test). Iterables become lists and recurse. Strings go through `redactText`. Other objects become `redactText(value.toString())`, with a throwing `toString()` yielding `'[unredactable]'`. Depth limit 8 → `'[Truncated]'`; a container already on the current path → `'[Circular]'`.
- `String redactText(String text)` — replaces:
  - `Bearer <token>` / `Basic <credentials>` → `Bearer [REDACTED]`;
  - JWT-shaped strings (`eyJ…` three base64url segments) → `[REDACTED]`;
  - `key=value`, `key: value` and `"key": "value"` where `key` is sensitive (covers URL query strings and JSON fragments) → value replaced with `[REDACTED]`.
  - Input longer than 100 000 characters is truncated first (with a `…[truncated]` marker) so patterns stay cheap.

### `AppLogger` changes

- `debug`, `info`, `warning` gain an optional named `Map<String, Object?>? context`. Because Dart cannot mix optional positional and named parameters, `error` becomes `error(String message, {Object? error, StackTrace? stackTrace, Map<String, Object?>? context})` and `handle` becomes `handle(Object error, StackTrace? stackTrace, {String? message, Map<String, Object?>? context})`; the three existing `handle` call sites (bootstrap ×2, push service ×1) move to `message:`.
- Each call is redacted once:
  - message → `redactText`; context → `redactValue`;
  - an error object becomes `RedactedError(type, message)` (a small `Exception` holding the type name and redacted `toString()`), keeping the original stack trace.
- The redacted message, context and `RedactedError` go to Talker, so the in-app Talker screen never shows a secret.
- The same data, as a `LogEntry`, goes to every registered transport whose `minLevel` is at or below the entry's level. Each transport call is wrapped in try/catch; a failure goes to `debugPrint` and never back through the logger (no recursion).
- **Duplicate suppression:** an `Expando<int>` records the highest level each error object was reported at. A repeat at the same or lower level is dropped (for example `FlutterError.onError` and then the zone for the same object); a later report at a higher level still goes through. Values `Expando` cannot hold (strings, numbers, booleans, records, `null`) skip this check.
- `void Function() addTransport(LogTransport transport)` returns a callback that removes it.
- The push service's direct `talker.logCustom` calls are unchanged: they log notification payloads that carry no credentials. The docs say so.

### Composition

- `AppCapabilities.crashReporting`, parsed from `ENABLE_CRASH_REPORTING` (default `false`) in `Env.fromMap`.
- `lib/app/composition/crash_reporting.dart`: `Future<List<LogTransport>> buildCrashTransports(Env env)` returns `const []` as shipped and documents where an SDK transport goes (async so an SDK can initialise inside it).
- A small function, `Future<void> registerCrashTransports(AppLogger, Env, {factory})`, is awaited from `bootstrap.dart` after the DI graph is built and before the global handlers are installed. It calls the factory **only** when `crashReporting` is on; with the flag on and an empty list it logs one info line that no transport is registered.

### Tests

- Redactor: nested maps/lists, non-string keys, cycles, depth limit, key variants (`api_key`, `X-Api-Key`, `accessToken`, `Set-Cookie`), each text pattern, hostile inputs (throwing `toString()`, 1 MB string, deeply nested input, mixed iterables), and that it never throws.
- Logger: a fake transport never receives a secret from message, context or error; `minLevel` filtering; a throwing transport does not stop the others; duplicate suppression (same level dropped, higher level kept); `addTransport` removal; Talker history contains only redacted text.
- Composition: flag off → factory never invoked; flag on → transports added; `Env.fromMap` parses and rejects bad `ENABLE_CRASH_REPORTING` values.

## 2. Friendly build-error view

### Unit

`lib/shared/widgets/states/app_build_error_view.dart`:

- `AppBuildErrorView` — the fallback widget.
- `void installErrorWidgetBuilder({required bool verbose})` — `verbose: true` keeps Flutter's default `ErrorWidget` (red screen with details); `verbose: false` sets `ErrorWidget.builder = (_) => const AppBuildErrorView()`. No exception text or stack is ever shown in non-verbose mode; the error is already logged (redacted) via `FlutterError.onError`.
- `bootstrap.dart` calls `installErrorWidgetBuilder(verbose: kDebugMode)`, so release and profile get the friendly view.

### Degradation layers

The view replaces whichever subtree failed, so it cannot assume its ancestors:

1. **Full context** — `AppLocalizations` and the app theme extension are both present: render the existing `AppErrorView` with `title: l10n.errorTitle` ("Something went wrong") and `message: l10n.errorBuildMessage` (new key: "This part of the screen couldn't be shown."), no retry action.
2. **Partial or no context** — `AppIcon(AppIcons.error)` + plain `Text` with a fixed English string, wrapping itself in `Directionality(ltr)` when none exists. Colours come from the constant `AppColors.light` palette and spacing from `AppSpacing`, neither of which needs an ancestor, so no `// token-ok:` marker is needed. `AppErrorView` is not used here because it reads the theme extension and localizations.
3. **Tight constraints** — under 120 logical px tall or 200 wide: the error icon only, with a semantics label, so a failed list row cannot overflow and cascade.

No providers, no animation, no `MediaQuery`-derived sizing.

### Localization

New ARB key `errorBuildMessage` in `app_en.arb`, `app_ms.arb`, `app_zh.arb`; run `flutter gen-l10n`.

### Catalog

A catalog entry showing the view at full size and at list-tile size.

### Tests

- `verbose: false` + a throwing child → friendly title and message, in en and zh.
- `verbose: true` → Flutter's `ErrorWidget`.
- Mounted with no `MaterialApp`/`Directionality` → no exception, English fallback shown.
- 48 px-tall slot → icon only, no overflow.
- Every test restores `ErrorWidget.builder` via `addTearDown`.
- ARB parity is already covered by `test/l10n_test.dart`.

## 3. Connectivity and offline banner

### Dependency

`connectivity_plus: 7.3.1` (exact pin; 7.3.2 needs dbus ^0.8, which conflicts with `file_picker` ^12.2.0; published 2026-10-01, SDK `>=3.2.0`). Android's `ACCESS_NETWORK_STATE` permission comes from the plugin's merged manifest; `native_contract.json` does not change. iOS uses it as a Swift package; its Swift Package Manager support is confirmed while planning and the CI "Build iOS" job proves it. Not behind a capability flag: a passive listener with no account, SDK or traffic.

### Units

- **`lib/core/network/connectivity/connectivity_service.dart`**
  - `abstract interface class ConnectivityService { Future<bool> isOnline(); Stream<bool> get onlineChanges; }`
  - `ConnectivityPlusService(Connectivity connectivity)`: online when the result list contains anything other than `ConnectivityResult.none`.
  - Registered in GetIt (`injector.dart`).
- **`connectivityServiceProvider`** and **`onlineStatusProvider`** (hand-written Riverpod providers in `lib/core/di/providers.dart`, matching `pushNotificationTapProvider`): `onlineStatusProvider` is a `StreamProvider<bool>`, seeded from `isOnline()`. Going offline is applied only after a **2-second grace period** (Android briefly reports `none` during Wi-Fi ↔ mobile handoff); going online is immediate and cancels a pending offline.
- **`OnlineStatusScope`** (`InheritedWidget`, `lib/shared/widgets/feedback/`): fed by a `Consumer` in `app.dart`'s `MaterialApp.builder`. `OnlineStatusScope.isOnlineOf(context)` returns `true` without a scope. `AppScaffold` already contains a Riverpod `ConsumerWidget`, so the point is not Riverpod-freedom: it is that widget tests and the catalog, which never register a `ConnectivityService`, see "online" with no setup.
- **`AssumeOnlineConnectivityService`**: `connectivityServiceProvider` falls back to it when GetIt has no `ConnectivityService` (tests that pump `App` with provider overrides only). Without the fallback the provider would throw and Riverpod 3's automatic retry would leave pending timers in those tests.
- **`AppOfflineBanner`** (`lib/shared/widgets/feedback/`): a slim warning-tone strip with `AppIcons.offline` (new entry; `dart run tool/check_material_icons.dart` stays clean) and `l10n.offlineBannerMessage` (new key: "You're offline. Some things may not load."). Text wraps; no fixed height. An always-present `Semantics(liveRegion: true)` wrapper so the message is announced when it appears. Show/hide uses the repo's motion tokens and is instant under reduced motion. `AppBanner` is not reused: it is a Material-banner shape with required actions.
- **`AppScaffold`**: new `showOfflineBanner = true`. The banner sits directly under the app bar (under `appBarBottom` when present), or at the top of the safe area for screens with an in-body header.

### Tests

- Service: `[none]` → offline; `[wifi]`, `[none, mobile]` → online; stream mapping.
- Provider (`fakeAsync`): offline only after 2 s; a flap shorter than 2 s never emits offline; online is immediate.
- `AppScaffold`: banner shown offline, hidden online, absent without a scope, absent with `showOfflineBanner: false`; live-region semantics; no overflow at 2.0 text scale; no animation under reduced motion.
- Catalog entry for the banner.

## 4. Retry interceptor

### Unit

`lib/core/network/interceptors/retry_interceptor.dart` with a `RetryPolicy` value class (defaults below; tests inject their own) and injectable `delay` (`Future<void> Function(Duration)`), `Random` and `Future<bool> Function() isOnline`.

- **Chain order** in `buildDio`: `[AuthInterceptor, RetryInterceptor, ErrorInterceptor, logging]`. A retry calls `dio.fetch(requestOptions)`, so the auth interceptor attaches the *current* token and logging records each attempt.
- **Retryable failures:** `DioExceptionType.connectionError`, `connectionTimeout`, `sendTimeout`, `receiveTimeout`, and `badResponse` with status 502, 503 or 504. Everything else fails immediately (other 4xx/5xx, `cancel`, `badCertificate`, `unknown`).
- **Retryable requests:**
  - `GET` and `HEAD` by default (includes `BaseApi.getBytes`).
  - Others only when opted in. `BaseApi.get/post/put/delete` gain `bool? retry`: `null` = policy default, `true` = opt in, `false` = opt out. Carried in `Options.extra`.
  - Never `FormData` bodies (single-use) and never `ResponseType.stream` (`sse`, `sseEvents`).
- **Backoff:** at most 2 retries. Delay for retry `n` (0-based) = `min(4 s, 400 ms × 2ⁿ) × (0.5 + random × 0.5)`. A `Retry-After` header (seconds or HTTP date) on a retryable response, of 4 s or less, replaces the computed delay; a longer one stops retrying and returns the original failure.
- **Cancellation:** after each backoff, a cancelled token stops the retry and returns a cancel error (mapped to `CancelledException`).
- **Offline:** if `isOnline()` returns `false`, no retry is attempted.
- Attempt count lives in `requestOptions.extra`.
- Works against `MockDioAdapter` too.

### Tests (scripted fake `HttpClientAdapter`, recorded delays, seeded `Random`)

- 503, 503, 200 → success after exactly 2 retries; delays recorded and within jitter bounds.
- Three consecutive failures → failure after 3 attempts, typed `ServerException`.
- POST 503 → no retry; POST with `retry: true` → retried; GET with `retry: false` → no retry.
- 400, 404, 500 → no retry.
- Cancel before and during backoff → stops, `CancelledException`.
- `Retry-After: 2` honoured; `Retry-After: 30` → no retry.
- Offline → no retry.
- Multipart and stream requests → never retried.
- A token changed between attempts → retry carries the new `Authorization` header.

## Docs and housekeeping

- New `docs/error-handling-and-logging.md` (the page sub-project 4 listed as missing): log pipeline, redaction rules and adding keys, writing a transport with copy-paste Sentry and Crashlytics examples and the `ENABLE_CRASH_REPORTING` wiring, build-error view behaviour, `onlineStatusProvider` and the banner opt-out, retry policy and opt-in.
- Link it from `docs/README.md`; cross-link from `networking-and-api.md`, `optional-capabilities.md`, `core-infrastructure.md`.
- Add `ENABLE_CRASH_REPORTING=false` to `.env.example`, `.env.dev`, `.env.staging`, `.env.prod`.
- `docs/react-bedrock-parity.md`: rows for transport, redaction, offline banner, error boundary, retry.
- `CHANGELOG.md` entry (Kuala Lumpur date/time).
- Roadmap: Status log row and Carry-forward notes for sub-project 2.
- Generators: generated screens already use `AppScaffold`, so they get the banner with no template change; run `dart run tool/verify_generators.dart` anyway.

## Verification

- `flutter analyze --fatal-infos --fatal-warnings` (locally expect only the known 3.41 `unnecessary_import` info), `flutter test`, `dart run tool/check_architecture.dart`, `check_native_config.dart`, `check_design_tokens.dart`, `check_material_icons.dart`, `verify_generators.dart`, `flutter gen-l10n` drift.
- Do not run `dart format` on `lib` with the local 3.41 SDK over the existing `prod;`/`web;` enum lines; format new files only. CI on Flutter 3.44.6 is the authority for formatting and analyzer output.
- macOS-only checks (iOS build of the new Swift package) are proven by the CI "Build iOS" job on the PR.

## Delivery

Branch `feat/resilience` off `main`, one PR. Nothing is pushed without the owner's go-ahead.
