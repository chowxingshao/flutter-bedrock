# Closing deferred gaps — design

Sub-project 4 of the [production-readiness roadmap](../2026-12-07-production-readiness-roadmap.md). Approved with the owner on 2026-12-08.

## Goal

Two gaps the React gap roadmap deferred are closed:

1. **Push-notification taps open the right page.** A tap on a notification, while the app is open or from a cold start, opens the page its `deepLink` names, through the same route policy as everything else: a signed-out user signs in and comes back, a missing permission shows the forbidden page, and a link the app can't open is ignored.
2. **The offline banner means "can't reach the backend".** Today it means "no network interface", so Wi-Fi without internet reads as online. A reachability probe now confirms the backend answers before the app reports online.

## Decisions

| Question | Decision |
| --- | --- |
| `PushNotificationService.init()` is never called today | Call it once after the first frame when `ENABLE_PUSH` is on. The permission prompt appears on the first screen. Documented as the place to move it for a primer screen. |
| Warm tap navigation | Shell tabs (`/home`, `/settings`) use `go`. Every other route is `push`ed over the current page, so Back returns and an open form is kept. A cold tap lands over `/home`. |
| Unusable `deepLink` (missing, malformed, absolute URL, no route policy) | Ignore it: the app opens or stays where it is. Log the raw link. No UI. |
| `deepLink` format | App-relative path only (`/items/42`, query kept). Every absolute URL is refused, this flavor's scheme and host included. |
| Signed out, or missing permission | Unchanged route policy: `bedrockRedirect` sends to `/login?from=…` (returns via `safeReturnPath`) or `/forbidden`. |
| Probe target | `GET API_BASE_URL + HEALTH_CHECK_PATH` (new `.env` key, default `/`). Any HTTP reply, even 404 or 500, is reachable; only connection errors, timeouts and certificate errors are unreachable. |
| Probe timing | At launch (when the online status is first read), when the interface comes up, on resume, and when a real request fails with a connection error or timeout. While unreachable and foregrounded: backoff 2s, 4s, 8s, 16s, 32s, then every 60s. No heartbeat while reachable, nothing while backgrounded. |
| Mock mode | The probe goes through the mock adapter. Settings' mock-only dev section gets a "Simulate unreachable backend" switch (`MockScenario.offline`). |
| Placement | Push: a `PushTapRouter` at the app root. Reachability: a `ConnectivityService` decorator, so every existing consumer sees it unchanged. |
| Off switch | Push routing exists only with `ENABLE_PUSH`. Reachability has `ENABLE_REACHABILITY_CHECK`, default `true`; off means today's interface-only behaviour. |

## 1. Components

### Push

- **`lib/core/notifications/push_notification_service.dart`**
  - New interface `PushTapSource` (same file or its own file under `core/notifications/`): `PushTap? takePendingTap()` and `Stream<PushTap> get onNotificationTap`. `PushNotificationService` implements it.
  - Tap buffering is extracted into a small pure class (for example `PendingTapStream`) that the service owns: `add(PushTap)` keeps the tap in a single pending slot (latest wins) when the broadcast stream has no listener, otherwise emits it; `takePendingTap()` returns and clears the slot. `_onRemoteTap` and `_onResponse` go through it.
- **`lib/app/router/push_tap_location.dart`**: pure `String? pushTapLocation(Map<String, dynamic> data)`.
  - Reads `data['deepLink']`; non-string or empty → `null`.
  - `Uri.tryParse` fails, has a scheme or authority, does not start with `/`, or starts with `//` → `null`.
  - `policyFor(uri.path) == null` → `null`.
  - Otherwise returns `uri.toString()` (path and query).
- **`lib/app/router/push_tap_router.dart`**: `PushTapRouter({required PushTapSource source, required GoRouter router, required AppLogger logger})` with `start()` and `dispose()`.
  - `start()` handles `source.takePendingTap()` if any, then listens to `source.onNotificationTap`.
  - Per tap: location `null` → `logger.info('Push tap ignored: <raw deepLink>')`; `policyFor(path).shellTab` → `router.go(location)`; else `router.push(location)`.
