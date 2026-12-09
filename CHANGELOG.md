# Changelog

All notable changes to this template are documented here. Dates are in
`YYYY-MM-DD` format; entries are newest first.

## 2026-12-09 15:43 — Motion library

- Added: six shared motion widgets in `lib/shared/widgets/motion/`: `AppShake`, `AppPop`, `AppPulse`, `AppCountUp`, `AppSwap` and `AppExpand`, each with a catalog story, behaviour tests and reduced-motion handling; one-shot motions replay when a `trigger` value changes.
- Added: `AppTextHero` (a text `Hero` with a style-blending shuttle, off under reduced motion, optional `maxLines`) and `AppListTile.titleHeroTag`.
- Added: a "Motion recipes" catalog showcase (flip card and drawn success check, `lib/catalog/motion_recipes.dart`).
- Added: two token-guard rules in `tool/check_design_tokens.dart`: `Curves.` outside `lib/shared/theme/`, and `flutter_animate` imports outside `lib/shared/` and `lib/bootstrap.dart`.
- Added: motion tokens: `AppScale` (`pressSubtle`, `press`, `pressStrong`, `pop`, `pulse`, `swapIn`, `dialogIn`), `AppDuration.stagger` and `AppMotion.shakeDistance`.
- Changed: the login form shakes on a failed sign-in; the Items name is a hero from the list to the detail screen, and the detail heading sits above the async view (scrolling once it reaches 30% of the screen height) so the flight has a destination on the first frame.
- Changed: `AppDialogMotion.of(context)` replaces `AppDialogMotion.style`; `AppPressable` scales and `AppMotion.stagger` come from the new tokens.
- Changed: `docs/motion.md` is rewritten around a "which motion for what" table.
- Fixed: dialogs, the scroll-to-top button and the splash animation now honour reduced motion.

## 2026-12-09 11:23 — Debug drawer

- Added: a dev/staging-only in-app debug drawer (`lib/debug/`), opened from a draggable floating bug button, with Environment, Logs, Session, Services and Actions tabs. It never shows token values (docs/debug-drawer.md).
- Added: an API-mode override (Mock or Remote) in the Actions tab, with `REMOTE_API_BASE_URL` (empty in `.env.dev`, `.env.staging` and `.env.example`, absent from `.env.prod`); switching signs out, clears local data and applies on the next launch.
- Added: production exclusion: `debugToolsAvailable` const flag, `App` refuses to mount the drawer for a prod or missing `Env`, an architecture rule on who may import `lib/debug`, and `tool/check_debug_exclusion.dart`, run in CI on the staging APK (present), the prod APK (absent) and the iOS `App.framework` (absent).
- Added: a ninth emulator flow for the drawer; the gate, offline-banner and remote-config flows now drive it.
- Changed: the Settings "Dev:" controls moved to the drawer's Actions tab; Settings has none. "Dev: reset demo" stays on the blocking gate screens. Some core services expose read-only getters for the drawer.
- Removed: nine `settingsDev*` ARB keys.
- Fixed: the "optional demo auth" emulator flow waits for "Sign in" after Sign out instead of assuming one settle is enough (a known CI flake).

## 2026-12-08 21:58 — Opt-in security

