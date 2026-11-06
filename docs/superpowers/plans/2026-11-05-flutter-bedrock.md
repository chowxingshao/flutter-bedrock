# Flutter Bedrock Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Refactor the existing starter into a neutral, complete, removable-example Android/iOS Flutter template.

**Architecture:** Preserve feature-first layers, Result, Riverpod, GetIt, Dio, and native delivery. Compose optional services explicitly; keep demo contracts outside core. Implement in the ordered, independently verifiable milestones below, keeping the app runnable after each.

**Tech Stack:** Existing Flutter 3.44.6 pin and resolved Dart dependencies; local mobile catalog; OpenAPI Generator dart-dio with json_serializable output, subject to the compatibility gate in Task 6.

**Spec:** `docs/superpowers/specs/2026-11-05-flutter-bedrock-design.md` (approved).

## Global Constraints

- Android/iOS only, with no web support.
- Dart package name is `flutter_bedrock`; repository name is `flutter-bedrock`.
- Repository URL is `https://github.com/chowxingshao/flutter-bedrock.git`.
- Default to platform/system fonts with no runtime font downloads.
- Keep feature-first layers, Riverpod state, GetIt service composition, go_router, Dio, Result/error mapping, logging, flavors, localization, and existing useful shared controls.
- Avoid unrelated dependency or SDK upgrades.
- Disabled integrations must not initialize or prompt for permissions.
- No push or release is implied by design approval.
- All user-facing strings use gen-l10n; retain English/Malay/Chinese examples.
- Record each implementation milestone in CHANGELOG.md with Kuala Lumpur date/time; commit focused changes after checks pass, if git metadata writes are permitted.

## Review Focus

1. Existing stored settings/session from app_template: tolerate obsolete theme/font values; never restore demo credentials as a production identity (Tasks 2, 3, 8).
2. Overlapping list requests: an older search response cannot overwrite newer filters or append duplicate pages (Task 7).
3. Untrusted API data: malformed envelopes/unknown statuses yield a typed failure or documented fallback rather than a widget crash (Tasks 5–7).
4. Large text, keyboard, RTL and narrow devices: controls remain reachable with no clipped validation/actions (Tasks 3, 4, 7, 10).
5. Downstream rename/removal: invalid names or existing files cannot cause partial writes; removing examples leaves analysis and startup working (Tasks 9, 10).

## File ownership and order

- Tasks 1–2 own identity, configuration, bootstrap and optional capabilities.
- Tasks 3–4 own shared theme and widgets; existing widget folders remain the source of truth.
- Tasks 5–6 own `lib/demo/`, `openapi/`, `packages/bedrock_api/`, and generation tooling.
- Tasks 7–8 own Items, reference auth, router composition and Settings.
- Task 9 owns `tool/` generators and architecture checks.
- Task 10 owns onboarding, CI, native verification, and repository template settings.
- `lib/core/` must never import `lib/demo/`, `lib/catalog/` or `lib/features/`; the composition root supplies adapters and registrations.

## Task 1: Baseline, parity inventory, and identity

**Files:** Modify `pubspec.yaml`, `pubspec.lock`, `README.md`, `CLAUDE.md`, `CHANGELOG.md`, tracked Dart imports, Android/iOS application configuration and existing tests. Create `docs/react-bedrock-parity.md`, `docs/component-inventory.md`, `docs/superpowers/baseline.md`. Remove tracked unsupported target scaffolding after confirming references with `git ls-files`.

**Interfaces:** Produces package `flutter_bedrock`, display name Flutter Bedrock, Android/iOS identifiers `com.example.flutterbedrock`; downstream apps must replace these before release. Keep checkout directory unchanged.

