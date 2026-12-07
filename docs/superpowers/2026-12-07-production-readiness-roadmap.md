# Flutter Bedrock: production-readiness roadmap

Created 2026-12-07. Status: **sub-project 1, native flavors, done and merged (PR #8, 2026-12-07). Next: sub-project 2, test and CI hardening.**

This is the continuity document. It replaces [the React gap roadmap](2026-12-01-react-gap-roadmap.md), whose sub-projects 1-7 are all done and merged; read that file only for history and its carry-forward notes. Numbering restarts at 1 here. Each sub-project below gets its own brainstorm, spec, plan and implementation cycle. When one finishes, update the [Status log](#status-log) and the carry-forward notes before starting the next.

## How to resume

1. Read this file, then `CLAUDE.md` and the Status log.
2. Pick the first sub-project not marked Done. Run the brainstorming skill for it only; do not mix sub-projects.
3. Specs go to `docs/superpowers/specs/YYYY-MM-DD-<topic>-design.md`, plans to `docs/superpowers/plans/`.
4. Before finishing a sub-project, follow "Constraints every sub-project must respect" and fill in its Status log entry.

## Why this exists

After the React gap work, the owner listed 15 features that most production Flutter apps end up needing. On 2026-12-07 the list was checked against the repo and sorted with the owner. This roadmap keeps what belongs in the template and orders it.

## Inclusion rule (decided 2026-12-07)

**Core plus opt-in extras.**

- **Core** ships on by default: something nearly every app built from the template needs.
- **Opt-in** ships off behind an `AppCapabilities` flag, like crash reporting: a no-op or local default, a documented slot for a real backend, and nothing initializes while the flag is off (`CLAUDE.md`).
- **Developer experience** exists only in dev and staging builds or in CI; production never contains it, as production already rejects mocks.

### Sorted list

| # | Candidate | Group | Where it goes |
| --- | --- | --- | --- |
| 1 | Token refresh | Already done | React gap roadmap sub-project 5 (PR #5). There is no `feat/token-refresh` branch. |
| 2 | Offline cache pattern | Already done | React gap roadmap sub-projects 6-7: `ReadCache`, Items on Drift, `watch()`, migrations, in-memory tests, generator `--cached`/`--local`. |
| 3 | Side-by-side dev/prod installs | Core | Sub-project 1 |
| 4 | Force-update and maintenance screen | Core | Sub-project 3 |
| 5 | Push-notification tap routing | Core (when push is on) | Sub-project 4 |
| 6 | Connectivity: reachability check | Core | Sub-project 4. The offline banner already exists. |
| 7 | Analytics abstraction | Opt-in | Sub-project 5 |
| 8 | Feature flags / remote config | Opt-in | Sub-project 5. Local flags exist as `AppCapabilities`. |
| 9 | Privacy screen on app switch | Opt-in | Sub-project 6 |
| 10 | Certificate pinning | Opt-in, off by default | Sub-project 6 |
| 11a | App-version display | Core | Sub-project 3 |
| 11b | In-app review | Opt-in | Sub-project 5 |
| 12 | Debug drawer | Developer experience | Sub-project 7 |
| 13 | Integration test on CI | Developer experience | Sub-project 2. The flows already exist. |
| 14 | Whole-screen goldens | Developer experience | Sub-project 2 |
| 15 | Commit-message lint on CI, pre-push hook | Developer experience | Sub-project 2 |

### Out of scope

Heavy state-sync frameworks, GraphQL, and web or desktop support. The template is deliberately Android/iOS only.

## Sub-projects

Order matters. 1 comes first because it changes every build and run command, CI and the docs; anything built earlier would be rewritten. 2 comes next so that integration tests and screen goldens guard everything after it. 7 comes last because it surfaces what 1 and 5 add. 3-6 are independent of each other but are ordered core before opt-in.

### 1. Native flavors (core)

Testers can install dev, staging and prod side by side, each with its own app id, name and icon.

**Findings (2026-12-07):**
- Flavors are Dart-only today: `lib/core/config/flavor.dart` plus `lib/main_dev.dart`, `main_staging.dart`, `main_prod.dart` (and `main.dart` defaulting to dev). `docs/deployment.md` ("Flavors") says there are no Gradle product flavors or iOS schemes on purpose. This sub-project reverses that decision, with the owner's agreement.
- `android/app/build.gradle.kts` has one `applicationId` (`com.example.flutterbedrock`) and no `flavorDimensions`. iOS has one `Runner.xcscheme` and the stock `Debug`/`Profile`/`Release.xcconfig`.
- No Firebase config files are committed (`google-services.json`, `GoogleService-Info.plist`), so per-flavor Firebase config is a documentation and placement question, not a migration.
- CI builds `-t lib/main_dev.dart` (debug APK), `-t lib/main_prod.dart` (release AAB/APK) and `-t lib/main_catalog.dart` (catalog APK), and Build iOS runs only on `pull_request`. Every one of these needs `--flavor` once flavors exist.
- `tool/setup_project.dart` renames the app id, and `tool/native_contract.json` + `check_native_config` enforce native values. Both must learn about per-flavor ids.

**Scope candidates:** Android `flavorDimensions` with `applicationIdSuffix`, per-flavor app name and launcher icon; iOS schemes and xcconfigs per flavor, with bundle-id suffix and display name; `flutter run`/`build` with `--flavor` plus the existing `-t`; a default flavor so a plain `flutter run` still works; per-flavor Firebase file placement, documented; CI, `setup_project`, `native_contract.json`, `check_native_config` and `docs/deployment.md` updated; the catalog entry point decided (its own flavor, or it rides on dev).

**Open design questions:** Does the flavor still come from the Dart entry point, or from the native flavor through a check that the two agree? Does the catalog get its own flavor? Is a pubspec `default-flavor` enough for plain `flutter run` on both platforms? How are flavor icons produced (one `flutter_launcher_icons` config per flavor, or a badge on the prod icon)? How much of the iOS work can be verified without macOS (CI Build iOS on the PR is the only check)?

**Done when:** dev, staging and prod install side by side on the Android emulator with distinct names and icons; CI builds every flavor on Android and iOS; `check_native_config` enforces the per-flavor values; the deployment doc describes the new commands.

### 2. Test and CI hardening (developer experience)

**Findings (2026-12-07):**
- `integration_test/bedrock_test.dart` has five flows (CRUD and locale; demo auth and return-to; token renewal; refused renewal; cached Items offline). They have only been run by hand on the Pixel_9 emulator; `.github/workflows/ci.yml` never runs them.
- Goldens cover shared widgets only (`test/goldens/shared_widgets_golden_test.dart`). Linux CI is the reference; the two `AppEmptyState` goldens fail on Windows by design (`docs/testing.md`).
- The local `commit-msg` hook checks Conventional Commits (`tool/hooks.dart`, `.githooks/commit-msg`), but CI does not, so `--no-verify` or an uninstalled hook gets past it. There is no `pre-push` hook. Both were deferred by the React gap roadmap's sub-project 4.
- Known emulator cautions from earlier runs: a leftover newer database fails the offline flow (`adb shell pm clear` first), and a sleeping display stalls the run.

**Scope candidates:** a CI job that runs the integration flows on an Android emulator (with the flavor from sub-project 1); screen goldens for the main screens (login, Items list, Items form, settings) in light and dark, on Linux CI; a CI check that every commit in a PR is a Conventional Commit, reusing the hook's checker; a `pre-push` hook that runs the tests, with the same bypasses as pre-commit.

**Open design questions:** Run the emulator job on every PR, or only on `main` and on demand (runner time)? Which emulator image and API level? How do screen goldens stay stable across fonts and locales? How long may a pre-push test run take before it is opt-in?

**Done when:** CI runs the integration flows on an emulator and fails on a broken flow; screen goldens run in CI; a non-conventional commit fails the PR; `pre-push` is installed by `tool/install_hooks.dart`.

### 3. App gates (core)

**Findings (2026-12-07):**
- `error_mapper.dart` maps HTTP 503 to `MaintenanceException`, and `app_exception.dart` says the template ships no maintenance screen. Nothing shows the user a maintenance state.
- There is no minimum-version check and no `package_info_plus`; nothing knows the app's own version at runtime.
- `lib/app/screens/settings_screen.dart` shows no version line.
- Startup runs in `lib/bootstrap.dart` (env, Firebase, DI, crash transports, database, auth, then `runApp`); the router's redirect logic lives in `lib/app/router/route_policy.dart` and `route_guards.dart`.

**Scope candidates:** a version-policy interface (minimum and recommended version) with a mock implementation for the demo backend; a blocking force-update screen and a dismissible "update available" prompt, linking to the store; a maintenance screen shown on `MaintenanceException` with retry; the app version and build number in settings.

**Open design questions:** Where does the version policy come from (its own endpoint, a header, or remote config from sub-project 5 later)? Is the gate a router redirect or a wrapper above the router? Does a mid-session 503 take over the whole app or only the failing screen? How is the store link configured per platform and flavor?

**Done when:** behavior tests cover blocked, recommended and current versions and the maintenance flow; the demo backend can simulate each; all strings are localized in en/ms/zh.

### 4. Closing deferred gaps (core)

**Findings (2026-12-07):**
- `PushNotificationService` emits taps on `onNotificationTap` (`pushNotificationTapProvider` in `lib/core/di/providers.dart`), including cold-start taps from `getInitialMessage`, and `PushNotificationData` carries `deepLink`. Nothing listens, so a tap only opens the app. Deferred by the React gap roadmap's sub-project 3.
- The offline banner is driven by `onlineStatusProvider` through `ConnectivityService` (`connectivity_plus` 7.3.1), which reports the interface, not reachability: Wi-Fi without internet shows as online. Deferred by the React gap roadmap's sub-project 2.

**Scope candidates:** route a tap through the existing route policy (`route_policy.dart`, `safeReturnPath`) and the deep-link paths, including a cold-start tap that must wait for auth; a reachability probe that confirms connectivity before the status flips to online, with backoff and no probe while the app is backgrounded.

**Open design questions:** What does a tap do when the target needs auth and the user is signed out (login, then return)? What happens to a tap whose path is not allowed? What does the probe hit (the API's health endpoint, configurable), and how often?

**Done when:** behavior tests cover warm and cold taps, signed-out taps and refused paths; the banner shows offline for an interface with no reachable backend; neither starts while push or the network layer is disabled.

### 5. Opt-in product services

**Findings (2026-12-07):** No analytics code exists. `AppCapabilities` (`lib/core/config/app_capabilities.dart`) holds build-time flags only; nothing can change a flag at runtime. No in-app review package. Crash reporting is the pattern to copy: a flag, a factory (`lib/app/composition/crash_reporting.dart`) and nothing built while the flag is off.

**Scope candidates:** `AnalyticsService` with a no-op default, automatic screen views from the router, and a documented real-backend slot; a `RemoteConfig` interface whose default reads local values, with typed keys; an in-app review helper that respects platform quotas; a flag for each.

**Open design questions:** Which events beyond screen views ship by default, and how are they kept free of personal data (reuse `Redactor`)? Does remote config refresh at startup only or periodically? Can remote config override `AppCapabilities`, or only feature-level flags?

**Done when:** each service has behavior tests, including "does not initialize while disabled"; `docs/optional-capabilities.md` covers all three.

### 6. Opt-in security

**Findings (2026-12-07):** Nothing hides app content in the app switcher. There is no pinning; `error_mapper.dart` only maps `DioExceptionType.badCertificate`.

**Scope candidates:** a privacy screen behind a flag, either app-wide or per route (Android `FLAG_SECURE` or a lifecycle overlay; an iOS overlay on inactive); certificate or public-key pinning configured on the Dio client, off by default, with pins per flavor and a documented rotation procedure.

**Open design questions:** App-wide or per screen? Does `FLAG_SECURE` (which also blocks screenshots) fit, or only an overlay? Pin the leaf, the intermediate or the public key? How are pins kept out of the repo for real projects?

**Done when:** behavior tests cover both while enabled and disabled; `docs/security.md` documents the rotation and failure behavior; a pin mismatch maps to a clear `AppException`.

### 7. Debug drawer (developer experience)

**Findings (2026-12-07):** There is no in-app debug tooling. Talker already collects logs, including Dio network logs (`AppLogger.talker`), so a `TalkerScreen` can show them. `Env` already knows mock or remote (`ApiMode`), and production rejects mocks.

**Scope candidates:** a drawer reachable in dev and staging builds only, showing environment and flavor, network and app logs, a mock toggle, the session (user and token expiry, never token values) and, from sub-project 5, remote-config overrides and recent analytics events.

**Open design questions:** How is it opened (gesture, shake, a floating button)? Does a mock toggle restart the app or switch at runtime? How is it kept out of production (compile-time exclusion or a runtime refusal plus a guard test)?

**Done when:** a test proves the production build cannot open it; secrets never appear in it; it uses shared widgets only.

## Constraints every sub-project must respect

From `CLAUDE.md` (re-read it before starting):

- Preserve feature-first boundaries; run `dart run tool/check_architecture.dart`.
- Version pins are deliberate. Pin any new dependency, keep `tool/native_contract.json` coherent, avoid unrelated upgrades.
- Localize every user-facing string in all ARBs (en, ms, zh) and run `flutter gen-l10n`.
- Use shared widgets and semantic tokens; extend the shared component instead of bypassing it.
- Optional services must not initialize while disabled; production rejects mocks; never log secrets.
- Generated code is committed and never hand-edited. Never delete or rename `// bedrock:anchor` markers. After a template change, run `dart run tool/verify_generators.dart`.
- Add a `CHANGELOG.md` entry (Kuala Lumpur date/time); CI fails a PR without one.
- Run format, analyze, tests and the check tools; report unavailable macOS/device/signing checks honestly.
- Do not push, publish or release without explicit authorization.

## Status log

| # | Sub-project | Status | Spec | Plan | Done on |
| --- | --- | --- | --- | --- | --- |
| 1 | Native flavors | Done (PR #8 merged 2026-12-07; main CI green) | [spec](specs/2026-12-07-native-flavors-design.md) | [plan](plans/2026-12-07-native-flavors.md) | 2026-12-07 |
| 2 | Test and CI hardening | Not started | | | |
| 3 | App gates | Not started | | | |
| 4 | Closing deferred gaps | Not started | | | |
| 5 | Opt-in product services | Not started | | | |
| 6 | Opt-in security | Not started | | | |
| 7 | Debug drawer | Not started | | | |

### Carry-forward notes

Add one entry per finished sub-project: decisions made, files and conventions introduced, things deferred, anything the next sub-project must know.

- **Sub-project 1 (2026-12-07, PR #8 merged):**
  - **Commands.** Every build names its flavor: `flutter run --flavor dev`, `flutter build apk --release --flavor staging`, and so on. pubspec `default-flavor: dev` makes a plain `flutter run` run dev. The native flavor selects the Dart `Flavor`; a missing or unknown `appFlavor` throws and never falls back to dev.
  - **Where values live.** Android: `productFlavors` in `android/app/build.gradle.kts` (id suffix, `app_name`, deep-link scheme and host placeholders). iOS: schemes, build configurations and `ios/config/<flavor>/`. `tool/native_contract.json` pins them and `dart run tool/check_native_config.dart` enforces them (141 settings); `tool/setup_project.dart` renames every flavor's name and scheme.
  - **Identity.** dev `com.example.flutterbedrock.dev` "Bedrock Dev" `bedrockdev`; staging `.stg` "Bedrock Stg" `bedrockstg`; prod no suffix "Flutter Bedrock" `bedrock`. Verified on the emulator: all three install side by side and each link opens only its own package.
  - **Icons.** One `flutter_launcher_icons-<flavor>.yaml` per flavor; dev and staging carry a DEV or STG ribbon. `flutter_launcher_icons` 0.14 rewrites `project.pbxproj` with LF line endings and can corrupt a project-level setting; `check_native_config` guards it, so run it after regenerating icons.
  - **Firebase slots.** `android/app/src/<flavor>/google-services.json` and `ios/config/<flavor>/GoogleService-Info.plist`; nothing is committed (`docs/deployment.md`).
  - **CI.** PRs build and upload `android-dev-debug-apk` and `android-staging-apk-<signed|debug-signed>`; main builds prod (`android-release-...`: AAB and APK). Sub-project 2's emulator job must pass `--flavor dev`.
  - **iOS.** Never built locally (no macOS). PR #8's Build iOS job compiled the prod build and passed `xcodebuild test -scheme dev` on a simulator, after a `flutter build ios --config-only --flavor dev` step that lets Flutter prepare the dev scheme. Each flavor xcconfig sets `FLAVOR = $(APP_FLAVOR)` so an archive started from Xcode uses its scheme's flavor; that path, a device run and the Firebase copy phase with a real plist are still unexercised.
  - **Flagged by task reports.** The DEV/STG label text is tiny at launcher size (the ribbon colour is what distinguishes them). The placeholder prod logo is a solid dark square, so adaptive-mask cropping is not visible; check the crop when a real logo lands. Flutter builds on Windows rewrite `lib/l10n/generated/*.dart` with CRLF-only changes; restore with `git checkout -- lib/l10n/generated`.
- **Carried over from the React gap roadmap (still deferred, not scheduled here):** `ReadCache.watch` error sanitizing (Ruling 8); a template test for the generated form's save-failure path (Ruling 9); a large-text and reduced-motion device pass on generated `--local` screens; offline writes and an outbox; a detail screen and per-user partitions for generated features; retrofitting a database mode onto an existing feature; proactive token refresh; network breadcrumbs for crash transports; guarding `go()` with `GoRoute.onExit`.