- **`lib/core/di/providers.dart`**: `pushTapSourceProvider` (nullable, `null` when push is not registered). `pushNotificationTapProvider` is kept for other listeners.
- **`lib/app/app.dart`**: when push is on, after the first frame, call `init()` once (errors to the logger, app keeps running) and start a `PushTapRouter` on `goRouterProvider`'s router; dispose it with the state. Order: the router starts listening before `init()` runs, and the pending slot covers any tap that still beats it.

### Reachability

- **`lib/core/network/connectivity/reachability_connectivity_service.dart`**: `ReachabilityConnectivityService implements ConnectivityService`.
  - Constructor: the interface `ConnectivityService`, a `Future<bool> Function() probe`, and injectable timer/clock hooks for tests. Pure Dart.
  - State: `interfaceUp`, `reachable` (`bool?`, unknown at start), `foreground` (starts `true`), the in-flight probe future, the backoff step.
  - `isOnline()`: interface down → `false`; `reachable == null` → run (or join) a probe and return its result; else `reachable`.
  - `onlineChanges`: emits `interfaceUp && reachable` on every change. An interface-down event emits `false` at once and cancels backoff. An interface-up event starts a probe and emits only its result.
  - `reportFailure()`: starts a probe (joins one in flight).
  - `reportSuccess()`: if not reachable, mark reachable, reset backoff, emit.
  - `pause()` / `resume()`: pause cancels the backoff timer; resume probes when the interface is up.
  - Backoff: after an unreachable result while foregrounded and the interface is up, schedule the next probe at 2s, 4s, 8s, 16s, 32s, then 60s repeatedly. Reset on a reachable result.
- **`HttpReachabilityProbe`** (same folder): its own `Dio` with `baseUrl: env.apiBaseUrl`, 5-second connect/send/receive timeouts, `validateStatus: (_) => true`, no interceptors, and the main Dio's adapter when one is given (the mock adapter in mock mode). `call()` returns `true` on any response; `false` on `DioException` of type connection error, any timeout, bad certificate or unknown; other errors (cancel) → `false`.
- **`lib/core/network/interceptors/reachability_interceptor.dart`**: `onError` with a connection error or any timeout → `reportFailure()`; `onResponse` → `reportSuccess()`. First in `buildInterceptors` so it sees raw `DioException`s; only added when a reporter is given.
- **`lib/core/di/injector.dart`**: with `env.capabilities.reachabilityCheck`, register the decorator around `ConnectivityPlusService` as the `ConnectivityService`, and pass it to `buildDio` as the reporter. The `connectivity:` override parameter keeps working for tests.
- **`lib/core/di/providers.dart`**: `reachabilityProvider` returns the decorator or `null`.
- **`lib/app/app.dart`**: the existing `AppLifecycleListener` gains `onPause` → `pause()` and `onResume` → `resume()` through `reachabilityProvider`.

### Config, demo, settings

- **`AppCapabilities`**: `reachabilityCheck`, read in `Env` from `ENABLE_REACHABILITY_CHECK` with `fallback: true`.
- **`Env`**: `healthCheckPath` from `HEALTH_CHECK_PATH`, default `/`.
- **`.env.example`, `.env.dev`, `.env.staging`, `.env.prod`**: both keys added (`true`, `/`).
- **Mock**: the main `MockDioAdapter` is reachable from the app through a provider (registered beside `MockBackend`). Settings' mock-only dev section gets a switch "Simulate unreachable backend" that sets `scenario` to `offline` / `normal`. Reset demo also sets it back to `normal`. The mock backend's reply to the probe path (404 for `/`) counts as reachable.

## 2. Data flow

### Cold-start tap

Bootstrap restores the session → `runApp` → first frame → `PushTapRouter.start()` (pending slot empty) → `init()` fires `getInitialMessage` / launch details → the tap is emitted to the now-listening router (or, if it beat the listener, sits in the slot and is taken on start) → `router.push('/items/42')` over `/home` → the redirect applies sign-in or permission. While a gate blocks, the router is offstage and still navigates.

### Warm tap

Tap → service stream → `pushTapLocation` → `go` for shell tabs, `push` otherwise → redirect. A refused link only logs.

### Reachability

Banner subscribes → `onlineStatus()` → `isOnline()` → launch probe. Interface down → `false` → banner after the 2-second grace. Interface up → probe → `true` or backoff. A real request failing with a connection error → `reportFailure()` → probe. A real request succeeding while offline → `reportSuccess()` → online at once. Pause stops the backoff; resume probes.