- [ ] Record `git status --short`, `flutter --version`, `flutter doctor -v`, existing `flutter analyze`, `flutter test`, and native-check results in baseline.md; distinguish environment failures from product failures.
- [ ] Read the React feature, generators, Storybook, tokens, auth, tests, Docker, docs, and CI sources. Inventory each capability as retain/adapt/add/exclude with a reason and owning task. Include forms/server errors, storage, error reporting, flags, logging/redaction, updates, signing, hooks, dependency automation, and accessibility.
- [ ] Inventory every existing shared widget and applicable Flutter Material control, plus React equivalents. Give each a concrete catalog destination and implemented/themed-built-in/excluded status. Do not mark planned entries implemented.
- [ ] Rename tracked identity references, native names and package imports; regenerate package configuration and existing generated sources. Audit assets and rules for GMA/product assumptions; preserve historical changelog entries but remove misleading active guidance. Do not broadly replace substrings such as “sigma” or “Figma”.
- [ ] Run `flutter pub get`, `dart run build_runner build --delete-conflicting-outputs`, `flutter gen-l10n`, `flutter analyze`, `flutter test`, `dart run tool/check_native_config.dart`. Expect no new failures against baseline. Inspect `git diff --check` and native identifier matches.
- [ ] Commit scoped identity/parity changes with `chore: establish flutter bedrock identity`.

## Task 2: Explicit capabilities and safe environment composition

**Files:** Create `lib/core/config/app_capabilities.dart`, `lib/app/composition/app_services.dart`, `test/core/config/app_capabilities_test.dart`, `test/app/composition/app_services_test.dart`. Modify `lib/core/config/env.dart`, `lib/bootstrap.dart`, `lib/core/di/injector.dart`, `lib/core/di/providers.dart`, `.env.example`, `.env.dev`, `.env.staging`, `.env.prod`, integration service registrations and disposal.

**Interfaces:** `AppCapabilities` immutable booleans `auth`, `push`, `biometrics`, `database`, `media`, all optional integrations false by default. `enum ApiMode { mock, remote }`; Env exposes `apiMode`, `capabilities`, `apiBaseUrl`. `Future<void> configureAppServices(Env env)` composes existing service registrations; core's networking accepts injected adapters. `Env.validate()` rejects mock mode in prod and invalid/missing remote base URLs.

- [ ] Add failing tests named `disabled_services_are_not_initialized`, `prod_rejects_mock_mode`, `invalid_boolean_is_rejected`, and `dispose_only_registered_resources`; assert no permission/API/native initialization calls for disabled capabilities and descriptive configuration errors.
- [ ] Run `flutter test test/core/config test/app/composition`; confirm the missing behavior fails.
- [ ] Implement explicit parsing/validation and composition. Load Env before capability initialization. Remove unconditional Firebase initialization and obsolete background API-url writes; preserve reusable background behavior only within enabled push wiring. Audit credentials/log redaction and use namespaced storage keys with documented migration behavior.
- [ ] Run the focused tests and existing session/network tests; expect PASS. Run analysis and native-contract check; inspect platform permissions and document integration opt-in/removal in `docs/optional-capabilities.md`.
- [ ] Commit with `refactor: compose optional mobile integrations explicitly`.

## Task 3: Neutral brand tokens and true light/dark/system appearance

**Files:** Create `lib/shared/theme/brand_config.dart`, `lib/shared/theme/app_design_tokens.dart`, `lib/shared/theme/theme_mode_controller.dart`, `test/shared/theme/brand_config_test.dart`, `test/shared/theme/theme_mode_controller_test.dart`. Modify `app_theme.dart`, `theme_variant.dart`, `resources/`, `theme_data/`, `lib/app/app.dart`, settings and context extensions; remove runtime Google Fonts and retired font/world controllers after callers migrate.

**Interfaces:** `BrandConfig({Color primary = const Color(0xFF2563EB), String? fontFamily, double radius = 12, double borderWidth = 1, double density = 1})`; `AppDesignTokens extends ThemeExtension<AppDesignTokens>` exposes resolved shape/border/density metrics. `ThemeData AppTheme.build({required Brightness brightness, BrandConfig brand = const BrandConfig()})`. `themeModeControllerProvider` exposes ThemeMode and `Future<void> setMode(ThemeMode mode)`, defaults system.

