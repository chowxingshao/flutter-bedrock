# Flutter Bedrock: production-readiness roadmap

Created 2026-12-07. Status: **sub-projects 1 (native flavors, PR #8), 2 (test and CI hardening, PR #9), 8 (component stories, PR #12), 3 (app gates, PR #13), 4 (closing deferred gaps, PR #14) and 5 (opt-in product services, PR #15) and 6 (opt-in security, PR #16) and 7 (debug drawer, PR #17) and 9 (motion library, PR #18) done (2026-12-07/09).**

This is the continuity document. It replaces [the React gap roadmap](2026-12-01-react-gap-roadmap.md), whose sub-projects 1-7 are all done and merged; read that file only for history and its carry-forward notes. Numbering restarts at 1 here. Each sub-project below gets its own brainstorm, spec, plan and implementation cycle. When one finishes, update the [Status log](#status-log) and the carry-forward notes before starting the next.

## How to resume

1. Read this file, then `CLAUDE.md` and the Status log.
2. Pick the first sub-project not marked Done, in the run order under [Sub-projects](#sub-projects) (1, 2, 8, 3, 4, 5, 6, 7, 9), not by number. Run the brainstorming skill for it only; do not mix sub-projects.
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
| 16 | Component stories and catalog generation | Developer experience | Sub-project 8. Added by the owner on 2026-12-07 after React Bedrock's `pnpm gen component` (Plop writes a component, a test and a starter `.stories.tsx`). |
| 17 | Common motion library | Shared UI and developer experience | Sub-project 9. Added by the owner on 2026-12-08: more of the common motions real apps end up needing (shake, pulse, pop, flip, count-up and others), so features stop hand-rolling animations. Unlike the "Developer experience" group, shared widgets ship in production builds. |

### Out of scope

Heavy state-sync frameworks, GraphQL, and web or desktop support. The template is deliberately Android/iOS only.

## Sub-projects

Order matters. **Run order: 1, 2, 8, 3, 4, 5, 6, 7, 9.** Numbers are identifiers and do not change; follow the run order, not the numbers.

- 1 comes first because it changes every build and run command, CI and the docs; anything built earlier would be rewritten.
- 2 comes next so that integration tests and screen goldens guard everything after it.
- 8 comes third (moved by the owner on 2026-12-07; it was last only because it was added later). After 2, because its open question of stories driving goldens should reuse the golden setup 2 settles for Linux CI, its guard joins the CI pipeline 2 reworks, and 2's flows and goldens catch regressions from the catalog rework. Before 3-7, because they add UI (force-update, maintenance and update-prompt screens, the version line, the privacy overlay, the debug drawer): any shared widget they add then gets a generated story and must pass the guard, instead of growing the catalog gap.
- 3-6 are independent of each other but are ordered core before opt-in.
- 7 comes after 1 and 5 because it surfaces what they add.
- 9 (added 2026-12-08) is last only because it was added last. It is UI and developer experience and depends on none of the others; the owner may move it. Wherever it runs, any shared widget it adds must pass sub-project 8's story-coverage guard.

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

### 8. Component stories and catalog generation (developer experience)

Runs third, after 2 and before 3 (see the run order above).

Generating a shared component also gives the developer a starter "story" to fill in with states, and the stories stay in step with `lib/shared/widgets`, as in React Bedrock's Storybook workflow.

**Findings (2026-12-07):**

- React Bedrock's `pnpm gen component <name> <ui|feedback|feature:<folder>>` runs Plop (`plopfile.js`) and writes three files from `plop/templates/component/`: the component, a test and a starter `.stories.tsx`. The developer then fills the story in with real states, as in `src/components/ui/button.stories.tsx`. Storybook 10 (`pnpm storybook`) renders them.
- `dart run tool/generate.dart component <name>` writes only `lib/shared/widgets/<name>/<name>.dart`, from the single template `tool/templates/component/lib/shared/widgets/__name__/__name__.dart.tmpl`. It writes no test and no catalog entry, and edits no other file (`docs/generators.md`, "Component"). Its next-step text tells the developer to add the widget to `lib/catalog` and `docs/component-inventory.md` by hand (`generateComponent` in `tool/generate.dart`). `tool/verify_generators.dart` generates `component status_pill` and checks it compiles.
- The native catalog (`flutter run --flavor dev -t lib/main_catalog.dart`, `docs/component-catalog.md`) is written by hand.
  - `lib/catalog/catalog_examples.dart` (455 lines) is one `CatalogExamples` widget, with a `switch` over the ten `CatalogSection` values in `lib/catalog/catalog_registry.dart`. It is not a list of per-widget entries that a generator could append to.
  - `lib/catalog/catalog_app.dart` already has root controls for theme mode, locale, radius, borders, density, text scale, RTL and reduced motion. It runs in an isolated Riverpod scope, with no GetIt, auth, Firebase or database.
  - `test/catalog/catalog_test.dart` pumps `CatalogApp` and proves it boots without app services.
- **Baseline gap:** `lib/shared/widgets` has 62 public widget classes. A name-only search finds 21 of them nowhere in `lib/catalog`: `AppAppBar`, `AppBottomNavigationBar`, `AppCardLeading`, `AppConfirmDialog`, `AppContentTransition`, `AppDialogLayout`, `AppDoubleBackToExit`, `AppFieldLabel`, `AppIconButton`, `AppIconWithContainer`, `AppListSkeleton`, `AppListView`, `AppModalBlur`, `AppPressable`, `AppRefreshableCenter`, `AppSearchAppBarBottom`, `AppSkeletonizerScope`, `AppStateView`, `AppUnsavedChangesGuard`, `LoadingOverlay` and `RoleGate`. Some of these appear only indirectly, inside other widgets: `AppScaffold` builds `AppAppBar`, and `AppButton` and `AppCard` use `AppPressable`. So the gap of widgets nobody can see on their own is smaller than 21; the guard work must measure it properly.
- The catalog's own strings are localized: `lib/l10n/app_en.arb` already holds 30 `catalog*` keys, so catalog-only ARB keys already exist.
- `// bedrock:anchor` markers exist only in `lib/app/router` (`routes`, `route-constants`, `route-policies`) and `lib/app/database/app_database.dart`. `tool/generator/wiring.dart` inserts code above them, and the `CLAUDE.md` anchor rule protects them. No anchor exists in `lib/catalog`.
- Shared-widget goldens already exist (`test/goldens/shared_widgets_golden_test.dart`; on Windows, its two `AppEmptyState` cases fail on font rendering). Sub-project 2 adds whole-screen goldens.

**Options to brainstorm (no decision made):**

- **A. Widgetbook** ([`widgetbook`](https://pub.dev/packages/widgetbook), plus `widgetbook_annotation` and `widgetbook_generator`). `@UseCase` functions act as stories, and `build_runner` generates the catalog tree. It has knobs, addons (theme, locale, text scale, device frames) and an optional hosted Widgetbook Cloud for reviews. To investigate:
  - whether it runs well as an Android/iOS app, or needs a web or desktop target, which conflicts with the Android/iOS-only rule in `CLAUDE.md`;
  - its current versions, and whether they fit the deliberate version pins and Flutter 3.44.6;
  - whether it would sit next to `lib/catalog` and `lib/main_catalog.dart` or replace them, and what happens to the root controls `catalog_app.dart` already has;
  - whether it can use our themes, l10n and shared widgets cleanly;
  - extending `tool/generate.dart` so that it writes a starter use-case file;
  - its `build_runner` output, and the "generated code is committed" rule;
  - what it costs to adopt and to maintain.
- **B. Our own generator, no new dependency.** The component generator writes a catalog entry stub from a template under `tool/templates/component/`, with a default state and placeholders for loading, error and disabled states. A new `// bedrock:anchor catalog-entries` marker registers the stub. That needs `tool/generator/wiring.dart`, the `CLAUDE.md` anchor rule (which today names only `lib/app/router` and `app_database.dart`), and a catalog that can take appended entries instead of one `switch`. `verify_generators` checks the result.
- **C. Hybrid.** Keep the native catalog and add Storybook-like features to it ourselves, built from shared widgets, plus the generator stubs from B. Theme, locale, text-scale, RTL, density and reduced-motion switches already exist at the catalog root. What is missing is per-story state: a knobs panel for a widget's own parameters, and named states per component.
- **D. Anything else the brainstorm finds,** such as other catalog or story packages on pub.dev. Check each one's maintenance status and whether it supports Android/iOS.

**Open design questions:**

- **Guard:** should a check fail when a widget in `lib/shared/widgets` has no story or catalog entry, with an escape hatch for widgets that intentionally have none? Measure today's gap properly as its baseline (the name-only count above is 21 of 62).
- **Goldens:** should stories also drive golden tests? This links to sub-project 2's whole-screen goldens and the existing shared-widget goldens.
- **Strings:** how do generated stories get localized strings? Today the catalog adds its own `catalog*` ARB keys in en, ms and zh. Should generated stories follow that, or avoid new keys?
- **Existing entries:** what happens to the hand-written ones in `catalog_examples.dart`: migrate them, keep them, or delete them?
- **Tests:** should the component generator also write a widget test, as React's does? Today it writes none.
- **Shape:** what structure lets the catalog take generated entries, instead of one `switch` that only a human edits?

**Done when (to be firmed up in the spec):** generating a component produces a registered story or catalog entry that compiles and passes its test; `verify_generators` covers it; any guard runs in CI and the tree passes it; `docs/generators.md` and `docs/component-catalog.md` explain the workflow.

### 9. Common motion library (UI and developer experience)

**Done (2026-12-09, PR #18).** See the Status log and carry-forward notes.

Runs last for now (see the run order above); it is independent and the owner may move it.

The template already has a motion vocabulary and a few motion widgets. The owner wants more of the common motions real apps end up needing, so features stop hand-rolling animations. No decision has been made: everything below is a candidate for the brainstorm.

**Findings (2026-12-08):**

- **Engines.** `flutter_animate: ^4.5.2`, `motor: ^1.1.0` and `lottie: ^3.3.3` are dependencies (caret constraints in `pubspec.yaml`, not exact pins). `fake_async: 1.3.3` is a dev dependency, but only network and state tests use it today (`test/core/network/`, `test/core/state/paged_list_controller_test.dart`); no motion test does. `lib/bootstrap.dart` sets `Animate.defaultDuration = AppDuration.moderate` and `Animate.defaultCurve = AppCurve.enter`.
- **Tokens.** There are four token files, not two:
  - `lib/shared/theme/resources/app_duration.dart`: `micro` 100 ms, `fast` 150, `normal` 250, `moderate` 400, `slow` 600.
  - `lib/shared/theme/resources/app_curve.dart`: `enter` (easeOutCubic, the house default), `exit` (easeInCubic), `swap` (easeInOut) and `overshoot` (easeOutBack). `overshoot` is used nowhere; its doc names a "moments heart burst" that does not exist in this repo.
  - `lib/shared/theme/resources/app_scale.dart`: one token, `pushedBack` 0.94.
  - `lib/shared/theme/app_motion.dart` (`AppMotion`): Motor presets `press` (`CupertinoMotion.snappy()`) and `count` (`CurvedMotion(moderate, enter)`); reveal timings `revealIn` (= `moderate`) and `stagger` (60 ms, a literal that is not on the `AppDuration` scale); and reduced-motion resolvers `resolve` (→ `NoMotion`), `duration` (→ zero), `fade` (→ `AppDuration.micro`, never zero), `offset` (→ `Offset.zero`) and `curve` (→ `AppCurve.enter`).
- **Reduced motion.** `context.reduceMotion` (`lib/shared/extensions/context_x.dart:21`) reads `MediaQuery.disableAnimationsOf`. Its doc asks call sites to go through `AppMotion`'s resolvers instead of reading it directly; the widgets below mostly read it directly.
- **Shared motion widgets and how each handles reduced motion:**
  - `AppReveal` (`lib/shared/widgets/app_reveal/app_reveal.dart`): a one-shot fade plus a small rise on mount (`fadeIn` over `AppMotion.revealIn` with `AppCurve.enter`, `slideY` from 0.06), with an optional `delay`. **`AppReveal.list` is already a staggered list entrance**: it lays its children out in a `Column`, each lagging the previous by `interval` (default `AppMotion.stagger`). It is for finite content only; its doc warns against `ListView.builder` rows, which replay the effect when recycled. Reduced motion: returns the child, or the same `Column`, without animation.
  - `AppPressable` (`lib/shared/widgets/app_pressable/app_pressable.dart`): a Motor spring press-scale (`AppMotion.press`) driven by the child's own `WidgetState.pressed` through a `WidgetStatesController`; `AppPressable.ink` builds the `InkWell` and the long-press haptic. Three intensities (0.98, 0.96, 0.92) are local constants, not tokens. Reduced motion: no scale at all. `AppButton`, `AppCard`, `AppIconButton`, `AppAvatar` and the date and time pickers use it.
  - `AppContentTransition` (`lib/shared/widgets/feedback/app_content_transition.dart`): an `AnimatedSwitcher` tuned as a sequential fade-through (the incoming child holds for 37.5% of `AppDuration.slow`), typically skeleton → content. Size changes snap. Reduced motion: both fades shrink to `AppDuration.micro` through `AppMotion.fade`, and the hold interval is dropped. `AppAsyncView` (`lib/shared/widgets/lists/app_async_view.dart:107`) wraps every state in it, so the Items list, detail and form screens already use it indirectly.
  - `AppDialogMotion` (`lib/shared/widgets/overlays/app_dialog_motion.dart`): not a widget but a const `AnimationStyle` (`moderate`/`enter` in, `fast`/`exit` out) passed to `showDialog`. `AppDialogLayout` (`lib/shared/widgets/overlays/app_dialog.dart:52-64`) adds a `ScaleTransition` from 0.94 on the route's animation. **Neither reads reduced motion**, and the 0.94 is a literal, although it equals `AppScale.pushedBack`.
- **Other motion outside those files:**
  - The shell tab fade (`lib/app/shell/shell_branch_container.dart`, a plain `AnimationController`) jumps under reduced motion.
  - `AppScaffold`'s push-back (`_PushBack`, Motor `count`) is skipped under reduced motion; its scroll-to-top button (`_ScrollToTop`, `AnimatedScale` plus `AnimatedOpacity` over `AppDuration.normal`) does not check it.
  - `LoadingOverlay` resolves `AppMotion.count` through `AppMotion.resolve`. `AppOfflineBanner` drops its `AnimatedSize` under reduced motion.
  - Lottie is used only by `lib/app/screens/splash_screen.dart` (an optional intro outside the default navigation), which does not check reduced motion.
- **Already covered by a recipe, not a widget:** a count-up number. `docs/motion.md` shows `SingleMotionBuilder` with `AppMotion.resolve(context, AppMotion.count)`, and says a sample animated-counter widget was removed on purpose. Expand/collapse has no shared widget; only `AppOfflineBanner` uses `AnimatedSize`. There is no `Hero` anywhere (the only `heroTag`s are on FABs), no shake, pulse, pop, flip or animated check.
- **Docs.** A motion guide already exists: `docs/motion.md` (23 lines: engines, presets, `AppReveal`, `AppPressable`, `AppContentTransition` and the counter recipe). `docs/ui-conventions.md` links to it.
- **Catalog and tests.** `lib/catalog/stories/motion/` holds stories for `AppReveal`, `AppPressable` and `AppContentTransition`. The "Motion engine" showcase (`lib/catalog/catalog_showcases.dart`, `lib/catalog/motion_example.dart`) demonstrates a spring-sized element and a replayable reveal. The catalog root already has a reduced-motion control (sub-project 8). Behavior tests exist for each widget under `test/shared/widgets/` (`app_reveal_test.dart`, `app_pressable_test.dart`, `app_content_transition_test.dart`, each with a `disableAnimations` case), plus `test/shared/theme/app_motion_test.dart` and `test/catalog/motion_example_test.dart`.
- **Design-token guard.** `tool/check_design_tokens.dart` flags only a `Duration(...)` literal passed to a parameter named `duration`, `reverseDuration`, `transitionDuration` or `reverseTransitionDuration`, and checks it against the `AppDuration` scale. It does not look at curves (`Curves.*`), scales, offsets, `.animate(delay:/interval:)` or Motor motions.
- **Feature screens.** Nothing under `lib/features` (Items, auth and the rest) builds motion directly: no `AppReveal`, `AnimatedSwitcher`, `AnimationController`, `Animated*` widget, `.animate()` or `SingleMotionBuilder`. Their only motion comes from inside shared widgets (`AppAsyncView`, `AppButton`, `AppCard` and the like). Only the catalog uses `AppReveal`.

**Candidate motions (the brainstorm decides which become shared widgets, which stay documented patterns or catalog examples, and which are cut):**

- Staggered list entrance. It exists as `AppReveal.list` for finite content; the open part is lazily built lists.
- Shake, for example a wrong PIN or failed validation.
- Pulse or attention, for example a badge or an unread dot.
- Bounce or pop, for example favorite, like or add to cart.
- Flip, for example a card flip.
- Jump or hop.
- Count-up number. A recipe exists in `docs/motion.md`; the open part is whether it becomes a widget.
- Animated switch: a cross-fade or scale between two children, such as icon swaps. `AppContentTransition` is a fade-through tuned for skeleton → content and may or may not fit.
- Expand and collapse (size).
- Shared-element (`Hero`) transition between list and detail.
- Success or error confirmation, for example an animated check (drawn, or Lottie).
- Others the brainstorm finds common in production apps, each with a note on how often real apps use it: wobble, confetti, parallax, shimmer (`skeleton.dart` and `AppSkeletonizerScope` already cover loading shimmer), swipe-to-dismiss feedback, and pull-to-refresh motion.

**Options to brainstorm (no decision made):**

- **A. One shared widget per motion** (`AppShake`, `AppPulse`, ...), in the style of `AppReveal`.
- **B. One effect family or extension over `flutter_animate`,** for example `AppMotionEffect` presets.
- **C. Documented recipes and catalog examples only,** with no new shared API.
- **D. A mix:** shared widgets for the most common motions, recipes for the rest.

**Open design questions:**

- **Tokens:** every motion takes its timing and curves from `AppMotion`, `AppDuration`, `AppCurve` and `AppScale`. Does the motion need new tokens (shake distance, pulse scale, press-scale intensities, `stagger` on the scale)? Should `tool/check_design_tokens.dart` also cover curves, scales or other parameters?
- **Engine:** which engine each motion uses. `AppMotion`'s doc today gives response motion to Motor, one-shot reveals to `flutter_animate`, and route-bound transitions to native controllers.
- **Triggering:** how a one-shot motion such as shake or pop is fired again on demand (a controller, a changing key or value, or a trigger counter).
- **Reduced motion:** what each motion does when animations are disabled (nothing, an instant end state, or a non-motion cue). Should the gaps found above (`AppDialogMotion`/`AppDialogLayout`, `_ScrollToTop`, the splash Lottie) be closed here?
- **Accessibility:** no flashing beyond safe limits (no more than three flashes a second); meaning is never carried by motion alone (a shake also shows the error text, a pulse also has a semantics label).
- **Performance:** repaint boundaries, cost inside long and lazily built lists, and how tests drive motions (`pump` durations, `fake_async`, settling infinite pulses).
- **Catalog:** a story per new widget is already required by `test/catalog/story_coverage_test.dart` (sub-project 8). Do recipe-only motions get a showcase like "Motion engine", or nothing?
- **Worked example:** should an existing screen use a motion as the example, for example the Items list or detail (`Hero`, stagger) or the auth forms (shake on failed sign-in)?
- **Overlap with existing widgets:** does `AppContentTransition` become one preset of a general animated switch, or stay separate?

**Done when (to be firmed up in the spec):** the chosen motions exist as shared widgets or recipes; each uses the motion tokens, respects reduced motion, and has a behavior test and a catalog story or showcase; `docs/motion.md` (and `docs/ui-conventions.md` where it applies) says when to use which.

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
| 2 | Test and CI hardening | Done (PR #9 merged 2026-12-07; all eight PR checks green, emulator job included) | [spec](specs/2026-12-07-test-and-ci-hardening-design.md) | [plan](plans/2026-12-07-test-and-ci-hardening.md) | 2026-12-07 |
| 3 | App gates | Done (PR #13 merged 2026-12-08; all eight PR checks green) | [spec](specs/2026-12-08-app-gates-design.md) | [plan](plans/2026-12-08-app-gates.md) | 2026-12-08 |
| 4 | Closing deferred gaps | Done (PR #14 merged 2026-12-08) | [spec](specs/2026-12-08-deferred-gaps-design.md) | [plan](plans/2026-12-08-deferred-gaps.md) | 2026-12-08 |
| 5 | Opt-in product services | Done (PR #15 merged 2026-12-08) | [spec](specs/2026-12-08-product-services-design.md) | [plan](plans/2026-12-08-product-services.md) | 2026-12-08 |
| 6 | Opt-in security | Done (PR #16) | [spec](specs/2026-12-08-opt-in-security-design.md) | [plan](plans/2026-12-08-opt-in-security.md) | 2026-12-08 |
| 7 | Debug drawer | Done (PR #17) | [spec](specs/2026-12-09-debug-drawer-design.md) | [plan](plans/2026-12-09-debug-drawer.md) | 2026-12-09 |
| 8 | Component stories and catalog generation | Done (PR #12 merged 2026-12-08; all eight PR checks green) | [spec](specs/2026-12-07-component-stories-design.md) | [plan](plans/2026-12-07-component-stories.md) | 2026-12-08 |
| 9 | Common motion library | Done (PR #18) | [spec](specs/2026-12-09-motion-library-design.md) | [plan](plans/2026-12-09-motion-library.md) | 2026-12-09 |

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
- **Sub-project 2 (2026-12-07, PR #9 merged):**
  - **Goldens.** Pixel goldens carry the `golden` tag (`dart_test.yaml`), skip with `goldenSkipReason` everywhere but Linux, and compare with `goldenTolerance` 0.005. Linux CI is the only reference; regenerate with the `update-goldens` workflow (run it by hand, or add the `update-goldens` label to a PR) and review the unpacked PNGs with `git diff`. `test/tool/golden_gate_test.dart` enforces that every `matchesGoldenFile(` sits in a `*_golden_test.dart` file that is tagged and skips off Linux. All shared-widget goldens were re-rendered on Linux.
  - **Screen goldens.** `pumpScreenGolden` (`test/goldens/golden_harness.dart`) and `screenCases` × `ScreenVariant` (`light`, `dark`, `text2x`, `ms`, `zh`; `test/goldens/screens/screen_cases.dart`): 8 screens, 40 PNGs. A smoke test in `screen_cases_test.dart` runs on every OS and asserts each variant's brightness, locale and text scale.
  - **For sub-project 8.** If stories drive goldens, reuse `pumpScreenGolden` or the same harness, the `golden` tag, `goldenSkipReason`, the `*_golden_test.dart` naming, and the `update-goldens` workflow. Nothing guards against orphan golden PNGs after a case is renamed; consider one next to the catalog guard.
  - **CI.** New jobs: `commits` (`tool/check_commits.dart` in strict mode; it rejects `fixup!`, `squash!` and `amend!`, still accepts `Merge ` headers) and `integration` (all five `integration_test` flows, `--flavor dev`, on every PR and push to `main`). The emulator is API 35 `google_apis` x86_64 with `AVD_PROFILE: pixel_6`; without a profile it boots 320×640 and the post-save SnackBar covers the next tap. The job took about 7 minutes on a cold AVD cache. The AVD cache is saved only on a green run, and the job shares its Gradle cache key with `android`.
  - **Hooks.** `pre-push` runs `flutter test --no-pub` only when pushed commits change code (`isCodePath`, now including `pubspec.lock`, `dart_test.yaml`, `build.yaml` and `assets/`); bypass with `--no-verify` or `BEDROCK_SKIP_HOOKS=1`. It pipes stdio, because `inheritStdio` made `flutter.bat` exit 255 on Windows.
  - **Deferred.** Running Build iOS on pushes to `main` (macOS minutes are free now that the repo is public). Flows are not robust to small screens. Minor tool and workflow items from the review: the golden guard uses substring checks; `update-goldens` has no concurrency group; a missing `flutter` gives the pre-push hook a stack trace instead of a hint; `--no-renames` has no test.
- **Sub-project 8 (2026-12-08, PR #12 merged):**
  - **For sub-projects 3-7.** Every public widget in `lib/shared/widgets` needs a catalog story, a `covers` entry in a related story, or a reasoned exemption in `test/catalog/story_exemptions.dart`; `test/catalog/story_coverage_test.dart` fails otherwise. `dart run tool/generate.dart component <name> [--family <family>]` writes the widget, its story (registered above `// bedrock:anchor catalog-stories` in `lib/catalog/stories/story_registry.dart`) and a starter test. A hand-written widget needs its story file plus a registry entry. Feature compositions (force-update screen, version line, privacy overlay) stay in features and need no story.
  - **Stories.** One file per widget in `lib/catalog/stories/<family>/`, a list of named `StoryState`s; interactive states use a `StatefulBuilder`. Labels are English literals; sample content reuses ARB keys (no catalog ARB keys added). `show*` launchers with no widget of their own are a named state in the closest story. Motion and API demos stay as showcases (`lib/catalog/catalog_showcases.dart`).
  - **Tests.** Every story state is smoke-tested on every OS in light, dark and 2x text (`test/catalog/story_smoke_test.dart`), and so are the showcases. A state opts into a Linux golden with `golden: true` (it must settle and need no providers); 5 do. Stale story goldens and golden file-name clashes fail `test/catalog/story_registry_test.dart`.
  - **Fixed along the way.** The smoke test found two large-text overflows in shared widgets: `AppNavigationDrawer` labels (now ellipsize) and `AppBuildErrorView` in short slots (now scrolls, still shrink-wraps when unbounded).
  - **Follow-ups.** ~~`AppStateView` overflows very short slots~~ (fixed in sub-project 3). Interactive story states reset when scrolled off-screen. ~~The integration flow "optional demo auth" failed once on CI right after Sign out (`integration_test/bedrock_test.dart:177`, no "Sign in" yet) and passed on re-run: a timing flake to harden.~~ (Hardened in sub-project 7, PR #17: the flow waits with `settleOn` for "Sign in" after Sign out, which finishes off-frame.)
- **Sub-project 3 (2026-12-08, PR #13 merged):**
  - **What exists.** `lib/features/app_gate/`: `GET /app/version-policy?platform=android|ios` (public; `minimumVersion`, `recommendedVersion`, `maintenance`, optional `storeUrl`) behind `VersionPolicyRepository`; `appGateProvider` applies the stored last-known policy at once and checks in the background (resume re-checks, 5-minute throttle while usable, always while blocked); `AppGate` sits in `MaterialApp.router`'s builder above the router, covers it for force update and maintenance (router offstage, state kept) and claims Android back after the first frame through a `ChildBackButtonDispatcher` of `GoRouter.backButtonDispatcher` (the spec's `PopScope` cannot work above the router). Guide: `docs/app-gates.md`.
  - **Config.** `ENABLE_APP_GATES` (default true; the only capability that defaults on), `STORE_URL_ANDROID` / `STORE_URL_IOS` fallbacks (https, market:, itms-apps: only). `AppInfo` (`package_info_plus` 10.2.2) is registered by `configureDependencies` and exposed as `appInfoProvider`; Settings always shows the version line.
  - **Demo.** `MockBackend.gateScenario` (`GateScenario`), Settings "Dev: simulate app gate" and "Dev: reset demo" on blocking screens (mock only). The emulator flow "app gates" covers maintenance, reset and the update prompt.
  - **For sub-project 4.** A push tap that arrives while a gate blocks is routed underneath: the router is mounted offstage, so the target page is there when the gate opens.
  - **For sub-project 5.** Remote config can implement `VersionPolicyRepository` and override `versionPolicyRepositoryProvider`; no other change needed.
  - **For sub-project 7.** The debug drawer can surface the current gate state and the demo scenario.
  - **Closed.** The sub-project 8 follow-up "`AppStateView` overflows very short slots" is fixed (it scrolls). `AppErrorView` shows localized maintenance text for a 503.
  - **Deferred (minor).** Logging through `ref` after the controller is disposed mid-check can throw at teardown; a superseded check's store write can land after a newer one's (in-memory state stays right, the next check rewrites the store); the store link opening a real listing is untested (placeholders in dev/staging).
- **Sub-project 4 (2026-12-08, PR #14):**
  - **What exists.** Notification taps: `PushTapRouter` (`lib/app/router/push_tap_router.dart`) listens to a `PushTapSource`, maps `deepLink` through `pushTapLocation` and the route policy, and handles warm and cold-start taps; `App` starts push after its first frame (before this, push never started). Reachability: `ReachabilityConnectivityService` (`lib/core/network/connectivity/`) probes `API_BASE_URL` + `HEALTH_CHECK_PATH` with backoff; `ReachabilityInterceptor` is first in the Dio chain. Config: `ENABLE_REACHABILITY_CHECK` (default true), `HEALTH_CHECK_PATH` (default `/`). Guides: `docs/deep-links.md#notification-taps`, `docs/error-handling-and-logging.md#offline`.
  - **Deviations from the spec.** (1) The spec's `reportFailure()` is named `checkNow()`: the interceptor calls it on a connection failure and the Settings switch calls it so the banner reacts at once. (2) `ReachabilityInterceptor` also reports success for an error that carries a response (404/500 is a reply). (3) The service subscribes to the interface stream lazily, so construction in `configureDependencies` touches no platform channel. (4) `PushTapSource` also carries `init()`, so `App` starts push through the interface. (5) `PushTap` moved to `push_tap_source.dart` (no Firebase import). (6) `PushTapRouter` waits for the router's first parsed route before opening a cold-start tap; until then it holds one location (latest wins). (7) `pumpRouter`'s `location` is nullable (`null` = stay on the initial location). (8) The Settings switch is labelled "Dev: simulate unreachable backend". (9) The Settings goldens did not change (the switch needs a `MockDioAdapter` and reachability on, which the golden harness lacks).
  - **Extra behaviour.** The service drops a probe result older than the latest interface change or `reportSuccess` (epoch guard), starts a fresh probe when the interface returns instead of joining one begun before the drop, and does not probe on an interface change while the app is paused (resume probes). `HttpReachabilityProbe.close()` never closes an adapter it was given (the main Dio owns a shared adapter). The Settings switch calls `checkNow()`, and Reset demo also clears it. The integration suite has seven flows, one for the offline banner.
  - **For sub-project 5.** Analytics can log ignored push taps and reachability changes; remote config can override `HEALTH_CHECK_PATH`-style settings only through `Env` today.
  - **For sub-project 7.** The debug drawer can show reachability (interface up, last probe result, backoff step) and fire a test notification tap through `PushTapSource`.
  - **For sub-project 6 (closed in sub-project 6).** In remote mode the reachability probe uses its own default adapter; when certificate pinning or a proxy is added to the main Dio's adapter, give the probe the same setup. Closed: the probe is pinned through `HttpOverrides.global`.
  - **Deferred.** Real push delivery is untested (no Firebase files in any flavor); no route fallback from entity ids; absolute URLs in `deepLink` are refused by design. With an empty or unreachable `API_BASE_URL` (the prod template ships it empty) the probe always fails, so the banner shows offline and retries are skipped until a real URL is set.
  - **Follow-up (shared widget).** `AppSwitch`'s label is not part of its touch target; only the switch toggles.
- **Sub-project 5 (2026-12-08, PR #15):**
  - **What exists.** `lib/core/analytics` (`AnalyticsService`, `AnalyticsScrubber`, `DebugAnalyticsSink`, `AnalyticsUserBinding`), `lib/app/router/screen_view_tracker.dart`, `lib/core/remote_config` (`ConfigKey`, `CachedRemoteConfig`, `ref.watchConfig`), `lib/core/review` (`ReviewPolicy`, `PolicyReviewPrompter`), `lib/core/store/store_launcher.dart` (moved from app gates), and `lib/app/composition/product_services.dart` (`buildAnalyticsSinks`, `buildRemoteConfigSource`, `registerProductServices`, called by bootstrap and the integration `launch`). Guide: `docs/product-services.md`.
  - **Config.** `ENABLE_ANALYTICS`, `ENABLE_REMOTE_CONFIG`, `ENABLE_IN_APP_REVIEW` (default off; `.env.dev` on), `ANALYTICS_CONSENT_DEFAULT`, `REMOTE_CONFIG_REFRESH_MINUTES`, `REVIEW_MIN_DAYS`, `REVIEW_MIN_EVENTS`, `REVIEW_COOLDOWN_DAYS`. `KeyValueStore` gained `getInt`/`setInt`.
  - **Deviations from the spec.** (1) No assert in `ConfigKey`'s const constructor; `ConfigKey.isValidName` plus a test. (2) Typed reads go through `ConfigKey.cast`. (3) `watchConfig` is on `WidgetRef` only. (4) Each service has `isEnabled`. (5) `start()` always fetches; `onResume()` follows the interval. (6) Screen views de-duplicate by path without the query. (7) The user binding keeps the last id while signed in without a loaded user. (8) `appStoreUrlProvider` lives in core; the gates' `fallbackStoreUrlProvider` delegates to it. (9) The integration `launch` clears the product-service preferences. (10) `setConsent` re-sends the current user id (null included) on every grant. (11) Each sink is told the starting consent once at startup (on or off), and the Firebase guide sets native collection and automatic screen reporting off, so nothing is collected before consent.
  - **For sub-project 6.** Nothing in these services touches the network except the remote-config source; a pinned Dio adapter covers the mock source automatically (it uses `BaseApi`). A real SDK source (Firebase) does its own networking.
  - **For sub-project 7.** The debug drawer can add a recording `AnalyticsSink` (in `buildAnalyticsSinks`, dev/staging only) to show recent events, list `RemoteConfig` values by key, and show the review state (`PrefKeys.review*`).
  - **Deferred.** No real analytics or remote-config backend is exercised; the review prompt is untested on a device (needs the Play internal track or an iOS device).
- **Sub-project 6 (2026-12-08, PR #16):**
  - **What exists.** `lib/core/security/privacy_screen/` (mode, channel, `PrivacyOverlay`, `privacyScreenModeProvider`), `lib/core/security/pinning/` (`PinningHttpOverrides`, SPKI hashing, pin parsing and expiry), `lib/app/composition/security_composition.dart` (`enablePrivacyScreen`, `installCertificatePinning`, called by bootstrap and the integration launch), the `PrivacyOverlay` wrapper in `lib/app/app.dart`, the channel code in `MainActivity.kt` and `AppDelegate.swift`, and `CertificatePinningException` with its checks (error mapper, retry, reachability, session refresh). Config: `ENABLE_PRIVACY_SCREEN` (on in `.env.dev`), `ENABLE_CERT_PINNING` (off everywhere), `CERT_PINS`, `CERT_PINS_EXPIRE`. Guide: `docs/security.md`. TLS tests use `test/fixtures/tls` and `TlsTestServer`.
  - **Deviations from the spec.** (1) `docs/security.md` already existed; it is extended, not created. (2) iOS hooks in through `AppDelegate` and scene notifications instead of `SceneDelegate` overrides (no `project.pbxproj` edit). (3) The overlay golden became a colour assertion. (4) The pinning spike ran before planning and passed; the override builds its client with `super.createHttpClient`. (5) Task 3's `onMismatch` callback could mask the mismatch if it threw (fixed in the final-review wave: it is now swallowed). Also fixed there: pins must be canonical base64, hosts must be bare names, pinned clients ignore proxies, and a remote `http` API URL is rejected with pinning on. Anything the execution ledger records is appended by the controller.
  - **For sub-project 7.** The debug drawer can show the privacy mode from `privacyScreenModeProvider` and the pinning status, and list recent pin mismatches from the log.
  - **Deferred.** Real pins against a production host are untested; the iOS cover is compiled by CI but never seen on a device; the Android 24-32 overlay is best effort; native SDK and WebView traffic is not pinned; the Android live tile (Home to Recents is blank, but opening Overview straight from the app can show the live window in its card; owner question: keep native mode as is, or also show the Flutter cover on inactive in native mode on Android, which hides the live tile but covers the app behind system dialogs and the notification shade); the notification-action isolate is not pinned (install PinningHttpOverrides from persisted pins, or refuse while pinning is on); the iOS cover map is not cleared on scene disconnect.
- **Sub-project 7 (2026-12-09, PR #17):**
  - **What exists.** `lib/debug/` (English-only, exempt from the localization rule): a floating draggable bug button (`debugDrawerButtonKey`; position in `flutter_bedrock.debug.button_position`) and a drawer with Environment, Logs, Session, Services and Actions tabs, mounted above the app gate and inside the privacy cover. The mock controls moved from Settings to the Actions tab; "Dev: reset demo" stays on the blocking gate screens. `docs/debug-drawer.md` is the reference.
  - **API mode.** `REMOTE_API_BASE_URL` (empty in `.env.dev`, `.env.staging`, `.env.example`; never in `.env.prod`); validated like startup, refused while `ENABLE_AUTH=true` with demo auth; switching signs out and clears prefs, secure storage and the database; applies on the next launch; an invalid stored override is deleted at launch and logged.
  - **Exclusion.** `const debugToolsAvailable = appFlavor != 'prod'`, `App` refuses to mount the drawer for a prod or missing `Env`, a `check_architecture` rule (only `lib/app/app.dart`, `lib/bootstrap.dart`, `lib/app/composition/` import `lib/debug`), and `tool/check_debug_exclusion.dart <file> --expect absent|present` (raw byte scan for the marker in `lib/debug/debug_tools.dart`). CI: PR builds an arm64 prod APK and checks staging `present` and prod `absent`; `main` checks the prod APK `absent`; iOS checks `App.framework/App` `absent`. Spike: `libapp.so` is stored uncompressed in the APK.
  - **Deviations from the spec.** (1) The clear-app-data action reuses `appDatabaseProvider` for the database instead of a new handle. (2) The Environment banner needs one action, so it carries a disabled "Restart required" text button (a status chip, not a control). (3) The drawer's close button has its own widget key for tests. (4) Core services gained read-only getters for the drawer. (5) Nine `settingsDev*` ARB keys were removed. (6) The emulator suite is now nine flows; the gate, offline-banner and remote-config flows drive the drawer. (7) The button's default is the start edge at 70% of the safe height (never over a bottom-end FAB or gate action), it is a regular-size FAB, and the icon is `AppIcons.debug`. (8) The Remote option stays selectable: a hint names the missing `REMOTE_API_BASE_URL` and choosing it shows the refusal. (9) A switch wipes preferences, secure storage and the database (`clearAppData`). (10) The integration `launch` registers the debug recorders and clears the debug prefs keys (no override, pinning off). (11) The next-launch mode is the stored override, else the env file's mode, not the running mode.
  - **Gotcha.** After an emulator `integration_test` run, release builds with `--no-pub` fail on `GeneratedPluginRegistrant` (`integration_test`); build without `--no-pub`.
  - **Deferred.** The Android live tile (opening Overview straight from the app) is untouched. Remote mode is untested against a real backend. The iOS drawer has never been seen on a device.
- **Sub-project 9 (2026-12-09, PR #18):**
  - **What exists.** `lib/shared/widgets/motion/`: `AppShake`, `AppPop` (both replay when `trigger` changes, via the `TriggeredMotion` mixin), `AppPulse` (`active`, `repeats`), `AppCountUp`, `AppSwap`, `AppExpand` and `AppTextHero`, each with a story under `lib/catalog/stories/motion/`. Tokens: `AppScale` (press, pop, pulse, swapIn, dialogIn), `AppDuration.stagger`, `AppMotion.shakeDistance`. A "Motion recipes" showcase (`lib/catalog/motion_recipes.dart`) holds the flip card and drawn success check. `docs/motion.md` is the guide.
  - **Guard.** `tool/check_design_tokens.dart` rejects `Curves.` outside `lib/shared/theme/` and `flutter_animate` imports outside `lib/shared/` and `lib/bootstrap.dart` (rules in `docs/rules/styling.md`).
  - **Worked examples.** The login form shakes on a failed sign-in. The Items name flies from the list (shell branch) to the detail screen (root navigator) as a hero; a test covers the flight.
  - **Reduced-motion gaps closed.** `AppDialogMotion.of(context)` replaces `AppDialogMotion.style` (and dialog scale is skipped), the scroll-to-top button and the splash Lottie honour reduced motion, `AppPressable`'s scales and `AppMotion.stagger` moved to tokens.
  - **Deviations from the spec.** (1) `AppTextHero` and `AppListTile.titleHeroTag` exist as a shared widget and parameter (the spec said a recipe with no shared API): a text hero needs a style-blending shuttle and `AppListTile`'s title is a `String`. (2) `AppExpand` uses `ClipRect` + `Align(heightFactor)` instead of `SizeTransition` (same mechanism, RTL-aware alignment). (3) The login test checks that a validation failure does not shake, not that a success does not (success navigates through GoRouter, which the harness lacks). (4) The Items `extra` name seed is unconditional: `itemProvider` is a stream, so the first frame is always loading. (5) `AppCountUp` renders the final value directly under reduced motion instead of `NoMotion` (a held start value on mount failed the test). (6) `AppTextHero` has an optional `maxLines`; the detail heading instead sits in a scroll view capped at 30% of the screen height, so a long name stays fully readable and large text cannot hide Edit and Delete. (7) `AppTextHero`'s flight shuttle has no transparent `Material` (spec §5): it supplies a complete `DefaultTextStyle`, which is all the text needs in flight.
  - **Gotcha.** Under the shared `pumpApp`/`pumpRouter` helpers an ambient ticker keeps `tester.hasRunningAnimations` true; assert the motion's own state (docs/motion.md, Testing motion).
  - **Deferred (minor).** `AppPulse` does not resume if reduced motion turns off while `active` stays true; `AppSwap`'s interrupted outgoing child snaps to scale 1; the hero flight uses the framework's default curve, not an `AppCurve` token; only `AppExpand` has a test for reduced motion turning on mid-play (`AppShake`, `AppPop` and `AppPulse` handle it untested; `AppSwap` finishes its short fade by design).
- **Carried over from the React gap roadmap (still deferred, not scheduled here):** `ReadCache.watch` error sanitizing (Ruling 8); a template test for the generated form's save-failure path (Ruling 9); a large-text and reduced-motion device pass on generated `--local` screens; offline writes and an outbox; a detail screen and per-user partitions for generated features; retrofitting a database mode onto an existing feature; proactive token refresh; network breadcrumbs for crash transports; guarding `go()` with `GoRoute.onExit`.
