# Opt-in product services — design

Sub-project 5 of the [production-readiness roadmap](../2026-12-07-production-readiness-roadmap.md). Approved with the owner on 2026-12-08.

## Goal

Three services that most production apps add sooner or later ship in the template, each off by default behind its own `AppCapabilities` flag, following the crash-reporting pattern (a flag, a factory slot in `lib/app/composition/`, nothing initialized while the flag is off):

1. **Analytics.** Features log typed events through one `AnalyticsService`; screen views are automatic. No SDK ships: a factory returns the project's sinks, and dev/staging builds log events to the app log. Personal data is scrubbed before any sink sees an event, and the user can turn sharing off in Settings.
2. **Remote config.** Features read typed values (`ConfigKey<T>`) with local defaults. Cached values apply at startup, a background fetch refreshes them, and widgets rebuild when a value changes. No SDK ships: a factory returns the project's source; in mock mode the demo backend serves one.
3. **In-app review.** Features record significant events and ask for a review at a happy moment; a local policy decides whether to ask. Settings offers a "Rate this app" row that opens the store listing.

## Decisions

| Question | Decision |
| --- | --- |
| Scope | One spec, one PR. Three independent units in `lib/core/analytics`, `lib/core/remote_config` and `lib/core/review`, each with an interface, a disabled implementation and a real one. |
| Disabled service shape | Providers always return an object. With the flag off it is a do-nothing implementation that holds no resources, so call sites never null-check. |
| Analytics backend | No SDK. `buildAnalyticsSinks(env)` returns none; Firebase Analytics is a copy-paste example in the docs. A `DebugAnalyticsSink` writes each event to `AppLogger` at debug level in dev and staging, never prod. |
| Automatic events | Screen views only, reported with the route's path pattern (`/items/:id`), never the filled-in path. |
| Event API | `AnalyticsEvent(name, params)` value objects. Each feature declares its events as named constructors in its own folder (`ItemsEvents.created()`). |
| Names and params | Names and param keys match `^[a-z][a-z0-9_]{0,39}$` and do not start with `firebase_`, `google_` or `ga_`. At most 25 params; values are `String`, `num` or `bool`. A bad event is dropped with a warning; analytics never throws to a caller. |
| Personal data | Drop params whose key looks personal; replace email- or phone-looking string values; run `Redactor`; cap strings at 100 characters; warn in the log naming each changed key. |
| Consent | A Settings "Share usage data" switch, stored on the device. Before the user chooses, the default comes from `ANALYTICS_CONSENT_DEFAULT` (code fallback `false`; `.env.dev` sets `true`). While off, nothing reaches a sink. |
| User id | With auth and analytics on, the opaque `CurrentUser.id` is set on sign-in and cleared on sign-out. Never email or display name. |
| Remote config scope | Feature values only (`bool`, `int`, `double`, `String`). `AppCapabilities` stay build-time. |
| Remote config source | `buildRemoteConfigSource(env, api)` returns `null` (defaults and cache only) except in mock API mode, where it returns a source that reads the demo backend's `GET /app/config`. Firebase Remote Config is a copy-paste example. |
| Remote config timing | Cached values apply synchronously at startup; a background fetch starts after the first frame; on resume it fetches again when `REMOTE_CONFIG_REFRESH_MINUTES` (default 720) have passed or the last fetch failed. New values apply live. Fetch timeout 10 seconds. |
| In-app review | `in_app_review` 2.0.12, pinned. Ask only when installed ≥ `REVIEW_MIN_DAYS` (3), ≥ `REVIEW_MIN_EVENTS` (3) significant events, ≥ `REVIEW_COOLDOWN_DAYS` (90) since the last ask, once per session, in the foreground, and when the platform says review is available. |
| Rate this app | A Settings row, shown when review is on and the platform has a `STORE_URL_*`. It opens the store link through `storeLauncherProvider` (moved to `lib/core/store/`), never `requestReview()`. |
| Worked examples | Items: saving a *new* item logs `item_created`, records a significant event and calls `maybeRequestReview()`; `items_create_enabled` (remote config, default `true`) hides the "New item" button. Settings' mock-only "Dev: remote config hides New item" switch flips the demo value live. |
| Flags | `ENABLE_ANALYTICS`, `ENABLE_REMOTE_CONFIG`, `ENABLE_IN_APP_REVIEW`, all default `false`. `.env.dev` turns all three on; staging, prod and `.env.example` leave them off. |

## 1. Components

### Analytics (`lib/core/analytics/`)