- [ ] Add failing tests: `theme_uses_platform_font_by_default`, `brand_metrics_reach_buttons_fields_cards_and_overlays`, `system_mode_follows_platform_brightness`, `obsolete_preferences_fall_back_to_system`, `density_preserves_48_logical_pixel_touch_targets`. Assert radius 12 and border 1 reach representative render/theme properties; dense visual controls still have 48-pixel interactive bounds.
- [ ] Run `flutter test test/shared/theme`; confirm failures before implementation.
- [ ] Implement paired semantic palettes, theme extensions and persisted ThemeMode. Centralize existing static metrics under brand defaults and resolve instance overrides consistently; retain aliases only where they resolve the same configuration. Remove the forced TextScaler.noScaling in app.dart. Keep OS status/navigation appearance in sync.
- [ ] Verify focused tests, existing widget tests and `flutter analyze`; add `docs/customization.md` covering brand→component→instance precedence, bundled fonts, icons, shapes/borders/density, motion and fixed-theme usage.
- [ ] Commit with `feat: add neutral configurable mobile appearance`.

## Task 4: Mobile catalog and complete finite component inventory

**Files:** Create `lib/main_catalog.dart`, `lib/catalog/catalog_app.dart`, `lib/catalog/catalog_registry.dart`, `lib/catalog/catalog_controls.dart`, `lib/catalog/sections/{actions,inputs,selection,surfaces,navigation,overlays,feedback,lists,attachments}_section.dart`, `test/catalog/catalog_registry_test.dart`, `test/shared/widgets/component_states_test.dart`. Modify existing `lib/shared/widgets/` and theme files; add missing controls within their corresponding folders, not catalog-only copies.

**Interfaces:** `CatalogEntry({required String id, required String labelKey, required WidgetBuilder builder})`; `List<CatalogEntry> catalogEntries`. Catalog root composes the same theme/localization scopes as App, without starting session/network/native integrations. Use existing shared widgets as implementations; themed built-ins need no redundant wrapper.

- [ ] Add failing registry tests asserting every nonexcluded component-inventory ID appears exactly once. Add behavior tests for missing controls from Task 1: callbacks, keyboard/selection semantics, disabled/error/loading behavior and token inheritance. Name a focused test per component family.
- [ ] Run `flutter test test/catalog test/shared/widgets/component_states_test.dart`; confirm missing entries/behavior fail.
- [ ] Implement all inventory rows including useful FAB/navigation alternatives; remove old product bans in CLAUDE.md and docs. Cover applicable date/range selection, radios, multiselect/autocomplete, sliders, expansion, tables and pagination affordances. Preserve existing useful controls while isolating specialized messaging examples.
- [ ] Build interactive catalog controls for ThemeMode, locale, text scale, direction, brand radius/border/density, reduced motion and relevant component states. Add localized explanations and usage snippets; no browser build.
- [ ] Run tests and `flutter run -t lib/main_catalog.dart` on an available Android emulator/device. Inspect light/dark, text scale 2, RTL, keyboard and narrow layouts; verify tap-target and labeled-target Flutter accessibility guidelines for representative controls. Record screenshots/results and unavailable iOS validation explicitly.
- [ ] Update inventory with verified implementation locations and commit with `feat: complete mobile component catalog`.

## Task 5: Shared mock transport and explicit sample API contract

**Files:** Create `openapi/openapi.yaml`, `lib/demo/mock_backend.dart`, `lib/demo/mock_dio_adapter.dart`, `lib/demo/fixtures.dart`, `test/demo/mock_backend_test.dart`, `test/demo/mock_dio_adapter_test.dart`. Modify app composition and error mapping as required.

**Interfaces:** `MockBackend({DateTime Function()? clock})`, `void reset()`, `Future<MockResponse> handle({required String method, required String path, Map<String,dynamic> query = const {}, Object? body})`; `MockDioAdapter implements HttpClientAdapter`. `MockResponse` exposes statusCode/body; controlled scenario configuration stays in demo code. Inject the adapter into the single configured Dio.

