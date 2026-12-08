# App gates — design

Sub-project 3 of the [production-readiness roadmap](../2026-12-07-production-readiness-roadmap.md). Approved with the owner on 2026-12-08.

## Goal

The app knows its own version, and the backend can steer it. An installed build below the backend's minimum version is blocked behind a force-update screen. A build below the recommended version gets a dismissible "update available" prompt. A planned maintenance window covers the whole app with a maintenance screen and a retry. An unexpected 503 mid-session shows a localized maintenance state on the screen that hit it. Settings shows the app version and build number. The demo backend can simulate every state.

## Decisions

| Question | Decision |
| --- | --- |
| Where the policy comes from | Its own endpoint, `GET /app/version-policy?platform=android\|ios`, behind a `VersionPolicyRepository` interface so sub-project 5's remote config can implement it later. Checked at startup and on resume. |
| When the check fails | Apply the last successful policy, stored locally; with none stored, let the user in. A build already marked blocked stays blocked offline. |
| Maintenance scope | Planned maintenance (`maintenance: true` in the policy) covers the whole app. A mid-session 503 stays on the failing screen, where `AppErrorView` shows localized maintenance text. Cached data stays usable. |
| Store link | `storeUrl` from the policy response; else `STORE_URL_ANDROID` / `STORE_URL_IOS` from `.env.<flavor>`; else no button, and the screen says to update from the app store. |
| Prompt frequency | Once per recommended version: **Later** stores the dismissed version; the prompt returns only when the server raises the recommended version. |
| Off switch | `ENABLE_APP_GATES`, default `true` (core). Off: no request, no gate, nothing stored. The version line in Settings still shows. |
| Gate placement | Approach A: an `AppGate` widget above the router, in `MaterialApp.router`'s `builder`. Router, `route_policy.dart` and generator anchors are untouched. |
| Timing | Apply the stored policy at once, fetch in the background; no network wait before the first frame. |
| Endpoint client | Hand-written through `BaseApi`, like Items and auth. `openapi/openapi.yaml` is not changed (regenerating needs Java); the contract is documented in `docs/app-gates.md`. |
| `AppStateView` overflow | Fixed here (the deferred sub-project 8 follow-up), because the gate screens build on it. |

## 1. Components

### Feature: `lib/features/app_gate/`

**Domain (`domain/`)**

- `VersionPolicy`: `AppVersion minimum`, `AppVersion recommended`, `bool maintenance`, `Uri? storeUrl`.
- `AppVersion`: parses `major.minor.patch`. A pre-release or build suffix (`1.2.0-beta`, `1.2.0+5`) is stripped before parsing. Compares numerically per part (`1.2.10 > 1.2.9`). `AppVersion.tryParse` returns `null` for anything else.
- `GateState` (sealed): `GateOpen`, `GateUpdateAvailable(AppVersion recommended, Uri? storeUrl)`, `GateForceUpdate(Uri? storeUrl)`, `GateMaintenance`.
- `GateState evaluateGate({VersionPolicy? policy, AppVersion? installed, AppVersion? dismissedRecommended, Uri? fallbackStoreUrl})`, a pure function:
  1. No policy: `GateOpen`.
  2. `policy.maintenance`: `GateMaintenance`.
  3. Installed version unknown: `GateOpen`.
  4. `installed < minimum`: `GateForceUpdate`.
  5. `installed < max(recommended, minimum)` and `dismissedRecommended != that version`: `GateUpdateAvailable`.
  6. Otherwise `GateOpen`.
  
  The store link is `policy.storeUrl ?? fallbackStoreUrl`, kept only when its scheme is `https`, `market` or `itms-apps`.
- `VersionPolicyRepository`: `FutureResult<VersionPolicy> fetch()`.

**Data (`data/`)**

- `VersionPolicyRepositoryImpl(BaseApi api, {required String platform})`: `GET /app/version-policy` with `platform` as a query parameter. Any missing or unparsable field fails the whole fetch; nothing partial is returned.
- `VersionPolicyStore(KeyValueStore store)`: reads and writes the last-known policy (JSON) and the dismissed recommended version under new `PrefKeys`. A stored policy that fails to parse is removed and treated as absent.

**Presentation (`presentation/`)**

- `appGateProvider`: a notifier holding `AppGateStatus` (the current `GateState` plus `bool checking`). Section 2 describes its behavior. Public methods: `retry()`, `dismissUpdate()`, `onResume()`.
- `AppGate`: wraps the router's child in `App.builder`, inside `OnlineStatusScope`. For `GateForceUpdate` and `GateMaintenance` it stacks the gate screen over the child and puts the child under `Offstage` and `TickerMode(enabled: false)`, so the router's state survives. It also shows the update prompt (section 2). With the flag off it returns its child and reads no provider.
- `ForceUpdateScreen`, `MaintenanceScreen` and the update-available prompt: feature compositions from shared widgets (`AppScaffold`, `AppStateView`, `AppButton`, `AppConfirmDialog`). They are not shared widgets, so they need no catalog stories.