- `analytics_event.dart` — `AnalyticsEvent(String name, [Map<String, Object> params])`, a const value class with `==`/`hashCode`.
- `analytics_sink.dart` — `abstract interface class AnalyticsSink`: `Future<void> logEvent(String name, Map<String, Object> params)`, `Future<void> logScreenView(String screenName)`, `Future<void> setUserId(String? id)`, `Future<void> setCollectionEnabled(bool enabled)`.
- `analytics_scrubber.dart` — `AnalyticsScrubber.scrub(AnalyticsEvent) → ScrubResult(event?, problems)`: validation and the personal-data pass (section 4). Pure; no I/O.
- `analytics_service.dart` — `abstract interface class AnalyticsService`: `void log(AnalyticsEvent event)`, `void screenView(String pattern)`, `void setUserId(String? id)`, `bool get consented`, `Future<void> setConsent(bool value)`. `DisabledAnalyticsService` (const; `consented` is `false`; every call does nothing). `SinkAnalyticsService(sinks, store, logger, consentDefault)`: scrubs, checks consent, fans out to each sink with each call isolated (a throwing sink is logged once per sink and skipped).
- `debug_analytics_sink.dart` — `DebugAnalyticsSink(AppLogger)`: `analytics: <name> <params>` at debug level.
- `analytics_user_binding.dart` — `AnalyticsUserBinding(SessionManager, AnalyticsService)`: listens to the session and calls `setUserId` when `currentUser?.id` changes; `dispose()` removes the listener.

### Remote config (`lib/core/remote_config/`)