- [ ] Add failing tests for CRUD roundtrip, deterministic reset, invalid page/pageSize, empty search, unknown ID, duplicate names, field errors, 401/403/409/500 and cancellation. Assert deletion returns 204, not invalid JSON; unknown routes return 404.
- [ ] Run `flutter test test/demo`; confirm missing contract/transport failures.
- [ ] Define IDs as strings, statuses active/archived, UTC timestamps; list envelope `{items,total,page,pageSize}`; query `search,status,page,pageSize`, page starts 1, default size 20, maximum 100; order createdAt then id. Names trim to 1–120 characters, descriptions maximum 2000. Error envelope `{code,message,details:{fields}}`; duplicate name gives 409. Implement matching schema/fixtures/handlers.
- [ ] Demonstrate named failure/latency scenarios in catalog/demo controls; never use production headers/query magic to trigger failures. Delay and clock are injectable; canceled requests cannot mutate state after cancellation. Keep mock datasets memory-only and errors localized by code at UI boundaries.
- [ ] Run `flutter test test/demo test/core/network`; expect PASS. Confirm no core imports of demo and no outbound HTTP for mocked requests. Document contract and production switch in `docs/api-and-mocks.md`.
- [ ] Commit with `feat: add deterministic mobile mock backend`.

## Task 6: Reproducible OpenAPI client on the existing Dio stack

**Files:** Create `openapi/generator-config.yaml`, `tool/api_codegen.dart`, `tool/api_codegen.lock.json`, generated `packages/bedrock_api/`, `lib/app/composition/generated_api_provider.dart`, `test/core/network/generated_client_test.dart`; modify pubspec/lock and CI generation steps.

**Interfaces:** Generated package `bedrock_api` exposes its generated API client initialized with the existing Dio instance. App-owned provider `generatedApiProvider` constructs that client without registering a second interceptors/auth stack. `dart run tool/api_codegen.dart [--check]` validates/generates from the local spec; check mode exits nonzero for drift without changing tracked files.

- [ ] Compatibility gate: use official OpenAPI Generator dart-dio documentation; pin a released CLI JAR version and SHA-256 in api_codegen.lock.json. Generate a scratch client using json_serializable and confirm its Dio/SDK/codegen dependencies resolve with current pins. If incompatible, try a compatible released generator version, never unrelated toolchain upgrades; record the final version/output constructor before integration.
- [ ] Add failing integration tests asserting generated list/create/204-delete use MockDioAdapter, existing auth/error behavior is retained, malformed bodies map to Failure at repository boundary, and unknown statuses do not crash UI. Run focused tests to confirm failure.
- [ ] Implement cross-platform Dart generation runner using Java/JAR with checksum verification and cached tooling excluded from git. No Node requirement. Generate into an isolated temporary directory, run needed serialization generation, normalize nondeterministic metadata and compare/copy only the owned package. Clean only checked paths inside that temporary directory. Default generation remains optional for consumers using committed output.
- [ ] Run generation twice and compare tracked output byte-for-byte; run `dart run tool/api_codegen.dart --check` and focused integration tests. Confirm the app still works using hand-written BaseApi paths. Add native Java instructions and optional pinned Docker-generator invocation to `docs/openapi-generation.md`; no Docker app service.
- [ ] Commit generated output and configuration with `feat: integrate reproducible openapi client generation`.

## Task 7: End-to-end removable Items feature

**Files:** Create `lib/features/items/domain/{item.dart,item_query.dart,item_page.dart,item_draft.dart,item_repository.dart}`, `data/{item_mapper.dart,item_repository_impl.dart}`, `presentation/controllers/items_controller.dart`, `presentation/screens/{items_screen,item_detail_screen,item_form_screen}.dart`, focused feature tests. Modify routes, shell, home and ARB files.

**Interfaces:** `ItemRepository` methods `FutureResult<ItemPage> list(ItemQuery query)`, `FutureResult<Item> get(String id)`, `FutureResult<Item> create(ItemDraft draft)`, `FutureResult<Item> update(String id, ItemDraft draft)`, `FutureResult<void> delete(String id)`. ItemQuery stores search/status/page/pageSize; ItemPage stores items/total/page/pageSize. `itemsRepositoryProvider` uses generated client mapping; presentation depends only on domain. `ItemsController` exposes `setQuery`, `refresh`, `loadNextPage` using repository injection and request-generation protection.