### Core

- `lib/core/config/app_info.dart`: `AppInfo` (`version`, `buildNumber`) loaded once in `bootstrap` from `package_info_plus` (new dependency, exact pin), exposed as `appInfoProvider`. A load failure gives `AppInfo.unknown` and a logged warning; the app still starts.
- `Env`: `ENABLE_APP_GATES` → `AppCapabilities.appGates` (fallback `true`); `STORE_URL_ANDROID` and `STORE_URL_IOS` (optional, validated as absolute URLs with an allowed scheme when present).
- `.env.example`, `.env.dev`, `.env.staging`, `.env.prod`: `ENABLE_APP_GATES=true`. Dev and staging carry placeholder store URLs; prod leaves them empty with a comment.

### App, demo, shared

- `lib/app/app.dart`: wraps the router child in `AppGate`.
- `lib/app/screens/settings_screen.dart`: a version line, `Version 0.1.0 (1)`, always shown at the end of the list. With the mock backend registered, a "Simulate app gate" `AppDropdownField` with four scenarios, shown whether or not the user is signed in.
- `lib/demo/mock_backend.dart`: a `GateScenario` (`normal`, `updateAvailable`, `forceUpdate`, `maintenance`) settable at runtime; `/app/version-policy` answers with fixed versions: normal `0.0.0`/`0.0.0`; update available `0.0.0`/`999.0.0`; force update `999.0.0`/`999.0.0`; maintenance `0.0.0`/`0.0.0` with `maintenance: true`. It sends no `storeUrl`, so the env fallback is exercised. The route needs no auth.
- `lib/shared/widgets/states/app_error_view.dart`: for a `MaintenanceException` with no explicit `message` or `title`, show localized maintenance title and text instead of `exception.message`.
- `lib/shared/widgets/states/app_state_view.dart`: scrolls when its slot is too short, and still shrink-wraps when unbounded, like the `AppBuildErrorView` fix.
- `lib/core/error/app_exception.dart` and `error_mapper.dart`: replace the "no maintenance screen" comments with a pointer to `docs/app-gates.md`.

### Endpoint contract

```json
GET /app/version-policy?platform=android

{
  "minimumVersion": "1.4.0",
  "recommendedVersion": "1.6.2",
  "maintenance": false,
  "storeUrl": "https://play.google.com/store/apps/details?id=com.example.app"
}
```

`storeUrl` is optional. The route must not require auth and must stay up during planned maintenance; a 503 from the route itself counts as a failed check, not as maintenance.

## 2. Data flow

### Cold start

1. `AppGate` builds; `appGateProvider` starts.
2. It reads the stored policy and dismissed version synchronously, evaluates, and that is the first state (`GateOpen` when nothing is stored).
3. It fetches in the background. Success: store the policy, evaluate, emit. Failure: keep the current state; log a warning with the exception type and status only.

### Resume

`App`'s existing `AppLifecycleListener` calls `onResume()`. While the state is open or update-available, it fetches only if the last attempt was 5 minutes ago or more. While blocked (force update or maintenance), it always fetches.

### Retry

The maintenance screen's **Try again** calls `retry()`: an immediate fetch, `checking: true` while it runs (the button shows loading). There is no timer-based polling.

### One fetch at a time

A call while a fetch is in flight returns that fetch. Each fetch carries a sequence number; a response older than the latest applied one is discarded.

### Update prompt

- Shown when the state becomes `GateUpdateAvailable`, at most once per process, after the frame, on the router's navigator (`GoRouter.routerDelegate.navigatorKey`).
- **Later**: `dismissUpdate()` stores the recommended version as dismissed and moves the state to open.
- **Update**: opens the store link with `url_launcher` in an external application. It does not store a dismissal; a cold start can show the prompt again.
- No store link: the prompt shows **Later** only, with the store hint in its message.
- If a blocking state arrives while the prompt is open, the prompt is closed first.

### Blocking screens

- Back (`PopScope(canPop: false)` with `SystemNavigator.pop` on Android) exits the app instead of revealing the router.
- **Update** on the force-update screen opens the store link; without one, the button is hidden and the message adds the store hint.

### Demo

Choosing a scenario in Settings sets it on the mock backend and calls `retry()`. **Reset demo**, built on both blocking screens only when the mock backend is registered, sets the scenario to normal and calls `retry()`. Mock state is in memory, so a restart also clears it; the stored policy is overwritten by the next successful check.

## 3. Screens and strings

| Surface | Content |
| --- | --- |
| Force update | `AppStateView`: icon badge, "Update required", "This version is no longer supported. Update to keep using the app.", **Update**. No store link: no button, and "Update from your app store." is appended. |
| Maintenance | `AppStateView`: "Under maintenance", "We're doing some work. Please try again shortly.", **Try again** (loading while checking). |
| Update prompt | `AppConfirmDialog`: "Update available", "A newer version is ready with the latest fixes and improvements.", **Update** / **Later**. |
| `AppErrorView` on 503 | "Under maintenance", "The service is updating. Please try again in a moment." |
| Settings | "Version {version} ({build})"; mock only: "Simulate app gate" with Normal / Update available / Force update / Maintenance. |
| Blocking screens, mock only | **Reset demo** (outlined). |