- `config_key.dart` — `ConfigKey<T extends Object>(String name, T defaultValue)`; equality by name. Names match `^[a-z][a-z0-9_]{0,63}$` (assert).
- `remote_config_source.dart` — `abstract interface class RemoteConfigSource { Future<Map<String, Object?>> fetch(); }`.
- `remote_config.dart` — `abstract interface class RemoteConfig`: `T value<T extends Object>(ConfigKey<T> key)`, `Stream<Set<String>> get changes` (names whose value changed), `Future<void> start()`, `Future<void> onResume()`, `Future<void> refresh({bool force = false})`. `DefaultsRemoteConfig` (const; always defaults; `changes` is empty; the rest do nothing). `CachedRemoteConfig(source?, store, logger, refreshInterval, now, timeout)`.
- `config_value_provider.dart` — `remoteConfigProvider`, `configValueProvider` (a `Provider.family<Object, ConfigKey<Object>>` that invalidates itself when its key's name is in a `changes` event) and `extension WatchConfig on WidgetRef/Ref` with `T watchConfig<T extends Object>(ConfigKey<T> key)`.

### Review (`lib/core/review/`)

- `review_policy.dart` — `ReviewPolicy(minDaysInstalled, minSignificantEvents, cooldownDays)` and `ReviewState(firstSeen, significantEvents, lastRequested?)`; `bool isEligible(ReviewState, DateTime now)`. Pure.
- `review_platform.dart` — `abstract interface class ReviewPlatform { Future<bool> isAvailable(); Future<void> requestReview(); }` and `InAppReviewPlatform` over `InAppReview.instance`.
- `review_prompter.dart` — `abstract interface class ReviewPrompter`: `Future<void> recordSignificantEvent()`, `Future<void> maybeRequestReview()`. `DisabledReviewPrompter` (const). `PolicyReviewPrompter(policy, platform, store, logger, now, isForeground)`.

### Store link (`lib/core/store/store_launcher.dart`)

`storeLauncherProvider` moves here unchanged from `lib/features/app_gate/presentation/store_launcher.dart`; app gates import it from core. A new `storeUrlFor(Env env, TargetPlatform platform) → Uri?` returns `env.storeUrlAndroid` or `env.storeUrlIos`.

### Config (`lib/core/config/`)

- `AppCapabilities`: `analytics`, `remoteConfig`, `inAppReview` (constructor defaults `false`).
- `Env`: `ENABLE_ANALYTICS`, `ENABLE_REMOTE_CONFIG`, `ENABLE_IN_APP_REVIEW` (default `false`); `analyticsConsentDefault` (`ANALYTICS_CONSENT_DEFAULT`, default `false`); `remoteConfigRefreshInterval` (`REMOTE_CONFIG_REFRESH_MINUTES`, default 720, ≥ 1); `reviewMinDays` (≥ 0, default 3), `reviewMinEvents` (≥ 1, default 3), `reviewCooldownDays` (≥ 1, default 90). Invalid values throw `FormatException` at load.
- `KeyValueStore` gains `getInt`/`setInt`. `PrefKeys` gains `analyticsConsent`, `remoteConfigValues`, `remoteConfigFetchedAt`, `reviewFirstSeen`, `reviewSignificantEvents`, `reviewLastRequested`.

### Composition and wiring

- `lib/app/composition/product_services.dart` — `buildAnalyticsSinks(Env)` (returns `[]`), `buildRemoteConfigSource(Env, {required BaseApi api})` (mock mode: `MockRemoteConfigSource(api)`; otherwise `null`), and `registerProductServices(...)`, called by `bootstrap.dart` and the integration `launch` after `configureDependencies`. It registers `AnalyticsService`, `RemoteConfig` and `ReviewPrompter` in GetIt only for flags that are on; a factory that throws is logged and that service stays disabled.
- `lib/demo/mock_remote_config_source.dart` — `GET /app/config` through `BaseApi`. `MockBackend` gains `remoteConfig` (default `{'items_create_enabled': true}`), reset by `reset()`, served publicly at `GET /app/config`.
- `lib/core/di/providers.dart` — `analyticsProvider`, `remoteConfigProvider`, `reviewPrompterProvider`: the registered service, or the disabled one.
- `lib/app/router/screen_view_tracker.dart` — `ScreenViewTracker(GoRouter, AnalyticsService)`: listens to `routerDelegate`; on a new full location with a non-empty `currentConfiguration.fullPath`, calls `screenView(fullPath)`.
- `lib/app/app.dart` — after the first frame, when analytics is registered: start `ScreenViewTracker` and (with auth on) `AnalyticsUserBinding`; when remote config is registered: `start()`. On resume: `onResume()`. Disposed with the app.
- `lib/app/screens/settings_screen.dart` — "Share usage data" (`AppSwitch`, analytics on), "Rate this app" (review on and a store URL for this platform), "Dev: remote config hides New item" (mock mode and remote config on).
- Items — `lib/features/items/analytics/items_events.dart` (`ItemsEvents.created()` → `item_created`), `lib/features/items/config/items_config.dart` (`ItemsConfig.createEnabled`). `ItemsScreen` hides "New item" when the value is `false`; `ItemFormScreen._save` (new items only) logs the event, records a significant event and calls `maybeRequestReview()`.

## 2. Data flow

**Event.** `analytics.log(e)` → consent off? drop → scrub (invalid: drop and warn) → each sink's `logEvent` (each isolated, not awaited by the caller).

**Consent.** Startup: stored value, else `ANALYTICS_CONSENT_DEFAULT`. `setConsent(v)` stores it and calls each sink's `setCollectionEnabled(v)`; turning on also forwards the current user id. `setUserId` while consent is off only remembers the id.

**Remote config startup.** `registerProductServices` constructs `CachedRemoteConfig`, which reads `remoteConfigValues` synchronously, so the first frame already sees cached values. `App` calls `start()` after the first frame: one fetch. On success the cache is replaced as a whole (a missing key reverts to its default), `remoteConfigFetchedAt` is written, and `changes` emits the names whose effective value changed. A result whose fetch started before a newer fetch is dropped. On failure (error or 10-second timeout) the cache stays, the failure is logged at info level, and the next resume fetches regardless of the interval.

**Review.** `recordSignificantEvent()` increments the stored count (and writes `reviewFirstSeen` if missing — the constructor writes it too). `maybeRequestReview()` → not yet asked this session, foreground, policy eligible, `isAvailable()` → `requestReview()` → store `reviewLastRequested = now`, reset the count to 0. Any platform error is logged at warning level and swallowed.

## 3. Strings (en, ms, zh)

`settingsShareUsage` ("Share usage data"), `settingsShareUsageHint` ("Anonymous usage statistics help improve the app."), `settingsRateApp` ("Rate this app"), `settingsDevRemoteConfig` ("Dev: remote config hides New item").

## 4. Personal-data pass (in order)

1. Validation: name, param keys, param count, value types (a bad event is dropped whole).
2. Drop a param whose key, lower-cased with non-alphanumerics removed, contains one of: `email`, `phone`, `mobile`, `name`, `address`, `birth`, `dob`, `nric`, `passport`, `ssn`, `postcode`, `ic` (exact key only, so `icon` and `topic` survive).
3. Replace a string value that contains an email (`\S+@\S+\.\S+`) or that, as a whole, looks like a phone number (only digits, `+`, spaces, dashes, dots and brackets, with 9 or more digits) with `[REDACTED]`. ISO dates (8 digits) pass; a long numeric id sent as a string is redacted, so send ids as numbers or not at all.
4. `Redactor().redactText` on the remaining strings.
5. Cap strings at 100 characters.
6. One warning per event naming the keys dropped or replaced (never the values).

## 5. Edge cases

- Consent switched off mid-session: later events drop; earlier ones are already with the sinks.
- Two screen views for the same location (a rebuild, `refresh`) are reported once; `/items/1` then `/items/2` are two views.
- An error route (`fullPath` empty) is not reported.
- Remote config: a value of the wrong type uses the default and warns once per key per fetch; an `int` value for a `double` key is accepted; unknown keys are cached but never surface.
- A fetch that never completes is abandoned after 10 seconds; a later fetch can still apply.
- Review: the OS may show nothing; the cooldown counts attempts. `isAvailable()` false (no Play Store, simulator) means no ask and no state change.
- A factory that throws (`buildAnalyticsSinks`, `buildRemoteConfigSource`) leaves that service disabled and logs the error; startup continues.
- Flags off: no store reads or writes, no plugin calls, no tracker, binding or lifecycle work for that service.

## 6. Tests

### Unit

- `AnalyticsScrubber`: each validation rule, each personal-data rule, order, the cap, warnings.
- `SinkAnalyticsService`: consent default and stored value, consent off drops and disables sinks once, sink isolation, user id forwarding rules, screen views.
- `AnalyticsUserBinding`: sign-in sets the id, sign-out clears it, email never reaches a sink.
- `CachedRemoteConfig`: cache applies before any fetch, whole replacement, defaults for missing keys, type fallback, stale result dropped, timeout, failure keeps cache, resume interval and failed-fetch retry (injected clock, `fake_async`), `force`, `changes` lists only changed keys.
- `configValueProvider`: a widget rebuilds when its key changes and not for another key.
- `ReviewPolicy`: boundary table. `PolicyReviewPrompter`: once per session, foreground only, unavailable platform, record and reset, swallowed errors.
- `Env`: defaults, valid and invalid values for every new key. `KeyValueStore`: `getInt`/`setInt`.
- Composition: with each flag off the factory is not called and nothing is registered; a throwing factory leaves the service disabled and logs.

### Behavior

- `ScreenViewTracker` with a real `GoRouter` (`pumpRouter`): pattern not path, two ids are two views, tab switches reported, no query values.
- Settings: each row's visibility, consent persists, "Rate this app" calls the store launcher, the dev switch hides "New item" without a restart.
- Items: a new-item save logs `item_created`, records an event and asks for review; an edit does none of these.
- App gates: existing tests pass with the store launcher's new home.

### Integration (emulator)

An eighth flow: in Settings turn on "Dev: remote config hides New item", open Items, "New item" is gone; turn it off, it is back.

### Goldens

The golden harness registers none of the services, so Settings goldens should not change. If CI shows a diff, regenerate through `update-goldens`.

## 7. Docs

- New `docs/product-services.md`: adding an event and a config key, the personal-data rules and what they cannot catch, consent, the Firebase Analytics sink and Remote Config source examples, a remote-config `VersionPolicyRepository` adapter for app gates, review quotas and on-device testing.
- `docs/optional-capabilities.md`: three rows. `docs/README.md`: link. `docs/react-bedrock-parity.md`: Feature flags row. `CHANGELOG.md`. Roadmap status log and carry-forward notes.

## Out of scope

Shipping any analytics or remote-config SDK; automatic events other than screen views; a first-launch consent prompt; remote overrides of `AppCapabilities`; reading review thresholds from remote config; the remote-config app-gates adapter as shipped code (docs only); a debug-drawer view of events or config (sub-project 7).

## Verification

`flutter test --no-pub`, `flutter analyze --fatal-infos --fatal-warnings`, `dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver`, `dart run tool/check_architecture.dart`, `dart run tool/check_design_tokens.dart`, `dart run tool/check_native_config.dart`, `flutter gen-l10n` with no drift, the eight emulator flows on `emulator-5554`, and CI green. Not verifiable here: a real analytics or remote-config backend, a real review prompt (Play internal track or an iOS device), and iOS beyond CI's Build iOS job.

## Done when

Each service has behavior tests including "does not initialize while disabled"; the Items examples work in the dev flavor; `docs/product-services.md` and `docs/optional-capabilities.md` cover all three; CI is green.