- [ ] Add failing repository/controller tests for all CRUD, query serialization, typed contract errors, unknown enum fallback, stale response suppression, refresh during pagination, duplicate-page prevention and cancellation/disposal.
- [ ] Add failing widget tests for list/detail/form/delete-confirm flows, validation field messages, empty/error/retry, search/filter reset to page 1, permission failure and refresh after mutation. Verify a 204 deletion never leaves detail navigation on a missing record.
- [ ] Run `flutter test test/features/items`; confirm failures, then implement domain mapping, controllers and screens on shared components. Make Items the default destination without auth; isolate route/navigation registrations so removal is straightforward. Preserve user input on failed saves and prevent duplicate submissions.
- [ ] Add translations and run gen-l10n. Verify forms at text scale 2 with the keyboard open and narrow viewport; actions and error messages remain reachable.
- [ ] Run feature/network/widget tests and analysis; manually complete CRUD against mocks without internet. Replace the old `_template` with a consistent minimal scaffold; do not retain a misleading second sample architecture.
- [ ] Commit with `feat: add items reference feature`.

## Task 8: Removable reference authentication and minimal Settings

**Files:** Create `lib/features/auth/domain/auth_repository.dart`, `lib/features/auth/data/demo_auth_repository.dart`, `test/features/auth/auth_repository_test.dart`, `test/app/router/route_guards_test.dart`. Modify auth screens, SessionManager/current user/credential handling, auth interceptors, route guards, mock auth handlers, Settings and localization.

**Interfaces:** `AuthRepository` methods `FutureResult<CurrentUser> signIn(String email,String password)`, `FutureResult<CurrentUser?> restore()`, `FutureResult<void> signOut()`; implementations own token persistence through existing services. Demo users admin@example.com and viewer@example.com, password demo1234; demo permissions `items.read` and `items.write`. Authentication disabled: all Items operations usable. Enabled demo auth: reads remain accessible; writes require demo identity/permission. Real backend implementation is explicitly consumer-provided.

- [ ] Add failing tests: restored demo session returns its user/permissions, expired/invalid identity clears session, concurrent 401 handling does not loop, viewer cannot mutate, logout clears protected navigation and stored credentials, production rejects demo strategy. Test guards with missing/malformed route parameters instead of forced casts.
- [ ] Run focused auth/router/session tests; confirm failures, then implement strategy wiring and deterministic demo endpoints. Remove fake forgot-password/OTP/reset success; retain these only as documented disabled reference screens or implement explicit mock-only responses. No raw passwords persisted for biometric convenience.
- [ ] Reduce Settings to appearance, locale, about and capability-dependent auth actions. Move font/theme-world playground and specialized settings into catalog. Document public/protected routing, bearer auth, backend replacement, optional refresh extension and removal in `docs/authentication.md`.
- [ ] Verify focused tests, full session/interceptor regression tests and analysis; inspect Android/iOS back behavior and return paths after login/logout.
- [ ] Commit with `refactor: provide explicit removable auth example`.

## Task 9: Safe project setup and scaffolding tools

**Files:** Create `tool/setup_project.dart`, `tool/generate.dart`, `tool/check_architecture.dart`, `tool/templates/`, `test/tool/{setup_project_test,generate_test,architecture_test}.dart`; update doctor/native contract identity checks and feature documentation.

**Interfaces:** `dart run tool/setup_project.dart --name my_app --display-name "My App" --android-id com.example.myapp --ios-id com.example.myapp [--apply]` defaults to dry run. `dart run tool/generate.dart feature notes note` and `component status_indicator` generate exclusive files. Architecture check exits nonzero for forbidden core→feature/demo/catalog imports or cross-feature domain/data imports, with explicit allowlisted test/composition boundaries.

- [ ] Write failing temporary-fixture tests covering valid rename, invalid Dart/native names, spaces/unicode display names, existing destinations, missing expected files, traversal names, symlinks/out-of-root targets, dry-run no writes and generated imports matching requested package. Assert validation completes before any mutation.
- [ ] Run `flutter test test/tool`; confirm failures. Implement path-resolved, manifest-driven edits; refuse conflicting targets and unsupported source state before applying. Rewrite only expected owned files and regenerate derived imports rather than editing arbitrary generated contents. Never touch git history or unrelated user files.
- [ ] Generate minimal feature entity/repository/controller/screen/test plus translation/route registration instructions; component generator uses shared tokens. Produce a concrete post-generation checklist and refuse overwrites.
- [ ] Smoke-test tools in a disposable copied fixture: rename, generate, regenerate, analyze and test; verify rejected input leaves bytes unchanged. Run architecture checker against repository and fixtures containing deliberate violations.
- [ ] Commit with `feat: add safe starter setup and scaffolding tools`.

