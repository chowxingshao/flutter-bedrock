# Flutter Bedrock: React Bedrock gap roadmap

Created 2026-12-01. Status: **sub-projects 1-7 done and merged (sub-project 5, token refresh, came from "Optional / later"; PR #7, generator database modes, merged 2026-12-07); no further sub-project is scoped yet (candidates: "Optional / later").**

**Superseded on 2026-12-07 by the [production-readiness roadmap](2026-12-07-production-readiness-roadmap.md), which absorbs the "Optional / later" candidates. Keep this file for history and its carry-forward notes.**

This is the continuity document. Each sub-project below gets its own brainstorm → spec → plan → implementation cycle. When one finishes, update the [Status log](#status-log) and the "Carry-forward" notes before starting the next, so the next session has context without re-auditing.

## How to resume

1. Read this file, then `CLAUDE.md`, `docs/react-bedrock-parity.md` and the Status log.
2. Pick the first sub-project not marked Done. Run the brainstorming skill for it only; do not mix sub-projects.
3. Specs go to `docs/superpowers/specs/YYYY-MM-DD-<topic>-design.md`, plans to `docs/superpowers/plans/`.
4. Before finishing a sub-project, follow the repo rules in "Constraints every sub-project must respect" and fill in its Status log entry.

## Why this exists

The owner built Flutter Bedrock with less Flutter knowledge, then built React Bedrock (`C:\Users\user\Desktop\JackyProject\Frontend-Template\react-bedrock`) with stronger knowledge. React Bedrock is the reference for how good a starter template should feel. Goal: find what React Bedrock has that Flutter Bedrock lacks, and close the gaps that make sense on mobile.

`docs/react-bedrock-parity.md` records an earlier parity pass (architecture, theme, mocks, OpenAPI, CI). This roadmap covers what that pass did not.

## Already at parity (do not redo)

| React Bedrock | Flutter Bedrock equivalent |
| --- | --- |
| Storybook | Native component catalog (`lib/catalog`, `lib/main_catalog.dart`) |
| MSW mocks | `lib/demo/mock_dio_adapter.dart`, `mock_backend.dart` |
| Orval/OpenAPI | `packages/bedrock_api`, `tool/api_codegen.dart` with CI drift check |
| axe/Playwright a11y | `test/shared/widgets/accessibility_test.dart`, `integration_test/` |
| `<Can>` / permissions | `lib/shared/widgets/role_gate.dart` |
| Return-to after login | `?from=` in `lib/app/router/route_policy.dart` |
| Env validation | `lib/core/config/env.dart`; production rejects mocks |
| Feature flags | `lib/core/config/app_capabilities.dart` |
| i18n | gen-l10n; en/ms/zh; `test/l10n_test.dart` |
| Architecture lint | `tool/check_architecture.dart` |
| Project rename | `tool/setup_project.dart` |
| CI, Dependabot, PR template, release | `.github/` |
| Header redaction | `lib/core/network/interceptors/logging_interceptor.dart` |

## Sub-projects

Order matters: 1 before 2-4 because later work should be scaffolded by a working generator and protected by guards. 2, 3 and 4 are independent of each other and can be reordered.

### 1. Trustworthy foundations (do first)

Fix things that claim to work but don't.

**Findings (evidence from the 2026-12-01 audit):**

- **Feature generator output violates the repo's own guard (VERIFIED 2026-12-01 in a throwaway worktree).** `dart run tool/generate.dart feature notes note` produces files that `flutter analyze` accepts, but `flutter test test/tool/shared_widget_usage_test.dart` then fails: `notes_screen.dart: use AppListTile instead of ListTile` and `use AppLoadingIndicator / AppProgressIndicator instead of CircularProgressIndicator`. So a freshly generated feature turns the test suite red. (An earlier draft of this roadmap wrongly said the output did not compile; it does, and `notes_controller.dart` is generated. The source in `tool/generate.dart` is compressed onto long lines but `dart format` fixes the output.) `test/tool/generate_test.dart` only asserts file names, never analyzes or tests the output, and CI never runs a generator.
- The generated feature is a thin sample, not a pattern: `FutureProvider` list only, screen takes `title`/`errorLabel`/`emptyLabel` as constructor strings that nothing supplies, `Text` for error/empty states instead of `AppErrorView`/`AppEmptyState`, no route, no l10n keys, no mock/API wiring, no create/edit. The component generator emits a raw `Card` instead of `AppCard`.
- The generator doesn't wire the route, navigation entry, l10n keys or mock data. React's `pnpm gen feature` does all of that, and React CI runs every generator then lint, typecheck, test and build (`react-bedrock/.github/workflows/ci.yml`, job `generators`).
- **Unenforced rules.** `.github/pull_request_template.md` says "Theme tokens only, no magic numbers, no hard-coded colors" and says CI enforces ticked items, but no guard checks it. Raw `SizedBox(height: 16/24/8)` appears in `lib/features/auth/presentation/screens/login_screen.dart`, `items_screen.dart`, `item_detail_screen.dart` even though `lib/shared/theme/resources/app_spacing.dart` exists. React equivalent: `src/test/design-tokens.guard.test.ts`.

**Scope candidates:** rewrite the feature generator to output a compiling, rule-abiding, formatted feature (ideally modeled on the Items feature); add a CI job that runs each generator then analyze and test (mirror React's `generators` job); add a token guard for magic spacing/radius numbers and raw colors outside `lib/shared/theme`; fix existing violations or allow-list them explicitly; decide whether to also add `page`, `hook`-like and `provider` generators (React has feature/page/component/hook/store).

**Decisions made with the owner (2026-12-01):**
- Feature generator emits a **wired list slice**: domain, Result repository, async list controller, screen from shared widgets only, route, l10n keys in en/ms/zh, tests. No create/edit forms.
- Wiring uses **anchor comments plus auto-insert** for routes; ARB keys are inserted into all three files. Bottom-nav tabs stay manual (the generator prints the snippet).
- Token guard is **strict with a `// token-ok: <reason>` escape hatch**; existing violations are fixed, not allow-listed.
- Generator set stays **feature + component**; no `page` generator.
- Templates move to real template files under `tool/templates/` (not Dart strings, not copy-and-rename of Items).

Design detail lives in the [spec](specs/2026-12-01-trustworthy-foundations-design.md). Added during review: ARB key-parity test, stale reference cleanup (unused route constants, `_template` comments, four unused ARB keys), seeded sample data, and only two generated l10n keys (`AppAsyncView` already renders a localized error).

**Done when:** generated features pass `flutter analyze --fatal-infos` and `flutter test` (including `shared_widget_usage_test`) in CI; the token guard runs in CI and the tree is clean under it.

**Measured baseline for the token guard (2026-12-01, outside `lib/shared/theme`):** about 24 numeric `SizedBox`/`EdgeInsets` literals found by a single-line grep (12 in `features/items`, 4 in `features/auth`, 2 in `app/screens`, 6 in `catalog/`; multi-line calls may add a few). `lib/shared/widgets` has none. Raw colors are essentially clean: after discounting `AppColors.*` tokens (an earlier "52" count wrongly included them), the only raw uses besides `Colors.transparent` are `Colors.black` (scrim, `app_scaffold.dart:370`) and `Color(0x00000000)` (`app_modal_blur.dart:29`). The real violation class is magic spacing, not color. Tokens: `AppSpacing` `xs 4, sm 8, md 16, lg 24, xl 32, xxl 48`; `AppRadius` `sm 4, md 12, lg 16, xl 32, pill 999`. `AppSpacing` has `xs 4, sm 8, md 16, lg 24, xl 32, xxl 48`.

### 2. Resilience

**Findings:**
- No `ErrorWidget.builder` (grep of `lib` finds none): a release build shows a grey box on a build error. `lib/bootstrap.dart` already installs `FlutterError.onError`, `PlatformDispatcher.onError` and a guarded zone, so the logging side exists.
- No crash-reporting slot. `lib/core/logging/app_logger.dart` uses Talker with no pluggable transport. React has `src/core/logger/transports/` with Sentry, opt-in. `docs/react-bedrock-parity.md` already says "external transport opt-in" but none exists.
- Network logging is already conservative: `logging_interceptor.dart` hides `Authorization`/`Cookie`/`Set-Cookie`/`X-Api-Key` and does not log request, response or error bodies at all. The real gap is elsewhere: nothing redacts values passed to `AppLogger` itself (exception messages, ad-hoc log calls) before they would reach a crash-reporting transport. React has `redact.ts` for values. (An earlier draft of this roadmap wrongly said only headers were redacted.)
- No connectivity layer: no `connectivity_plus` in `pubspec.yaml`; `app_exception.dart` has a network-error type but nothing observes online/offline. Drift is installed but "offline-first" is only in comments (`lib/core/storage/app_database.dart`).
- No Dio retry/backoff (`base_api.dart` only handles cancellation and SSE timeouts).

**Scope candidates:** friendly localized `ErrorWidget.builder` (verbose in debug); `LogTransport` interface plus a no-op default and a documented Sentry/Crashlytics example (must not initialize when disabled, per CLAUDE.md); body/field redaction with tests including hostile inputs; connectivity provider plus offline banner as a shared widget; retry interceptor for idempotent requests with capped backoff.

**Open design questions:** which connectivity package, and pin it per the version-lock rule? Retry on GET only, or also on a configurable set? Does the banner live in `AppScaffold` or the shell?

**Done when:** each item has behavior tests; docs add an error-handling page (see sub-project 4); capabilities flag guards any optional service.

### 3. State and navigation patterns

**Findings:**
- `lib/features/items/presentation/controllers/items_controller.dart` is hand-rolled: a `Notifier` with a `_generation` counter, `_disposed` flag and `scheduleMicrotask(refresh)` in `build`. It works, but every new feature would copy or diverge. React funnels everything through TanStack Query (cache, stale time, retry, invalidation, optimistic updates).
- Search/status filters live in provider state, not the route. Only `?from=` is read from the URL. No deep-link intent filters beyond the launcher in `AndroidManifest.xml`, nothing in `Info.plist`.
- `lib/features/items/presentation/screens/item_form_screen.dart:94` uses `PopScope(canPop: !_saving)`: it blocks only while saving, not when the form has unsaved edits. React: `use-unsaved-changes-warning.ts`.
- `ItemsScreen` hand-rolls its loading/error/empty states instead of using the existing `AppAsyncView` (`lib/shared/widgets/lists/app_async_view.dart`), and pushes detail with `MaterialPageRoute` instead of go_router.
- `lib/app/router/route_guards.dart` hard-codes Items paths in both `safeReturnPath` (an allowlist of return targets) and `bedrockRedirect` (which routes need auth/`items.write`). Every new protected feature must edit both by hand; Items routes also bypass the `Routes` constants (`'/items/new'` literals in `app_router.dart`).

**Scope candidates:** a documented standard (and possibly a shared helper) for async/paged list controllers, with Items migrated to it; URL-backed filters via go_router query params; deep-link configuration for Android/iOS plus `native_contract.json` and `check_native_config` updates; a dirty-form leave confirmation using `AppConfirmDialog`.

**Open design questions:** `AsyncNotifier` plus a generic `PagedController<T>` in `shared`/`core`, or only a documented pattern? Is a client cache worth it, or does Riverpod's keep-alive plus invalidation suffice? How are deep links tested without a device?

**Done when:** Items uses the standard; the generator from sub-project 1 emits it; behavior tests cover state restore from a route and the dirty-form guard.

### 4. Contributor workflow

**Findings:**
- No git hooks (`.git/hooks` has only samples; no lefthook/husky equivalent). React has husky pre-commit with lint-staged and commit-msg with commitlint.
- No rulebook. React's `docs/rules/*.md` give Incorrect/Correct examples, name the check that enforces each rule, and `docs-rulebook.guard.test.ts` keeps them honest. Flutter has `docs/ui-conventions.md` but nothing equivalent, and no `security.md`, `forms.md`, `error-handling-and-logging.md` or `contributing.md`.
- Coverage is summarized in CI but has no threshold. No golden tests (`test/screenshots/screenshot_util.dart` exists but no `matchesGoldenFile` use). One integration test file.

**Scope candidates:** a hook runner (Dart-friendly choice, such as `lefthook` or a plain `tool/` script installed by `setup`) that runs format, analyze and the guards on commit and a commit-message check; rulebook docs plus a guard test that every enforced rule names an existing check; the missing docs pages; a coverage floor that cannot fail a fresh clone; a small golden suite for a few shared widgets.

- No ARB key-parity test: `test/l10n_test.dart` only checks the locale count and two strings, and `flutter gen-l10n` silently falls back to English for a key missing from `app_ms.arb`/`app_zh.arb`. React fails typecheck and `resources.test.ts` on a missing key.

**Open design questions:** hooks must not require extra toolchains on a fresh clone (lefthook and husky need Go/npm; a `tool/install_hooks.dart` that writes `.git/hooks` scripts calling `dart` needs nothing extra); how are goldens kept stable across Windows/macOS/Linux?

**Done when:** a fresh clone gets hooks from one documented command; the rulebook guard runs in CI.

### Optional / later (mobile-only, not scoped)

Built-in 401 token refresh (now sub-project 5: [spec](specs/2026-12-04-token-refresh-design.md)), side-by-side dev/prod installs (flavors are Dart entrypoints only; `docs/deployment.md` calls this deliberate), force-update check, privacy screen on app switch, certificate pinning. Revisit after sub-project 4.

## Constraints every sub-project must respect

From `CLAUDE.md` (re-read it before starting):

- Preserve feature-first boundaries; run `dart run tool/check_architecture.dart`.
- Version pins are deliberate (exact versions in `pubspec.yaml`). Pin any new dependency, keep `tool/native_contract.json` coherent, avoid unrelated upgrades.
- Localize every user-facing string in all ARBs (en, ms, zh) and run `flutter gen-l10n`.
- Use shared widgets and semantic tokens; extend the shared component instead of bypassing it.
- Optional services must not initialize while disabled; production rejects mocks; never log secrets.
- Generated code is committed and never hand-edited.
- Add a `CHANGELOG.md` entry (Kuala Lumpur date/time); CI fails a PR without one.
- Run format, analyze, tests and the check tools; report unavailable macOS/device/signing checks honestly.
- Do not push, publish or release without explicit authorization.

## Status log

| # | Sub-project | Status | Spec | Plan | Done on |
| --- | --- | --- | --- | --- | --- |
| 1 | Trustworthy foundations | Done | [spec](specs/2026-12-01-trustworthy-foundations-design.md) | [plan](plans/2026-12-01-trustworthy-foundations.md) | 2026-12-01 |
| 2 | Resilience | Done | [spec](specs/2026-12-02-resilience-design.md) | [plan](plans/2026-12-02-resilience.md) | 2026-12-02 |
| 3 | State and navigation patterns | Done (merged to `main` 2026-12-03; Build iOS first passed on PR #4) | [spec](specs/2026-12-02-state-and-navigation-design.md) | [plan](plans/2026-12-02-state-and-navigation.md) | 2026-12-02 |
| 4 | Contributor workflow | Done (PR #4 merged 2026-12-04; main CI green) | [spec](specs/2026-12-03-contributor-workflow-design.md) | [plan](plans/2026-12-03-contributor-workflow.md) | 2026-12-03 |
| 5 | Token refresh | Done (PR #5 merged 2026-12-04; main CI green) | [spec](specs/2026-12-04-token-refresh-design.md) | [plan](plans/2026-12-04-token-refresh.md) | 2026-12-04 |
| 6 | Local database | Done (PR #6 merged 2026-12-05; main CI green) | [spec](specs/2026-12-04-local-database-design.md) | [plan](plans/2026-12-04-local-database.md) | 2026-12-04 |
| 7 | Generator database modes (--cached, --local) | Done (PR #7 merged 2026-12-07; main CI green) | [spec](specs/2026-12-05-generator-database-modes-design.md) | [plan](plans/2026-12-05-generator-database-modes.md) | 2026-12-05 |

### Carry-forward notes

Add one entry per finished sub-project: decisions made, files and conventions introduced, things deferred, anything the next sub-project must know (for example "generator now emits X, so sub-project 3 should update its template").

- **Sub-project 1 (2026-12-01):**
  - **Generators.** They live in `tool/generator/` and `tool/templates/`, and `tool/verify_generators.dart` must pass after any template change. The feature template uses `AsyncNotifier` (with `retry: (_, _) => null`) + `AppAsyncView` + `RefreshIndicator`/`AppListView.separated`; sub-project 3 should adopt or replace this pattern there and migrate Items to it.
  - **Anchors.** `// bedrock:anchor route-constants` (routes.dart) and `// bedrock:anchor routes` (app_router.dart). New anchored files need an entry in `anchors` in `tool/generator/wiring.dart`.
  - **Token guard.** `tool/check_design_tokens.dart` covers spacing, radius and colours; font sizes, icon sizes and durations are not covered yet (sub-project 4 candidate). Exceptions are recorded with `// token-ok:`; grep for them before tightening rules.
  - **ARB parity** is tested in `test/l10n_test.dart`; an unused-key sweep is still open (sub-project 4).
  - **Auth on generated routes.** They are public under auth; `route_guards.dart` still hard-codes Items paths (sub-project 3).
  - Generator tests use `bedrock_probe_*` names so real features (including `notes`, `purchase_orders`) never collide with them.
  - Guard limitation: fixed widget dimensions in `SizedBox(width/height)` count as spacing; four `token-ok` markers cover them today. Candidate refinement: skip SizedBox calls that have a `child:`.
  - Generator follow-ups left as minor: no `main`/exit-code tests; English-only Windows not-found detection; `insertArbEntries` raises a raw FormatException on a malformed ARB; `verify_generators` lacks try/finally cleanup.
- **Sub-project 2 (2026-12-02):**
  - **Logging.** `AppLogger` redacts via `Redactor` and fans out to `LogTransport`s; `error`/`handle` take named `error`/`stackTrace`/`message`/`context`. Crash SDKs plug in at `buildCrashTransports` behind `ENABLE_CRASH_REPORTING`. Dio/Riverpod Talker logs do not reach transports.
  - **Offline.** `onlineStatusProvider` (2 s offline grace) → `OnlineStatusScope` in `app.dart` → `AppOfflineBanner` in `AppScaffold` (`showOfflineBanner`). Sub-project 3 can refresh lists on reconnect with `ref.listen(onlineStatusProvider, …)`.
  - **Retry.** `RetryInterceptor` between auth and error mapping; `BaseApi` verbs take `retry:`. Sub-project 3's list-controller standard should not add its own retry on top (Riverpod 3's provider retry is already disabled in the generator template).
  - Also recorded on 2026-12-02: `main` CI was red after PR #2 because the Build Android job ran out of runner disk; fixed in PR #3 (`.github/actions/free-disk-space`).
  - Rulings made during implementation: `connectivity_plus` is pinned to 7.3.1 (7.3.2 needs dbus ^0.8, which conflicts with `file_picker` ^12.2.0, and bumping `file_picker` would be an unrelated upgrade); redaction also covers `[...]` and JSON values, escaped and single-quoted keys, multi-word values and URL userinfo; `AuthInterceptor` is replay-safe under retries (flags in `RequestOptions.extra`); `tool/verify_generators.dart` can only be run on CI's Flutter 3.44.6, not on a local 3.41 SDK.
  - Deferred: network breadcrumbs for transports; reachability (Wi-Fi without internet); a maintenance screen for `MaintenanceException`.
- **Sub-project 3 (2026-12-02):**
  - **Lists.** `PagedListController` (`lib/core/state/`) is the standard; each feature declares an auto-dispose family keyed by its query and passes `retry: (_, _) => null`. Invalidate the family after writes. The generator emits it. Guide: `docs/state-and-navigation.md`.
  - **URL filters.** `UrlQueryCodec` + `locationWith`. Shell tabs write filters with `go`; pushed routes use `replace` (`go` would drop Home from beneath). Guard against rewriting the URL to itself (`next == query`), because `AppSearchBar` reports its initial value on mount.
  - **Route policy.** `lib/app/router/route_policy.dart`, first match wins, `// bedrock:anchor route-policies` for the generator. `safeReturnPath` accepts only returnable internal paths and keeps the query.
  - **Guard.** `AppUnsavedChangesGuard(dirty:, busy:)`; its limit is that `context.go()` replacing the stack is not intercepted.
  - **Deep links.** Values live in `tool/native_contract.json` (scheme `bedrock`, host `links.example.com`), the manifest and `Info.plist`, enforced by `check_native_config`. iOS Universal Links are opt-in (`Runner.entitlements`); the check is skipped unless that file declares `applinks:`. See `docs/deep-links.md`.
  - **Router tests.** `authEnabledProvider` lets a test turn auth on without `Env`. `test/support/pump_router.dart` provides `currentLocation(router)`, which reads `router.state.uri` (go_router 17's `currentConfiguration.uri` lags after `push`).
  - `PagedListController`'s reconnect guard is `state.hasError && !state.isLoading`.
  - Deferred: guarding `go()` with `GoRoute.onExit`; a parent page beneath a deep-linked detail; verifying links on a real domain and device; push-notification tap routing.
  - Merged to `main` locally (fast-forward, no PR) and pushed 2026-12-03. Main CI run 47012029870 passed guards, Analyze & test, Build Android and "Generators produce clean code", so the changed templates are verified.
  - **iOS build verified on 2026-12-03.** `ci.yml` runs Build iOS only on `pull_request`, so the push to `main` skipped it. Sub-project 4's PR (#4, runs 47081721938 and 47083801369) built the new `Info.plist` deep-link keys, `connectivity_plus` 7.3.1 via Swift packages and the pbxproj without changes.
- **Sub-project 4 (2026-12-03):**
  - **Hooks.** `.githooks/` shims → `tool/hooks.dart`; install with `dart run tool/install_hooks.dart` (`core.hooksPath`). Pre-commit: staged-file format, `dart analyze --fatal-infos --fatal-warnings`, four guards; skipped for docs-only commits; `BEDROCK_SKIP_HOOKS=1` or `--no-verify` bypass. On the local Flutter 3.41 the analyze step fails on the known `unnecessary_import` info, so hooks are only practical after upgrading to 3.44.6.
  - **Rulebook.** `docs/rules/*.md`; `tool/check_rulebook.dart` + `test/tool/docs_rulebook_test.dart`. Renaming a guard test case now requires updating the rule page that cites it.
  - **Coverage floor** 75 % of handwritten lines (`tool/check_coverage.dart`, `--min` in `ci.yml`); measured 78.0 % on 2026-12-03.
  - **Goldens** in `test/goldens/` with a folder-scoped 0.5 % tolerant comparator; CI uploads `golden-failures` on mismatch. The first CI run (PR #4) passed 8 of 10 on Linux without regeneration. Both `AppEmptyState` images, the only golden with wrapped text, differed by 0.96 % (text about 1 px lower), so they were replaced with the CI render; the tolerance stays 0.5 %. These two now fail on the local Windows Flutter 3.41.6. Whether the cause is the OS or the Flutter version is unknown until local Flutter is upgraded to 3.44.6.
  - **Token guard** now also covers `fontSize`, icon `size`/`iconSize` and `duration`-family parameters.
  - **ARB.** Unused-key test added; 38 keys removed.
  - Deferred: commit-message linting on CI; goldens for whole screens; a pre-push test hook.
- **Sub-project 5 (2026-12-04):**
  - **Interceptor order.** `AuthInterceptor` -> `SessionRefreshInterceptor` -> `RetryInterceptor` -> `ErrorInterceptor` -> logging (`buildInterceptors`). Auth calls pass `BaseApi.skipRefresh` (rule in `docs/rules/architecture.md`).
  - **Adoption point.** Implement `SessionRefresher` in your auth repository and register it in `composeAuth`. The demo token shape (2-minute access tokens, single-use 7-day refresh tokens, `POST /auth/refresh`) is demo-only. Guide: `docs/authentication.md`.
  - **Goldens.** goldens: AppEmptyState still fails on Windows with 3.44.6; the difference is the OS (0.96 %). `docs/testing.md` says so.
  - **Toolchain.** The owner's local Flutter moved from 3.41.6 to 3.44.6 on 2026-12-04 (matches CI); `flutter clean` was needed once after the switch (stale 3.41 shader in `build/unit_test_assets`). Git hooks can now be installed (`dart run tool/install_hooks.dart`); not installed yet.
  - **Integration tests.** The four flows, including the two refresh flows, passed on the Android emulator Pixel_9 (emulator-5554). iOS was not run (no macOS).
  - Deferred: proactive refresh before expiry, refresh-token reuse detection, cookie sessions, sharing tokens with a background isolate.
- **Sub-project 6 (2026-12-04):**
  - **Ownership.** The database is app-owned (`lib/app/database/`, composed by `composeDatabase`); features own their tables and DAOs in `data/local/`. Core holds only `FreshnessPolicy`, `Cached`/`CachedPage`, the list cache hook on `PagedListController` and session-end hooks. Guide: `docs/local-persistence.md`.
  - **Migrations.** `dart run drift_dev make-migrations` writes the snapshot, the steps file and the tests; schema v2 adds the Items tables. Rule: schema changes ship a migration step and a snapshot (`docs/rules/architecture.md`).
  - **Freshness.** `FreshnessPolicy` (fresh under 1 minute, stale up to 7 days, then expired) and `PagedListController.readCachedFirstPage`/`freshnessOf`. `CachedItemRepository` never fails a screen because of a cache read: errors are logged (fixed message, error type only, since SQLite errors carry cached content) and the network is used.
  - **Session end.** Session-end hooks wipe every table; the `flutter_bedrock.database_wipe_pending` flag finishes an interrupted wipe at the next launch; a failing startup wipe runs that launch without the database and keeps the flag; responses from an earlier session are not written (session `generation`).
  - **Banner.** `SavedDataBanner` lives in Items. Sub-project 7 decides whether to promote it to `lib/shared/widgets`.
  - **Integration.** The offline flow ("cached Items open offline with the saved-data notice") passed on the Android emulator Pixel_9 (API 37), 5 of 5 flows, on 2026-12-04. iOS was not run (no macOS). The two `AppEmptyState` goldens still fail on Windows by design (`docs/testing.md`); CI on Linux is the reference.
  - Deferred: offline writes and an outbox, SQLCipher code (documented only), per-user partitions, background sync, schema downgrades. Generator database modes (`--cached`, `--local`) are sub-project 7.
- **Sub-project 7 (2026-12-05):**
  - **`ReadCache`.** The stale-while-revalidate logic lives in core (`lib/core/storage/read_cache.dart`, with `ReadCacheStore` and `StoredRow`); Items runs on it with unchanged behavior. `ItemsDao.readRow/watchRow/saveRow/deleteRow` replace the `...Item` names and `CachedItem` is `StoredRow<Item>`. `AppSavedDataBanner` is a shared widget (`lib/shared/widgets/feedback/`, catalog: Feedback).
  - **Overlays.** `tool/templates/feature_cached/` and `feature_local/` mirror output paths over the base `feature/` templates; an overlay replaces a base file, and a mode can drop base outputs by a list in code. New placeholders `{{singularCamel}}`, `{{singularKebab}}`, `{{pluralSentence}}`. Template imports must stay on one line each, because `sortImportBlock` stops at the first multi-line import.
  - **Database anchors.** `database-tables`, `database-daos` and `migration-steps` in `lib/app/database/app_database.dart`; `anchors` in `tool/generator/wiring.dart` maps a file to a list of markers. `databaseCommands` runs build_runner, `make-migrations`, build_runner, format and gen-l10n after the write; on a failure or a missing tool it prints the remaining commands and the files to revert with git.
  - **Task 1 rulings.** PRIMARY: the migration step is written before the commands run (build_runner accepts a `fromNToN+1` argument before the steps file is regenerated). TEST_KEPT: `make-migrations` leaves `test/drift/app_database/migration_test.dart` alone; it adds only `drift_schemas/app_database/drift_schema_vN.json` and `test/drift/app_database/generated/schema_vN.dart` and regenerates `schema.dart`, `app_database.g.dart` and `app_database.steps.dart`.
  - **`--local` behavior.** With the database off the list, form and edit screens all show `<plural>Unavailable` and the repository returns `UnknownException(code: 'DATABASE_DISABLED')`; storage errors return `UnknownException(code: 'LOCAL_STORAGE')`. Rows are wiped at session end like every table. The generator refuses an existing table, data class or DAO name.
  - **Verification.** `verify_generators` now generates a plain, a cached and a local feature and takes about 6-8 minutes. Full suite: all pass except the two `AppEmptyState` goldens on Windows (by design).
  - **Integration.** The five flows passed on the Android emulator Pixel_9 (emulator-5554), 5 of 5, including "cached Items open offline with the saved-data notice", on 2026-12-05. Two cautions for the next run: a leftover database from a newer generated app on the emulator (schema v3) fails the offline flow with a drift downgrade error until `adb shell pm clear com.example.flutterbedrock`; and the emulator display going to sleep stalls the run silently, so set `screen_off_timeout` high first. iOS was not run (no macOS).
  - **Open checks.** The generated `--local` list, form and keyboard were inspected on the Pixel_9 emulator; large text was checked only through a 2x widget test, and reduced motion was not checked on a device. iOS was not run (no macOS).
  - Deferred: offline writes and an outbox for `--local`/`--cached` features, a detail screen, per-user partitions, retrofitting a mode onto an existing feature.