About 15 new ARB keys (`appGate*`, `settingsVersion`, `settingsDevGate*`) in en, ms and zh, then `flutter gen-l10n`. Gate screens use `AppScaffold` without an app bar for safe areas, scroll in short slots (through the `AppStateView` fix), and add no motion beyond `AppStateView`'s defaults.

## 4. Edge cases

- **Malformed response:** the whole fetch fails; last known state kept; nothing stored.
- **`recommended < minimum`:** treated as `minimum`.
- **Installed version unknown:** never blocks on version; maintenance still applies.
- **Corrupt stored policy:** removed, treated as absent.
- **503 from the policy route:** a failed check, not maintenance.
- **Auth:** the request carries no access token requirement; if the refresh interceptor is involved, a 401 here is just a failed check. The gate covers the login screen too; an expired-session redirect still happens underneath.
- **Flag off:** no provider read, no request, no stored keys; `AppGate` returns its child.
- **Logging:** exception type and status only; never `storeUrl` query strings or tokens.
- **Production:** the Settings dropdown and **Reset demo** exist only when the mock backend is registered, and production rejects mocks.

## 5. Tests

### Unit

- `AppVersion`: parsing, numeric comparison, suffix stripping, malformed input.
- `evaluateGate`: every row of the order in section 1, plus dismissed versus newer recommended, unknown installed version, `recommended < minimum`, and store-link fallback and scheme filtering.
- `VersionPolicyRepositoryImpl`: parse success and each failure (missing field, bad version, wrong type, HTTP error) through the mock adapter.
- `VersionPolicyStore`: round trip; a corrupt entry is removed.
- `Env`: `ENABLE_APP_GATES` defaults to true; store URLs validated.

### Notifier (fake repository, fake clock, in-memory store)

Cold start with nothing stored and with a stored blocking policy; background refresh replaces state; failure keeps the last known state; resume throttled when open and not when blocked; retry sets `checking`; concurrent calls share one fetch; a stale response is discarded; flag off makes no calls.

### Widget and behavior (`App` with overridden providers)

- Force update covers the router; back does not reveal it; **Update** calls a fake launcher with the right URL; no link hides the button.
- Maintenance → **Try again** → open: the user is on the same route as before.
- Update prompt appears once; **Later** stores the dismissal; a resume does not show it again; a newer recommended version shows it again.
- Settings shows the version line; the dev dropdown appears only with the mock backend.
- `AppErrorView` shows localized maintenance text for `MaintenanceException`.
- **Reset demo** appears only with the mock backend.
- `AppStateView` at 640×360 and 2× text does not overflow.

### Integration

One new flow in `integration_test/bedrock_test.dart`: Settings → simulate maintenance → the gate covers the app → **Reset demo** → back on Settings; then simulate update available → prompt → **Later**. It runs in the existing CI emulator job. Force update is covered by widget tests only.

### Goldens

Force-update and maintenance screens join `screenCases` (5 variants each, 10 PNGs, produced by the `update-goldens` workflow on Linux).

## 6. Docs

- New `docs/app-gates.md`: the endpoint contract, failure policy, store links, the flag, mock scenarios, and what a backend must do for planned maintenance.
- Updated: `docs/optional-capabilities.md` (the flag), `docs/api-and-mocks.md` (the route and scenarios), `docs/error-handling-and-logging.md` (503 handling), `.env.example`, `docs/README.md` index.
- `CHANGELOG.md` entry (Kuala Lumpur time); roadmap Status log and carry-forward notes.

## Out of scope

- Remote config as a policy source (sub-project 5 can implement `VersionPolicyRepository`).
- In-app update APIs (Play In-App Updates, App Store overlays).
- Timer-based polling during maintenance; maintenance end times or messages from the server.
- A 426 status or response header that forces a mid-session re-check.
- Adding the route to `openapi/openapi.yaml`.

## Verification

- `dart format --set-exit-if-changed .`, `flutter analyze --fatal-infos --fatal-warnings`, `flutter test --no-pub`.
- `dart run tool/check_architecture.dart`, `dart run tool/check_design_tokens.dart`, `dart run tool/check_native_config.dart` (confirm `package_info_plus` needs no `native_contract.json` change), `flutter gen-l10n` drift.
- `test/catalog/story_coverage_test.dart` passes with no new stories.
- On the Android emulator (dev flavor): each mock scenario from Settings, at 2× text and in dark mode.
- CI: all PR checks green, including the emulator flow and the new goldens.

## Done when

- Behavior tests cover force update, update available, current, maintenance, check failure and offline with a stored policy.
- The demo backend simulates each state from Settings, and the demo cannot lock itself out.
- Every new string exists in en, ms and zh.
- With `ENABLE_APP_GATES=false`, nothing is requested or stored, and a test proves it.
- The new integration flow passes in CI.
