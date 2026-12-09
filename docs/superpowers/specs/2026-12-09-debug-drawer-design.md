# Debug drawer — design

Sub-project 7 of the [production-readiness roadmap](../2026-12-07-production-readiness-roadmap.md). Approved with the owner on 2026-12-09.

## Goal

Dev and staging builds get an in-app debug drawer: one place to see the environment, logs, the session and the state of every service, and to trigger the developer actions that today sit in Settings. Production builds never contain it: the code is removed at compile time, refused at runtime as a second guard, and CI proves its absence from the prod binaries.

## Decisions

| Question | Decision |
| --- | --- |
| Panels | Five tabs: Environment, Logs, Session, Services, Actions. |
| Existing "Dev:" controls in Settings | Move to the drawer's Actions tab. Settings becomes product-only. "Dev: reset demo" stays on the blocking gate screens (the drawer is reachable there too, but the gate screen keeps its own button). |
| How it opens | A small draggable floating bug button, on every screen including gate screens. No shake, no gesture, no new dependency. |
| Mock/remote switch | A persisted API-mode override applied on the next launch, targeting a new `REMOTE_API_BASE_URL` env key. No live re-wiring. |
| Language | English-only literals, like the component catalog. A documented exemption in `CLAUDE.md` and `docs/rules/localization.md`. |
| Production exclusion | Approach A: every reference sits behind `const bool debugToolsAvailable = appFlavor != 'prod'` (Flutter's `appFlavor` is a `const`, `String.fromEnvironment('FLUTTER_APP_FLAVOR')`), so AOT removes the code; a runtime `env.flavor.isProd` refusal as a second guard; a CI marker-string check on the prod binaries. |
| Where the code lives | New top-level `lib/debug/`. Only `lib/app/app.dart`, `lib/bootstrap.dart`, `lib/app/composition/*` and tests may import it. |
| Shared widgets | The drawer uses existing shared widgets only and adds none, so no new catalog stories. The bug button is a debug composition built on `AppFloatingActionButton`, not a shared control. |
| Dependencies | None added. Talker (`talker_flutter`), prefs and secure storage are already present. No native code changes. |

Rejected approaches: a runtime-only refusal (the drawer would still ship inside the prod binary) and a separate `main_dev.dart` entry point (undoes sub-project 1's single flavor-selected entry point).

## 1. Components

### `lib/debug/`

```
lib/debug/
  debug_tools.dart              const debugToolsAvailable; the exclusion marker string
  debug_drawer_host.dart        wraps the app: bug button + drawer layer
  debug_drawer.dart             the drawer: AppScaffold + AppTabs, one tab per panel
  panels/
    environment_panel.dart
    logs_panel.dart
    session_panel.dart
    services_panel.dart
    actions_panel.dart
  api_mode_override.dart        read, validate, write and clear the override
  token_expiry.dart             expiry from a token, never its text
  recording_analytics_sink.dart last 50 scrubbed events
  pin_mismatch_log.dart         last 10 pin mismatches
```

- `debug_tools.dart` declares `const bool debugToolsAvailable = appFlavor != 'prod';` and `const String debugToolsMarker = '<unique marker>';`. The marker is referenced by drawer code that renders (for example as the drawer's semantics identifier), so it is only in a binary that contains the drawer. Its exact text is picked in the plan's spike.
- `lib/debug/` may import `core`, `shared`, `demo`, `features` and `app` like `lib/app/` can.
- `tool/check_architecture.dart` gains a rule: a file under `lib/` outside `lib/debug/` that imports `lib/debug/` is a violation unless it is `lib/app/app.dart`, `lib/bootstrap.dart` or under `lib/app/composition/`.

### Host and button (`debug_drawer_host.dart`)

- Placement in `App`'s `MaterialApp.router` builder: `PrivacyOverlay` → `DebugDrawerHost` → `OnlineStatusScope` → `AppGate` → `LoadingOverlay` → router. The bug button therefore works over gate screens, and the privacy cover still hides the drawer in the app switcher.
- `App` writes `debugToolsAvailable && !env.flavor.isProd ? DebugDrawerHost(child: x) : x`. With the const false, the compiler folds the branch away.
- The host is a `Stack`. The top layer is a draggable `AppFloatingActionButton` (regular size; the shared FAB has no small variant) with a new `AppIcons.debug` icon. On release it snaps to the nearer side edge, stays inside the safe area, and its vertical position (as a fraction of the height) and side are stored in prefs (`flutter_bedrock.debug.button_position`).
- Tapping the button opens the drawer as a full-screen layer with its own `Navigator`, so the Logs tab pushes `TalkerScreen` there and the app's router is untouched.
- Android back closes the drawer (or pops its own Navigator first) before `AppGate` or the router see it: the host claims priority through a `ChildBackButtonDispatcher` of `GoRouter.backButtonDispatcher`, the way `AppGate` does, and takes it only while the drawer is open.
- "Hide button until restart" sets an in-memory flag; nothing persists.

### Drawer (`debug_drawer.dart`)

`AppScaffold` with a close action and `AppTabs` over the five panels. Panels never own state: they read the existing providers and `getIt` registrations (`Env`, `appInfoProvider`, `sessionManagerProvider`, `appGateProvider`, `reachabilityProvider`, `onlineStatusProvider`, `remoteConfigProvider`, `analyticsProvider`, `reviewPrompterProvider`, `keyValueStoreProvider`, `privacyScreenModeProvider`, `mockBackendProvider`, `mockDioAdapterProvider`, `loggerProvider`) plus the two debug services. Widgets used: `AppScaffold`, `AppTabs`, `AppCard`, `AppListTile`, `AppSwitch`, `AppDropdownField`, `AppButton`, `AppBanner`, `AppBadge`, `AppConfirmDialog` and `AppTextField`.

### Panels

**Environment**
- Flavor, API mode, API base URL, app version and build number.
- Every `AppCapabilities` flag as on or off.
- The non-secret `Env` values: connect and receive timeouts, health-check path, store URLs, analytics consent default, remote-config refresh interval, review thresholds, pinning on/off.
- A fixed list of fields, never a loop over `dotenv.env`, so a future secret in an env file cannot reach the drawer.
- When an API-mode override is stored: an `AppBanner` saying which mode the next launch uses and whether it differs from the running one ("Next launch: remote").

**Logs**
- An entry that pushes Talker's `TalkerScreen` (the shared `AppLogger.talker`) onto the drawer's Navigator: app logs, Dio network logs and provider events in one timeline, with Talker's filter and share.
- Known limit, documented: the Dio logger logs URLs as they are, so query strings appear. `AppLogger` messages are already redacted.

**Session** (only while auth is on)
- Auth status, user id, name and email, the session `generation`, the last sign-out reason.
- Access and refresh token expiry from `token_expiry.dart`:
  - a JWT (three base64url parts, JSON payload with numeric `exp`): the expiry time and time remaining;
  - in mock mode, a demo token (`<account>.<a|r>.<issuedMillis>.<serial>`): issued time plus `MockBackend`'s lifetime for that kind;
  - anything else: "unknown (opaque token)".
- Only times leave the parser. The token text is never rendered, logged or put in semantics.

**Services** (one card per service, each shown only while that service is on)
- App gate: current gate state, whether a check is running, when the policy was last checked (a new read-only `lastCheckedAt` on the gate controller, from its existing private `_lastAttempt`), and the mock scenario in mock mode.
- Connectivity: online or offline (`onlineStatusProvider`); with reachability on, interface up, last probe result and time, current backoff step, from a new read-only `ReachabilityConnectivityService.snapshot`.
- Remote config: every key and value, and the last fetch time, from a new read-only `RemoteConfig.values` (and `lastFetchedAt` where the implementation knows it). The disabled implementation returns an empty map.
- Analytics: consent state and the last 50 events, newest first (name, scrubbed parameters, time), from `RecordingAnalyticsSink`.
- Review: first seen, significant-event count, last requested, and whether a prompt is eligible now.
- Privacy screen: the mode from `privacyScreenModeProvider`.
- Certificate pinning: on or off, pinned hosts with pin counts (not the pins), the expiry date and whether it has passed, and the last 10 mismatches (time, host, received pin) from `PinMismatchLog`.

**Actions**
- Moved from Settings, shown under the same conditions as today: expire access token and expire whole session (mock backend and signed in), simulate app gate (mock backend and gates on), simulate unreachable backend (mock adapter and reachability on), remote config hides New item (mock backend and remote config on).
- Reset demo: the same function the gate screens call. It is extracted from `App.build` into `resetDemo(Ref)` (or a `WidgetRef` equivalent) in `lib/demo/`, used by both, so they cannot drift.
- Test notification tap: a text field for a deep link (for example `/items/1`) and a button. The location goes through `pushTapLocation` and the route policy exactly as `PushTapRouter` handles a tap, then the drawer closes. Works with push off. The shared mapping is extracted from `PushTapRouter` if it is not already callable on its own.
- API mode: Mock / Remote (section 2).
- Reset review state: removes the `PrefKeys.review*` keys.
- Clear app data, after a confirmation dialog: sign out, clear prefs, secure storage and the database, then show "Close and reopen the app".
- Hide bug button until restart.

### Core additions (read-only)

- `ReachabilityConnectivityService.snapshot` → `ReachabilitySnapshot` (interface online, last probe result, last probe time, backoff step). No behaviour change.
- `RemoteConfig.values` → unmodifiable `Map<String, Object?>` of current values; `lastFetchedAt` (`DateTime?`). The disabled implementation returns `{}` and `null`.
- The app gate controller exposes `lastCheckedAt` (`DateTime?`), read-only.
- No changes to `Env` (it already accepts `overrides`), `SessionManager` or `AppLogger`.

### Composition (`lib/app/`, `lib/bootstrap.dart`)

All behind `if (debugToolsAvailable)`:
- `bootstrap` reads the API-mode override before `Env.load` and passes it as `overrides`, with the self-heal in section 2.
- `buildAnalyticsSinks` adds `RecordingAnalyticsSink` (a `getIt` singleton) after the scrubber, so it records what a real sink receives.
- The `onMismatch` callback in `bootstrap` also appends to `PinMismatchLog` (a `getIt` singleton).
- The integration `launch` helper registers the debug recorders and clears the debug prefs keys; no override is applied and pinning is off.

## 2. API-mode override

- New optional env key `REMOTE_API_BASE_URL` in `.env.dev`, `.env.staging` and `.env.example`, empty with a comment. Prod never reads it; `.env.prod` does not get it.
- Stored in prefs as `flutter_bedrock.debug.api_mode` = `mock` | `remote`. No key means "follow the env file".
  - Remote → overrides `API_MODE=remote`, `API_BASE_URL=<REMOTE_API_BASE_URL>`.
  - Mock → overrides `API_MODE=mock`; the base URL is left as the file has it (the mock adapter answers every request).
- The Remote option stays selectable. While the key is empty a hint under the control names the missing `REMOTE_API_BASE_URL`, and choosing Remote shows the refusal "Set REMOTE_API_BASE_URL in .env.<flavor>.".
- Validate before saving: the drawer builds `Env.fromMap(flavor, {...fileValues, ...override})` and runs `validate()`. A `FormatException` is shown and nothing is saved. Today this refuses Remote while `ENABLE_AUTH=true` ("Configure a real AuthRepository…"), and enforces the pinning rules on the remote host.
- Confirmation dialog: "Switching signs you out and clears cached data. Close and reopen the app to use <mode>." On confirm: sign out, clear preferences, secure storage and the database (`clearAppData`), save the override. Mock data then never appears as remote data and mock tokens are never sent to a real server.
- A switch is choosing a mode different from the one the next launch would use. Choosing the mode the next launch already uses does nothing. Switching to the mode the env file selects clears the key instead of storing it (still a switch: confirm, sign out, clear).
- No restart is attempted (iOS forbids it; Android `exit(0)` looks like a crash).
- Launch self-heal: in `bootstrap`, if `Env.load` with the override throws a `FormatException`, log a warning naming the error, delete the override, and load the file values. A bad override can never brick a dev install.

## 3. Data flow

1. Launch: `bootstrap` (const-gated) reads `flutter_bedrock.debug.api_mode` from `SharedPreferences`, builds the overrides map, `Env.load(flavor, overrides: …)`, self-heals on failure.
2. Startup composition registers `RecordingAnalyticsSink` and `PinMismatchLog` (const-gated).
3. `App` wraps the builder child in `DebugDrawerHost` (const-gated, not in prod).
4. Tap the bug button → drawer layer opens with its own Navigator; panels watch providers and rebuild as services change.
5. Actions call the same objects Settings called before (`MockBackend`, `MockDioAdapter`, `appGateProvider.notifier`, `remoteConfigProvider`, `reachabilityProvider`), the extracted `resetDemo`, and the push-tap location mapping.

## 4. Strings

- The drawer's text is English literals. `CLAUDE.md`'s localization line gains: "except the dev/staging debug drawer in `lib/debug/`, which is English-only". `docs/rules/localization.md` gains the matching Incorrect/Correct note; `test/tool/docs_rulebook_test.dart` stays green.
- Removed ARB keys (en, ms, zh), then `flutter gen-l10n`: `settingsDevExpireAccess`, `settingsDevExpireSession`, `settingsDevGate`, `settingsDevGateNormal`, `settingsDevGateUpdateAvailable`, `settingsDevGateForceUpdate`, `settingsDevGateMaintenance`, `settingsDevUnreachable`, `settingsDevRemoteConfig`.
- Kept: `appGateResetDemo` ("Dev: reset demo").

## 5. Edge cases

- Drawer open when a gate appears: the drawer stays on top; closing it shows the gate.
- Drawer open on sign-out or session expiry: panels rebuild; nothing navigates the drawer.
- The bug button never covers a gate screen's only action at its default position (start edge at 70% of the safe height, so it never covers the app's bottom-end FAB or gate actions); it can be dragged.
- Large text (2x) and dark mode: every panel scrolls and ellipsizes; no overflow.
- Reduced motion: the snap and open transitions use `AppDuration` / `AppMotion`, which respect it.
- Push off, database off, auth off, analytics off: the related cards and actions are hidden, never shown disabled without reason.
- Remote mode (no mock backend): mock-only actions are hidden.
- `REMOTE_API_BASE_URL` set but invalid: validation refuses it with the `Env` message.
- An override stored by an older build whose env changed: the launch self-heal.

## 6. Tests

### Exclusion (the roadmap's "done when")

- `tool/check_debug_exclusion.dart <path> --expect absent|present`: takes an APK (searches `lib/*/libapp.so` inside it) or a raw binary, and looks for `debugToolsMarker` as Latin-1 and UTF-16LE bytes. Unit-tested with fake APKs and binaries.
- CI: the PR `android` job builds an arm64-only prod release APK (`flutter build apk --release --flavor prod --target-platform android-arm64`) and runs `--expect absent`, and runs `--expect present` on the staging release APK it already builds (positive control). The main push job runs `--expect absent` on its prod APK. The PR `ios` job runs `--expect absent` on `build/ios/iphoneos/Runner.app/Frameworks/App.framework/App` after its existing prod build.
- Planning spike first: build prod and staging release locally and confirm the marker is found only in staging. If AOT does not keep the literal findable, the plan picks another marker form before any other task.
- Widget test: `App` with a prod `Env` has no `DebugDrawerHost` and no bug button.
- Architecture test: fixture sources prove the new `check_architecture` rule rejects `lib/core`, `lib/shared` and `lib/features` importing `lib/debug/` and allows the listed composition files.

### Secrets

- Sign in with known tokens (`access-SECRET-123…`, `refresh-SECRET-456…`), open every tab and walk the tree: no `Text`, `EditableText` or semantics label contains either token or any 8-character substring of it.
- The same with a real-shaped JWT: the expiry shows, the token text does not.

### Unit

- API-mode override: save, clear when equal to the file mode, validate-and-refuse (auth on, missing or invalid `REMOTE_API_BASE_URL`, unpinned remote host while pinning is on), launch self-heal deletes a bad override and loads file values.
- `token_expiry`: JWT `exp`, demo access and refresh tokens, malformed and opaque tokens.
- `RecordingAnalyticsSink`: capped at 50, newest first, records the scrubbed event.
- `PinMismatchLog`: capped at 10.
- `ReachabilityConnectivityService.snapshot` and `RemoteConfig.values` / `lastFetchedAt`, including the disabled implementations.
- `resetDemo`: restores every scenario it covers today.

### Widget

- Each panel shows its cards and actions only while the matching service is on.
- Button: drags, snaps to the nearer edge, stays in the safe area, restores its stored position; "Hide until restart" hides it.
- The button opens the drawer over a maintenance gate.
- Android back closes the drawer (and pops its inner route first) before the gate or router.
- Confirmation dialogs for Clear app data and the API-mode switch; Cancel changes nothing.
- Test notification tap: `/items/1` opens the item through the route policy; a refused location does nothing and logs.
- Every panel in light, dark and 2x text without overflow.
- Settings no longer shows any "Dev:" control; `settings_screen_test.dart` and `app_gate_test.dart` lose the moved cases, which move to drawer tests.

### Integration (emulator)

- The flows that tap Settings' "Dev:" controls (app gates, offline banner, remote config) open the drawer and use the Actions tab instead.
- New flow "debug drawer": open it, the Environment tab shows DEV and mock, fire a test notification tap to an item, the item opens. The suite goes from 8 to 9 flows.

### Goldens

- If the Settings screen goldens change, regenerate them with the `update-goldens` workflow (Linux is the only reference) and review the PNG diff.

### Not verified here (reported honestly)

- The drawer on a real iOS device (CI compiles it).
- Remote mode against a real backend (no `REMOTE_API_BASE_URL` exists).

## 7. Docs

- New `docs/debug-drawer.md`: each tab, opening and hiding the button, the API-mode override and `REMOTE_API_BASE_URL`, the three exclusion layers and the CI check, the "never token values" rule, the Dio-URL logging caveat, the English-only exemption.
- Updated: `docs/README.md` (index), `README.md`, `docs/testing.md` (exclusion check, new flow), `docs/ci-cd.md` (new CI steps), `docs/architecture.md` (`lib/debug/` boundary), `docs/api-and-mocks.md` (simulators moved to the drawer), `docs/product-services.md` and `docs/security.md` (pointers to the Services tab), `CLAUDE.md`, `docs/rules/localization.md`.
- `CHANGELOG.md` entry with Kuala Lumpur date and time.
- Roadmap: status line, Status log row 7, sub-project 7 carry-forward notes.

## Out of scope

Shake or gesture opening; live API-mode switching; editing remote-config values; network throttling; layout or grid overlays; a crash-reporting test throw; localizing the drawer; pinning the notification-action and FCM background isolates (sub-project 6 deferral, unchanged).

## Verification

- `flutter test --no-pub`, `flutter analyze --fatal-infos --fatal-warnings`, `dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver`.
- `dart run tool/check_architecture.dart`, `dart run tool/check_native_config.dart`, `dart run tool/check_design_tokens.dart`, `dart run tool/check_rulebook.dart`, `flutter gen-l10n` drift.
- Local: `flutter build apk --release --flavor prod --target-platform android-arm64` then `dart run tool/check_debug_exclusion.dart <apk> --expect absent`; the staging APK with `--expect present`.
- Emulator: `flutter test integration_test/bedrock_test.dart --flavor dev -d emulator-5554` (9 flows).
- CI: all PR checks green, including the new exclusion steps and Build iOS.

## Done when

- A CI check proves the prod Android and iOS binaries do not contain the drawer, and a positive control proves the check sees it in staging.
- A test proves a prod `Env` never mounts the host.
- A test proves token values never appear in the drawer.
- The drawer uses shared widgets only, Settings has no "Dev:" controls, and all checks above are green.

## Changes after approval (2026-12-09, during execution)

- The floating button is a regular-size `AppFloatingActionButton` (the shared FAB has no small variant) and the icon is `AppIcons.debug`, not `AppIcons.bug`.
- The button's default position is the start edge at 70% of the safe height, so it never covers the app's bottom-end FAB or gate actions.
- The Remote option stays selectable; a hint under the control names the missing `REMOTE_API_BASE_URL`, and choosing it shows the refusal.
- A switch signs out and clears preferences, secure storage and the database (`clearAppData`), not only the read cache and database.
- The integration `launch` helper registers the debug recorders and clears the debug prefs keys; no override is applied and pinning is off.
- The "next launch" mode is the stored override, else the mode the env file selects (`envFileApiMode`, the same default as `Env.fromMap`), not the running mode.
- A refused deep link in the Actions panel is logged at info with a sanitized, length-limited form of the input (`PushTapRouter.describeForLog`).