- Added: opt-in privacy screen (`ENABLE_PRIVACY_SCREEN`, on in `.env.dev`): app content is hidden in the app switcher on every screen — Android 13+ blanks the Recents card (the stored snapshot; opening Overview straight from the app can still show a live tile), iOS covers the window with the launch screen, Android 7-12 falls back to a Flutter overlay. Screenshots still work (docs/security.md#privacy-screen).
- Added: opt-in certificate pinning (`ENABLE_CERT_PINNING`, `CERT_PINS`, `CERT_PINS_EXPIRE`): leaf public-key (SPKI) pins per host, checked for every dart:io client before any request bytes are sent; at least 2 pins per host; an optional expiry date after which pins stop being enforced (docs/security.md#certificate-pinning).
- Added: `CertificatePinningException` with localized copy in `AppErrorView`; a pin failure is not retried, does not show the offline banner and keeps the session.
- Changed: `crypto` is a regular dependency (it was dev-only).

## 2026-12-08 19:31 — Product services

- Added: opt-in analytics (`ENABLE_ANALYTICS`): typed `AnalyticsEvent`s per feature, automatic screen views by route pattern, a privacy pass that drops personal-looking keys and values, a Settings "Share usage data" switch (`ANALYTICS_CONSENT_DEFAULT`), the opaque user id with auth on, and a factory slot for your backend; dev and staging log events (docs/product-services.md).
- Added: opt-in remote config (`ENABLE_REMOTE_CONFIG`): typed `ConfigKey`s read with `ref.watchConfig`, cached values at startup, a background fetch, refresh on resume after `REMOTE_CONFIG_REFRESH_MINUTES`; the demo backend serves `GET /app/config`, and Settings' "Dev: remote config hides New item" shows a live change.
- Added: opt-in in-app review (`ENABLE_IN_APP_REVIEW`, `in_app_review` 2.0.12) with a local policy (`REVIEW_MIN_DAYS`, `REVIEW_MIN_EVENTS`, `REVIEW_COOLDOWN_DAYS`) and a Settings "Rate this app" row that opens the store listing.
- Changed: Items logs `item_created` and may ask for a review after a new item is saved; its New item button follows `items_create_enabled`. `.env.dev` turns all three services on.
- Changed: `storeLauncherProvider` moved to `lib/core/store/store_launcher.dart`.
- Added: an eighth emulator flow for the remote-config demo.

## 2026-12-08 15:41 — Notification taps and reachability

- Added: tapping a notification opens the page in its `deepLink` (an app-relative path), through the route policy: sign-in then return, the forbidden page for a missing permission; a link the app can't open is ignored and logged (docs/deep-links.md#notification-taps).
- Fixed: push never started with `ENABLE_PUSH=true`; `App` now calls `init()` after the first frame, and a cold-start tap is no longer lost.
- Changed: the offline banner shows when the backend can't be reached, not only when no network interface is up (`ENABLE_REACHABILITY_CHECK`, default on; `HEALTH_CHECK_PATH`, default `/`).
- Added: in mock mode, Settings' "Dev: simulate unreachable backend" switch, and an emulator flow in `integration_test/bedrock_test.dart` that toggles it and checks the offline banner appears and goes away. The integration job now runs seven flows.
- Fixed: on an Android cold start the first reachability read no longer reports offline while the backend is up (the interface's initial event joined the first probe instead of discarding it); returning from the notification shade or a system dialog no longer probes.
- Changed: an ignored notification link is logged cut to 200 characters, with control characters shown as `?`.

## 2026-12-08 10:38 — App gates

- Added: force-update and update-available gates driven by `GET /app/version-policy` (`lib/features/app_gate`, docs/app-gates.md), with the last known policy applied offline; on by default, `ENABLE_APP_GATES=false` turns it off.
- Added: planned maintenance covers the app with a maintenance screen and Retry; a mid-session 503 shows localized maintenance text in `AppErrorView`.
- Added: Settings shows the app version and build number (`package_info_plus` 10.2.2); in mock mode, "Dev: simulate app gate" switches the demo backend's policy.
- Added: `STORE_URL_ANDROID` / `STORE_URL_IOS` fallback store links.
- Fixed: `AppStateView` (behind `AppEmptyState` and `AppErrorView`) scrolls when its slot is too short instead of overflowing.

## 2026-12-07 23:29 — Component stories

- Added: every shared widget has a catalog story, a list of named states (`lib/catalog/stories/`), shown on the phone as family → story → states. The hand-written `lib/catalog/catalog_examples.dart` is replaced by 58 stories; the motion and API demos stay as showcases.
- Added: `test/catalog/story_coverage_test.dart` fails when a public widget in `lib/shared/widgets` has no story, no `covers` entry and no reasoned exemption.
- Added: every story state is smoke-tested on every OS in light, dark and 2x text; a state can opt into a Linux golden (`golden: true`), and stale story goldens fail a test.
- Changed: `dart run tool/generate.dart component <name> [--family <family>]` also writes the story, registers it above the new `// bedrock:anchor catalog-stories`, and writes a starter widget test.
- Fixed: `AppNavigationDrawer` destination labels now ellipsize instead of overflowing the drawer at large text.
- Fixed: `AppBuildErrorView`'s full layout scrolls when its slot is too short (for example at large text) and still shrink-wraps in an unbounded slot.
- Removed: `lib/catalog/catalog_examples.dart` and the unused ARB key `catalogDisabled`.

## 2026-12-07 08:55 — Test and CI hardening

- Added: CI runs the five integration flows on an Android API 35 emulator on every pull request and push to `main` (`integration` job; logcat artifact on failure).
- Added: 40 whole-screen goldens (eight screens or states, light, dark, text scale 2, Malay and Chinese) through the real app and router (`test/goldens/screens/`), plus a smoke test that pumps the same cases on every OS.
- Added: the `commits` CI job (`tool/check_commits.dart`) fails a pull request with a commit that is not a Conventional Commit, including `fixup!`, `squash!` and `amend!` commits.
- Added: a `pre-push` hook that runs `flutter test` when the pushed commits change code. Existing installs get it on the next pull.
- Added: the `update-goldens` workflow regenerates goldens on Linux (pull request label `update-goldens`, or run manually).
- Changed: golden tests run on Linux only and skip elsewhere, so `flutter test` on Windows is green; they are tagged `golden` (`dart_test.yaml`).
- Removed: the unused `test/screenshots/screenshot_util.dart`.

## 2026-12-07 04:39 — Native flavors

- Added: native `dev`, `staging` and `prod` flavors on Android (`productFlavors`) and iOS (a scheme and three configurations per flavor), so all three install side by side. Each has its own id (`.dev`, `.stg`, none), name, ribbon icon (`flutter_launcher_icons-<flavor>.yaml`), deep link scheme and host, and Firebase slots (`android/app/src/<flavor>/google-services.json`, `ios/config/<flavor>/GoogleService-Info.plist`). The staging APK is now a PR artifact. The prod launcher icon is now the placeholder dark-square icon from `assets/logo/app-logo.png` instead of the stock Flutter logo, because the icons are regenerated from the config.
- Changed: `flutter run --flavor <name>` replaces `-t lib/main_<flavor>.dart` (the three entry points are removed); a plain `flutter run` is dev (pubspec `default-flavor`). A missing or unknown flavor throws at startup. Release builds use `--flavor prod` and the flavored output paths (`bundle/prodRelease/app-prod-release.aab`, `flutter-apk/app-prod-release.apk`). `setup_project` renames every flavor. Release readiness looks for the prod Firebase files. CI builds with `--flavor`.

## 2026-12-05 — Generator database modes

- `dart run tool/generate.dart feature <plural> <singular> --cached` scaffolds a list that caches like Items (page 1 per query and every fetched row, fresh for 1 minute, shown for up to 7 days, saved-data notice). `--local` scaffolds a device-only list with a create/edit form and delete. Both add their Drift tables and DAO to `AppDatabase`, raise the schema version, write the migration step and run build_runner and `make-migrations`, so the snapshot and schema tests come with them.
- `--local` rows are wiped when a session ends, like every table; with `ENABLE_DATABASE` off the feature's list, form and edit screens show a not-available state.
- `ReadCache` (core) holds the stale-while-revalidate logic; Items uses it with unchanged behavior.
- `AppSavedDataBanner` is now a shared widget (catalog: Feedback).
- `verify_generators` generates a plain, a cached and a local feature.
- Breaking for custom code:
  - `ItemsDao.readItem`/`watchItem`/`saveItem`/`deleteItem` are now `readRow`/`watchRow`/`saveRow`/`deleteRow`; `CachedItem` is `StoredRow<Item>`.
  - `SavedDataBanner` (Items) is `AppSavedDataBanner` in `lib/shared/widgets/feedback/`.
  - `anchors` in `tool/generator/wiring.dart` maps a file to a list of markers.

## 2026-12-04 — Local database

- The optional Drift database (`ENABLE_DATABASE`, now on in dev and staging) is a working pattern: `AppDatabase` lives in `lib/app/database/` and lists the tables and DAOs each feature owns; `composeDatabase` opens it only when enabled.
- Migrations: schema snapshots in `drift_schemas/`, `stepByStep` steps from `dart run drift_dev make-migrations`, and migration tests in `test/drift/`. Schema v2 adds the Items tables. New rule: schema changes ship a migration step and a snapshot.
- Items keeps page 1 of each list query and every fetched item: cached data shows at once and refreshes in the background (fresh for 1 minute, shown for up to 7 days), works offline, and shows "Showing saved data from {time}" when it cannot refresh. Create, edit and delete still need a connection. The detail screen follows the stored row through a `watch()` stream.
- Signing out or a session expiring wipes every table; an interrupted wipe finishes at the next launch, and a response from an earlier session is never written. The session-end hooks run before the stored tokens are deleted, so an app killed mid sign-out still wipes at the next launch. `SessionManager.reload()` (run on resume) now does nothing unless signed in, so a resume during a sign-out cannot load the old token back into memory.
- A failed pull-to-refresh or Retry on a list that was showing saved rows keeps those rows and the saved-data banner instead of an error view.
- Backup guidance: the database file is included in Android and iOS backups and is not excluded by the template (tokens are not restored with it); apps with sensitive cached data should exclude it, see `docs/local-persistence.md`.
- `FreshnessPolicy`, `Cached`, `CachedPage` and `SessionManager.addSessionEndHook` in core; `MockScenario.offline` for the demo transport. Encryption at rest is documented, not built in.
- Breaking for custom code:
  - `AppDatabase` moved from `lib/core/storage/` to `lib/app/database/`; `appDatabaseProvider` moved to `lib/app/database/database_providers.dart` and returns `AppDatabase?`.
  - `configureDependencies` no longer registers the database; `composeDatabase` does.
  - `itemProvider` is a `StreamProvider` family of `Cached<Item>` (read `.value`).
  - `PagedList` gains `cachedAt` and `revalidateError`; `PagedListController.refresh()` always goes to the network.

## 2026-12-04 — Token refresh

- A 401 renews the session once and replays the request (`SessionRefreshInterceptor`): concurrent 401s share one refresh, a request sent before the latest refresh is replayed without refreshing again, and a request still unauthorised after its replay expires the session. Uploads (`FormData`) are replayed with a clone; stream bodies are not replayed.
- A refresh (or restore) that fails offline, when the connection drops before a response, on a timeout, a 5xx, a 408 or a 429 keeps the session; a refusal (any other 4xx) signs out. A refused restore or refresh lands on `/login`, from any page, with a localized "session expired" notice, and the user returns to the same page after signing in.
- Opening the app offline keeps the session; the user is loaded when the connection returns or the app resumes. Settings shows a signed-in state without account details meanwhile. `restore()` no longer signs out on a transient failure.
- `SessionManager` stores a refresh token (`SecureStorageKeys.refreshToken`) and gains `generation`, `updateTokens`, `setCurrentUser`, `expireSession`, `lastSignOutReason`. A refresh that resolves after a sign-out or another sign-in writes nothing, and a 401 from an earlier session is neither refreshed nor replayed. `reload()` keeps a rotation that lands while it reads; ending a session notifies listeners even when a storage delete fails. `BaseApi.skipRefresh` marks requests that must not refresh. `ErrorInterceptor` keeps an `AppException` already on the error.
- Demo: access tokens expire after 2 minutes, refresh tokens are single-use and last 7 days, `POST /auth/refresh` is in the OpenAPI contract and `bedrock_api` is regenerated. Settings has dev-only "expire access token" / "expire whole session" actions on mocks. `bedrockRedirect` gains an optional `sessionExpired:`.
- Breaking for custom code:
  - `currentUser` can be `null` while `status == authenticated` (offline cold start): decide "signed in" from `authStatusProvider`, not `currentUser != null`.
  - `AuthRepository` gains `loadCurrentUser()`; `buildDio` requires `bridge:`.
  - `SessionManager.updateTokens` requires `generation:` (capture `session.generation` before the refresh request).
  - Bootstrap builds the auth repository through `composeAuth`, which constructs `DemoAuthRepository`, and overrides `authRepositoryProvider` with it: adopters replace the repository in `composeAuth`.
  - `MockBackend` no longer accepts the raw `demo-admin`/`demo-viewer` bearer tokens; with auth enabled, a dead bearer token on a public GET and `/auth/logout` with a dead token now return 401.
  - The generated `DemoSession` requires `refreshToken`.

## 2026-12-03 — Contributor workflow

- Git hooks: `dart run tool/install_hooks.dart` points git at the committed `.githooks/`. `pre-commit` format-checks staged Dart files, runs `dart analyze` and the four guards (docs-only commits skip it; deleting code files counts as a code change); `commit-msg` requires Conventional Commits. `doctor` warns when the hooks are not installed. Guide: `docs/contributing.md`.
- Rulebook: `docs/rules/` (styling, widgets, icons, forms, architecture, localization) shows each rule with Incorrect/Correct code and names its check; `test/tool/docs_rulebook_test.dart` fails when a named check or test case no longer exists.
- New guides: `docs/contributing.md`, `docs/security.md`, `docs/forms.md`.
- CI fails below 75 % line coverage of handwritten code (`tool/check_coverage.dart`; measured 78.0 %).
- `check_design_tokens` also flags literal font sizes, icon sizes and animation durations.
- Goldens for `AppButton`, `AppCard`, `AppListTile`, `AppTextField` and `AppEmptyState` in light and dark, with a 0.5 % tolerance (`test/goldens/`). CI on Linux is the reference. The two `AppEmptyState` images come from CI (Linux, Flutter 3.44.6): its wrapped text renders about 1 px lower there than on Windows with Flutter 3.41.6, a 0.96 % difference.
- A test fails on unused ARB keys; 38 unused keys (old forgot-password, OTP, reset, chat, media-picker and validator strings) were removed from all three ARBs.

## 2026-12-02 — State and navigation patterns

- `PagedListController` (`lib/core/state/`) is the standard for async, paged, filtered lists: one auto-dispose provider per query, de-duplicated pages, `loadMore`/`refresh`, a refresh when the connection returns after a failure, and a 30 second cache. Guide: `docs/state-and-navigation.md`.
- The Items list keeps its filters in the URL (`/home?q=lamp&status=active`) through `UrlQueryCodec`, so Back and deep links restore them. Item detail is a routed page (`/items/:id`) instead of a `MaterialPageRoute`.
- `lib/app/router/route_policy.dart` replaces the hard-coded route guards with one table (`permission`, `signedIn`, `returnable`, `shellTab`); the feature generator adds its entry above a new `bedrock:anchor route-policies` line.
- `AppUnsavedChangesGuard` asks before leaving a form with unsaved edits; the Items form uses it.
- A page opened by a deep link stands alone, so leaving it goes Home: `context.popOrGoHome()` (`lib/app/router/navigation.dart`) after delete and save, `AppUnsavedChangesGuard(onDiscard:)` on Discard, and `AppScaffold(onBack:)` / `AppAppBar(onBack:)` show an app-bar back button to Home when the route cannot pop (iOS has no system back). The app-bar back button now has the localized "Back" tooltip.
- Deep links: the `bedrock://app/<path>` scheme, https App Links for the host in `tool/native_contract.json`, and a not-found page for unknown paths. iOS Universal Links are an opt-in documented in `docs/deep-links.md`. `check_native_config` enforces the scheme and host, and checks the iOS host only when `Runner.entitlements` declares `applinks:`.
- The feature generator now emits a `PagedListController`, a `?q=` search, a route policy entry and four ARB keys (Title, Empty, Search, More).
- Final-review fixes: a `loadMore` page that arrives after a failed refresh no longer replaces the error, and `loadMore` does nothing while the list shows an error. A link such as `bedrock://app//evil.com/x` collapses its leading slashes to `/evil.com/x` (not found). Renaming a project twice no longer puts `_` into the iOS URL scheme.
- Breaking for custom code: `itemsControllerProvider` is now `itemsListProvider(query)`; `ItemsState` is removed; `ItemQuery` loses `page`/`pageSize`, and `ItemQuery.toParameters()` now requires `page:` and `pageSize:`; `ItemPage` is now `PageSlice<Item>`; `ItemRepository.list(query)` is now `list(query, page:, pageSize:)`; `route_guards.dart` is now `route_policy.dart`; `bedrockRedirect` takes a `Uri`; `itemForEditProvider` is now `itemProvider`; `ItemsScreen` takes a `query`.

## 2026-12-02 — Resilience

- `AppLogger` redacts secrets (keys, bearer tokens, JWTs, sensitive `key=value` pairs) before anything reaches Talker, and forwards redacted entries to pluggable `LogTransport`s. `ENABLE_CRASH_REPORTING` (off by default) gates a single registration point; Sentry and Crashlytics examples are in `docs/error-handling-and-logging.md`.
- Release builds show a localized `AppBuildErrorView` instead of Flutter's grey error box.
- An offline banner in `AppScaffold`, driven by `connectivity_plus` 7.3.1 with a 2-second grace period.
- A Dio `RetryInterceptor` retries GET/HEAD (and opted-in calls) on connection errors, timeouts and 502/503/504, at most twice with capped, jittered backoff.
- Crash-reporting setup failures no longer block app start; Riverpod provider failures are logged through the redacting `AppLogger`.
- Breaking for custom code: `AppLogger.error` takes `error`/`stackTrace` as named parameters, and `AppLogger.handle`'s message is now `message:`.

## 2026-12-02 — CI on the pinned Flutter 3.44.6 toolchain

- iOS plugins now come in through Swift Package Manager only: removed `ios/Podfile`, the CocoaPods CI cache, and the Podfile/`Podfile.lock` checks in `check_native_config`, `check_release_readiness` and `doctor`. The leftover Podfile made the iOS build fail with "The sandbox is not in sync with the Podfile.lock".
- Restored the `cupertino.dart` import that Flutter 3.44 needs for `CupertinoPageTransitionsBuilder`, locked `meta` 1.18.0, and applied the Dart 3.12 formatting of two enums.
- The Android jobs in CI and the release workflow now free unused preinstalled toolchains first (`.github/actions/free-disk-space`). The push-to-main run builds a release AAB, a release APK and the catalog APK in one job and ran out of disk.

## 2026-12-01 — Trustworthy generators and design-token guard

- The feature generator now emits a wired list slice (entity, Result repository with sample data, AsyncNotifier, AppAsyncView screen, tests) and registers its route and localized strings automatically; the component generator wraps AppCard.
- Added `tool/verify_generators.dart` and a CI `generators` job proving generated code passes format, analyze, the guards and the full test suite.
- Added a design-token guard (`tool/check_design_tokens.dart`) for raw spacing, radius and colour values, with a reasoned `// token-ok:` escape hatch, and fixed existing violations.
- The generator refuses feature/component names whose class would clash with Flutter or template types (for example `Notification`, `Result`), suggesting a prefixed name.
- Added an ARB key-parity test; removed unused route constants, `_template` references and four unused strings.

## 2026-11-06 — Documentation naming cleanup

- Standardized guide filenames to descriptive kebab-case and removed numeric title prefixes.
- Removed duplicate redirect guides, aligned page titles and rebuilt the documentation index.
- Updated documentation links and references in repository guides, tooling and native/CI comments.

## 2026-11-06 — Shared control library correction

- Reused the existing styled shared fields, selects, search, cards, dialogs and states throughout app screens and the native catalog.
- Added reusable Flutter control wrappers for radio groups, sliders, range sliders, segmented selection, list/expansion rows, dividers, tooltips, navigation, tabs, tables/pagination, autocomplete, calendar, progress, banners, snackbars and floating actions.
- Removed product-specific compositions, including bylines, Markdown/info/file cards, messaging/emoji UI, avatar groups, sections and prescribed counters.
- Preserved Motor, flutter_animate, motion presets, press/reveal/content-transition helpers and reduced-motion support; added a Motion catalog example and guide.
- Added a shared-component reuse guard, behavior/accessibility/catalog tests, and a regression for externally updated calendar dates.

## 2026-11-06 — Flutter Bedrock refactor

- Renamed the package/native identity and Git remote; removed the web target.
- Added removable offline Items CRUD, optional capabilities, demo auth and validated configuration.
- Added neutral system-font defaults, light/dark mode, localization, styling controls and a native component catalog.
- Added reproducible OpenAPI clients, safe rename/scaffolding tools, architecture checks and native smoke tests.
- Rewrote onboarding, customization, backend replacement and example-removal guides.
- Fixed item editing, inline server validation and retained-tab navigation regressions.
- See [validation evidence](docs/superpowers/validation.md) for checks and platform limitations.

## 2026-09-24

### Fixed

- **`.flutter-version` was never actually pinning the SDK.**
  `subosito/flutter-action`'s `flutter-version-file` input doesn't parse a
  bare version-only file â€” it silently fell back to latest stable.
  `setup-flutter/action.yml` now reads the file itself and passes the value
  via `flutter-version`.
- **iOS signing could fail with "No Provisioning Profile found."**
  `CODE_SIGN_STYLE = Manual` with no `PROVISIONING_PROFILE_SPECIFIER` left
  Xcode to guess which installed profile to use. `ci.yml` and `release.yml`
  now extract the profile's UUID and bundle id from the `.mobileprovision`
  itself (no bundle id hardcoded) and set both
  `PROVISIONING_PROFILE_SPECIFIER` and the `ExportOptions.plist`
  `provisioningProfiles` mapping.
- **Release artifacts could ship with no attachments.** `release.yml`'s
  `publish` step globbed `artifacts/*.aab`/`*.apk`/`*.ipa`, but
  `download-artifact`'s `merge-multiple` nests each artifact under its own
  subdirectory â€” the glob matched nothing and, with
  `fail_on_unmatched_files: false`, the Release silently published without
  its files. Changed to `artifacts/**/*.{aab,apk,ipa}`.
- **`ios` CI job pinned to Xcode 16.4**, which no longer satisfies Apple's SDK
  floor for App Store Connect / TestFlight. Bumped to `Xcode_26.3` in both
  `ci.yml` and `release.yml`. This pin is time-sensitive â€” see
  [CI/CD](docs/ci-cd.md#ios).

### Changed

- The CI `ios` job now runs on pull requests only
  (`if: github.event_name == 'pull_request'`) instead of also re-running on
  the push to `main` that follows a merge â€” macOS runners bill at 10x the
  Linux rate, and the PR run already verified the merged commit.
- `release.yml` gains an optional `VERSION_CODE_OFFSET` repository variable
  (default `0`, no behavior change for a fresh project) so a project
  migrating onto existing store history can avoid a run-number/version-code
  collision without editing the workflow. See
  [CI/CD](docs/ci-cd.md#releasing).

### Added

- **`docs/ci-secrets/`** â€” a committed, generic "how do I get this value"
  runbook for every CI secret and variable (14 files + an index), linked
  from [CI/CD](docs/ci-cd.md#secrets). No real values are ever
  written into these files.

## 2026-09-22

### Added

- **CI/CD pipeline** (`.github/workflows/ci.yml`, `release.yml`). Every push
  and pull request now runs: codegen/l10n drift detection (regenerate, then
  `git diff --exit-code`), `dart format`, `flutter analyze --fatal-infos
  --fatal-warnings`, `flutter test --coverage`, all four golden-rule guards, a
  CHANGELOG-entry check, an Android build, an unsigned iOS build plus
  simulator tests, and a web compile check. Pushing a `v*` tag builds signed
  artifacts and publishes a GitHub Release with the matching changelog section
  as its notes. **The whole pipeline is green with zero repository secrets
  configured** â€” secrets only ever add capability.
- `.flutter-version` â€” the single source of truth for the Flutter SDK
  version, read by CI and `tool/doctor.dart`.
- `tool/native_contract.json` â€” one file pinning Gradle, AGP, Kotlin, JDK,
  minSdk, Java target, desugar, the iOS deployment target, Swift version, and
  the CocoaPods platform.
- `tool/check_native_config.dart` â€” asserts every value in that contract
  against the file that declares it, failing with `file:line`, expected,
  actual, and the fix. The AGP/Kotlin/Gradle/JDK matrix can no longer drift
  one value at a time.
- `tool/doctor.dart` â€” checks the *machine*: SDK versions against
  `.flutter-version`, JDK major, whether `pub get`/codegen/`gen-l10n` have run,
  and (macOS only) Xcode, CocoaPods and `Podfile.lock`. Off macOS the Apple
  checks report `SKIP` rather than failing.
- `tool/check_release_readiness.dart` â€” reports exactly what a release
  build will produce given what is and isn't present. `--strict` (used by the
  release workflow) makes a missing keystore a hard failure, so a tag can no
  longer silently ship a debug-signed artifact.
- `tool/extract_changelog.dart` â€” turns the newest dated CHANGELOG section
  into GitHub Release notes.
- Android release signing, wired: `android/app/build.gradle.kts` now reads
  `android/key.properties` (with a committed `key.properties.example`) and
  signs with your upload key. The debug-keystore fallback stays so a fresh
  clone still builds, but it is now loud â€” it logs a warning naming the
  artifact as unpublishable.
- `android/app/proguard-rules.pro` with keep rules for the Flutter embedding,
  Drift/SQLite, Firebase Messaging, `flutter_local_notifications` (Gson
  `TypeToken` reflection), `local_auth` and Kotlin coroutines. R8 stays off;
  enabling it is now a one-line change.
- iOS signing kept out of the Xcode project: `ios/Flutter/Signing.xcconfig`
  and `ios/ExportOptions.plist` (both git-ignored, both with committed
  `.example` twins), pulled in by `#include?` so their absence is not an error.
- `ios/Runner/Info.plist` usage descriptions for camera, photo library (read
  and add), microphone and Face ID. Their absence was a runtime crash for
  `image_picker`/`file_picker`/`local_auth` and a guaranteed App Store
  rejection.
- `ios/Flutter/Profile.xcconfig`, so the Profile configuration stops borrowing
  `Release.xcconfig`.
- `.gitattributes` normalizing the index to LF, and marking `project.pbxproj`
  as `-merge` so Git refuses to auto-merge a conflicted Xcode project instead
  of producing a corrupt one.
- `.github/` supporting files: a `setup-flutter` composite action, Dependabot
  scoped to `github-actions` only (deliberately not `pub` â€” the Dart pins are
  load-bearing), a PR template carrying the golden-rules checklist, two issue
  templates, and a commented `CODEOWNERS`.
- [docs/ci-cd.md](docs/ci-cd.md) â€” pipeline map, job reference, the
  secrets table with each job's behaviour when a secret is absent, how to run
  every CI check locally, and an adoption checklist.

### Changed

- Documented SDK versions corrected from Flutter 3.41.6 / Dart 3.11.4 to
  **3.44.6 / 3.12.2** across `CLAUDE.md`, `README.md`, `docs/01`, and
  `docs/12`, all now pointing at `.flutter-version`.
- `android/gradle.properties`: JVM heap dropped from `-Xmx8G` (too large for a
  7 GB hosted runner) to `-Xmx4G`, metaspace 4G to 1G; added
  `org.gradle.parallel`, `org.gradle.caching` and `android.nonTransitiveRClass`.
- `docs/deployment.md`: the "wire signing yourself" section replaced with
  "it is wired, here is how to supply the keystore", plus new iOS signing and
  deployment-target sections.
- Every third-party GitHub Action is pinned by commit SHA with a version
  comment.

### Fixed

- **iOS deployment-target mismatch.** `project.pbxproj` declared
  `IPHONEOS_DEPLOYMENT_TARGET = 13.0` in all three configurations while
  `ios/Podfile` declared `platform :ios, '15.0'`. Both are now 15.0, and
  `check_native_config.dart` asserts they stay equal.
- **`INTERNET` permission missing from the main Android manifest.** It existed
  only in the `debug`/`profile` manifests, so release builds depended on a
  plugin's manifest merge to grant it.
- Removed the project-level `CODE_SIGN_IDENTITY[sdk=iphoneos*] = "iPhone
  Developer"`, which no longer names a valid identity.
- **`CupertinoPageTransitionsBuilder` no longer compiled.** Flutter 3.44 stopped
  re-exporting it from `material.dart`;
  `lib/shared/theme/theme_data/app_page_transitions_theme.dart` now imports
  `package:flutter/cupertino.dart`. Without this `flutter analyze` reported
  five errors on the pinned SDK.
- Repository reformatted with the pinned SDK's formatter. Dart 3.12's "tall
  style" differs from the 3.11 formatter the code was originally written with,
  so `dart format --set-exit-if-changed` would otherwise have failed on eight
  pre-existing files.
- `pubspec.lock` refreshed for Flutter 3.44.6 (four transitive packages â€” `meta`
  1.17.0 â†’ 1.18.0 and three others). No direct dependency changed; the
  documented pins stand.

## 2026-09-09

### Added

- Template initialized: `lib/core/`, `lib/app/`, `lib/shared/` design system,
  UI-only `lib/features/auth/`, the runnable `lib/features/_template/`
  example slice, l10n (en/ms/zh), the screen-test harness, tooling
  (`check_material_icons`, `find_unused_dart`), assets, and `docs/` all
  ported and genericized from a production Flutter app into a
  backend-agnostic starter template â€” package `app_template`, application id
  `com.example.app_template`.