## 3. Strings

One new string, the Settings dev switch label "Simulate unreachable backend", in en, ms and zh. Push routing and the probe add no user-facing text; the banner keeps its current text.

## 4. Edge cases

- A tap arrives before the router listens: kept in the pending slot, latest wins.
- Two taps in a row while warm: each pushes; Back walks back through them.
- A tap to a non-returnable route while signed out: login returns to Home (existing `safeReturnPath` rule).
- A tap while a dialog or bottom sheet is open: `push` goes on the router's navigator; the overlay stays underneath. Accepted.
- `init()` throws (bad Firebase setup): logged; the app runs without push.
- A probe in flight when the interface drops: its result is ignored while the interface is down.
- Probe while backgrounded: none start; a probe already in flight may finish and updates state.
- The retry interceptor calls `isOnline()` during a retry: it gets the last known value, or joins a probe when unknown.
- `API_BASE_URL` empty (prod template value): the probe fails → unreachable, which is correct until the project sets a URL.

## 5. Tests

### Unit

- `pushTapLocation`: relative path; query kept; `//evil.com/x`; `https://…`; `bedrock://app/items/1`; unknown path; empty; missing key; non-string value.
- `PendingTapStream`: no listener → kept, latest wins; listener → emitted, slot empty; take clears.
- `ReachabilityConnectivityService` with fake timers: launch probe; interface up waits for the probe; backoff schedule and reset; pause stops, resume probes; `reportFailure` probes; concurrent calls share one probe; `reportSuccess` flips online; interface down is offline at once; a probe result after the interface dropped is ignored.
- `HttpReachabilityProbe` with `MockDioAdapter`: 404 → `true`; `MockScenario.offline` → `false`.
- `ReachabilityInterceptor`: connection error and timeouts report a failure; a 500 response does not; a response reports success.
- `Env`: both new keys parsed, defaults applied.

### Behavior (real `GoRouter`, fake `PushTapSource`)

- Warm tap to `/items/1` pushes; Back returns to the previous page.
- Tap to `/settings` uses `go`.
- A pending cold tap lands over `/home`.
- Signed out (auth on) tap to `/items/new` → login → after sign-in, `/items/new`.
- Signed in without `items.write` → `/forbidden`.
- Refused link → location unchanged, info log written.
- Push off → no `PushTapRouter`, no `init()`.
- Reachability flag off → `ConnectivityPlusService` registered, no interceptor.

### Goldens

The Settings goldens change for the new switch. The Linux baseline is regenerated through the `update-goldens` label.

### Integration (emulator)

A new flow: open Settings, turn on "Simulate unreachable backend", see the offline banner; turn it off, the banner goes away (within the backoff window). Real push taps can't be emulator-tested: no flavor ships Firebase files.

## 6. Docs

- `docs/deep-links.md`: new "Notification taps" section (relative-path rule, push vs go, sign-in return, ignored links, where to add an entity-id fallback).
- `docs/optional-capabilities.md`: push starts after the first frame; where to move it for a primer screen.
- `docs/error-handling-and-logging.md`: connectivity section rewritten for reachability.
- `docs/networking-and-api.md`: the probe, `HEALTH_CHECK_PATH`, `ENABLE_REACHABILITY_CHECK`.
- `CHANGELOG.md` entry; roadmap Status log and carry-forward notes.

## Out of scope

- Real push delivery testing, and per-flavor Firebase files.
- A route fallback built from entity ids when `deepLink` is absent.
- Accepting absolute URLs (this flavor's scheme or link host) in `deepLink`.
- A heartbeat probe while reachable; captive-portal detection beyond "the backend answers".
- Device-token registration with a backend.

## Verification

- `flutter analyze --fatal-infos --fatal-warnings`: no issues.
- `dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver`: 0 changed.
- `flutter test --no-pub`: all pass.
- The architecture, design-token, native-config, l10n-drift and generator checks pass.
- Emulator: the new flow passes; manual check that the banner appears with the simulator on and leaves when off.
- CI green on the PR, goldens baseline included.

## Done when

Behavior tests cover warm and cold taps, signed-out taps and refused paths; the banner shows offline when the backend can't be reached on an up interface; push routing does not exist while `ENABLE_PUSH` is off and reachability does not run while `ENABLE_REACHABILITY_CHECK` is off.