## Task 10: Onboarding, removal rehearsal, native CI and repository setting

**Files:** Rewrite `README.md`, `CLAUDE.md`, `docs/README.md`, affected numbered docs; create `docs/{starting-a-project,testing,localization,mobile-catalog}.md`, `integration_test/bedrock_test.dart`; modify `.github/workflows/{ci,release}.yml`, shared Flutter setup, Dependabot/PR template as needed and CHANGELOG.md. Remove obsolete docs/references rather than leaving contradictory parallel guides.

**Interfaces:** README quick start: pub get, existing build_runner, gen-l10n, run main_dev; mobile catalog command `flutter run -t lib/main_catalog.dart`. New-project guide is the authoritative sequence for identity, branding, locales, mock/backend/auth, example removal, signing and upstream updates.

- [ ] Write mobile integration scenarios: launch without backend, CRUD list/detail/create/edit/delete, appearance/locale persistence, validation/retry, guarded write with viewer/admin and logout. Add widget tests for RTL, system text scaling, keyboard layout, semantics labels and focus/contrast checks; distinguish automated guideline checks from manual screen-reader verification.
- [ ] Run new focused tests, observe missing behavior, then close integration gaps. Add CI architecture/localization checks, both codegen drift checks and tool smoke checks; preserve no-secret verify jobs and pinned native diagnostics. Review Android and macOS iOS jobs and release signing opt-in behavior. Include catalog Android build and iOS compile verification without a web job.
- [ ] Write onboarding with exact Windows/macOS commands and concrete removal file/registration lists. Rehearse in a disposable copy: remove Items, demo auth, catalog, optional integrations and translations as directed; keep an empty neutral landing screen; regenerate/analyze/test/build Android. Document which tests are removed or replaced with each example.
- [ ] Run final `dart format --output=none --set-exit-if-changed lib test tool integration_test`, `flutter analyze`, `flutter test`, architecture/native/icon checks, generation drift checks and `flutter build apk --debug -t lib/main_dev.dart`. On macOS run `flutter build ios --simulator --debug -t lib/main_dev.dart` and device/simulator integration tests. Windows results cannot substitute for iOS checks.
- [ ] Inspect representative catalog and Items on Android/iOS where available in both appearances, large text and reduced motion. Audit all inventory/parity rows and docs links. Record evidence and all unrun environment-dependent checks; never claim full completion with unresolved acceptance failures.
- [ ] Verify remote access read-only with gh; set local origin to user URL. If repository exists and authenticated write permission allows, enable template status using GitHub API and read back `is_template`. Missing permission remains a reported external blocker; do not create/push a replacement repository. No release or push.
- [ ] Commit final onboarding/quality changes with `docs: finish flutter bedrock onboarding and native verification`; review whole diff against approved design.

## Self-review and handoff

Coverage: identity/template→1/10; neutral architecture and integrations→2/8; styling/fonts/light-dark→3; full finite catalog→4; mocks/OpenAPI→5/6; Items→7; setup/generators→9; i18n/accessibility/docs/CI/release→3/4/7/10. All five Review Focus conditions have owning tests above. The local catalog avoids a new catalog dependency; OpenAPI version and generated constructor are pinned only after Task 6's explicit compatibility gate. These are builder decisions, not new user scope choices.

Execute in order, recording each task's evidence and deviations. Use the same reviewable working branch throughout; do not delegate overlapping file edits. Before execution the user reviews this plan and chooses native or subagent-driven implementation as required by the writing-plans workflow.

## Execution checkpoint — 2026-11-06

Implementation was committed in logical steps on `codex/flutter-bedrock`. Checklists above remain the planning record, not a claim that every platform check ran. See [validation](../validation.md) for evidence, adaptations, and outstanding native authentication/iOS verification.
