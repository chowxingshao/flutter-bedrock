# 01 · Overview

## What this is

**Flutter Bedrock** (`flutter_bedrock`) is a reusable Flutter starter template — the
cross-cutting architecture, design system, and tooling from a production app,
extracted and genericized so a new project can start with real infrastructure
already in place instead of a blank `flutter create`.

It ships **no backend and no business features**. What it ships is the
scaffolding around where features go: a feature-first + lite Clean
Architecture slice pattern, dependency injection, a typed error model, a
`BaseApi`/Dio networking layer, local persistence, a session/auth-guard
pattern, a full theming + motion + widget design system, loading-skeleton
support, localization, a `_template` feature slice you copy to start a real
one, and a test harness — all wired together and running out of the box.

## What's included

- **`lib/core/`** — config/flavors, `Result<T>` + `AppException` error
  handling, Dio networking behind `BaseApi`, local storage (secure storage,
  key-value store, Drift/SQLite), a generic session state machine, Talker
  logging, localization plumbing, and the GetIt + Riverpod DI wiring.
- **`lib/app/`** — `MaterialApp.router`, the `go_router` setup with an
  auth-aware redirect guard, a splash screen, and a 2-tab shell (Home,
  Settings) built on a themeable wrapper over Flutter's built-in
  `NavigationBar`.
- **`lib/shared/`** — theme tokens (spacing, radius, color, typography,
  motion), ten selectable color-scheme "worlds", font switching, and a large
  catalog of shared widgets (`AppScaffold`, `AppCard`, `AppButton`,
  `AppTextField`, dialogs/sheets, list/async-state helpers, skeleton loading,
  and more) so screens are built from a consistent toolkit rather than raw
  Material widgets.
- **`lib/features/auth/`** — **UI scaffolding only**: login, forgot-password,
  OTP, and reset-password screens. There is no auth repository, datasource, or
  DTO layer. The login screen's submit is a documented placeholder that flips
  local session state directly, so the splash → login → shell guard flow runs
  and is visible with zero backend. Wiring a real sign-in call is the first
  thing you do on a new project.
- **`lib/features/_template/`** — a complete, runnable example feature slice
  (entity, DTO, remote datasource, repository, Riverpod controller, screen)
  demonstrating the pattern end to end. Copy this folder to start any real
  feature — see [07 · Features](07-features.md).
- **`lib/l10n/`** — `gen-l10n` localization already wired for English, Bahasa
  Malaysia, and Chinese (Simplified), trimmed to the strings this template
  actually uses.
- **`test/`** — a screen-test harness (`pump_app` + fake session/repos) and
  suites covering `core/`, `shared/`, and the app shell, so new features have
  a pattern to follow.
- **Tooling** — `tool/check_material_icons.dart` (fails the build on a raw
  `Icon`/`HugeIcon` instead of the shared `AppIcon` catalog) and
  `tool/find_unused_dart.dart`.

## Guiding principle: assume no backend

Every backend-contract point is either dropped or left as a clearly-documented
extension point instead of guessing at a shape:

- **HTTP endpoints** (`core/network/api_endpoints.dart`) are an illustrative,
  minimal set matching only what's actually wired up (auth screens +
  `_template`) — add your own alongside them.
- **Error-body parsing** (`core/error/error_mapper.dart`) tolerantly reads
  `message`/`error`/`detail`-shaped JSON bodies rather than assuming a
  specific backend's error contract — adjust the parsing to match yours.
- **Session/token shape** (`core/session/session_manager.dart`) persists an
  opaque `sessionToken` string; the auth interceptor attaches it as a bearer
  token; 401-refresh is a documented extension point with no assumed
  `{accessToken, refreshToken}` response shape.
- **RBAC** (`core/session/current_user.dart`, `shared/widgets/role_gate.dart`)
  models roles as an open `Set<String>` with no fixed values — `RoleGate` is a
  UX affordance only, not a security boundary; your backend still enforces
  policy.
- **Push notifications** (Firebase Cloud Messaging) are opt-in and guarded —
  `Firebase.initializeApp()` is wrapped so the app runs fine with zero Firebase
  config; device-token registration with your backend is a documented stub.
- Things that are inherently backend-specific and were **not** carried over at
  all — cursor-based pagination, maintenance-window polling, an
  `Accept-Language` locale header — are noted in the relevant docs as "add
  this yourself once you know your backend," not silently reintroduced.

New features always start from [`lib/features/_template/`](../lib/features/_template/README.md)
— see [07 · Features](07-features.md) for the add-a-feature flow. UI
conventions (cards, chips, app-bar actions, standard `AppScaffold` padding)
are in [11 · UI Conventions](11-ui-conventions.md).

## Tech stack

| Concern                 | Choice                                                              |
| ------------------------ | -------------------------------------------------------------------- |
| Framework                | Flutter 3.44.6 / Dart 3.12.2 (pinned in `.flutter-version`)         |
| State management         | Riverpod **+ code-gen** (`@riverpod`)                               |
| Dependency injection     | GetIt (services) + Riverpod (state & exposure)                     |
| Routing                  | go_router (auth-aware redirects)                                   |
| Networking               | Dio + interceptors, behind a `BaseApi` abstraction                  |
| Models / serialization   | Freezed + json_serializable                                         |
| Local persistence        | Drift (SQLite) · `shared_preferences` · `flutter_secure_storage`   |
| Error model              | sealed `AppException` + `Result<T>` (no thrown errors in app code) |
| Logging                  | Talker (logs + Dio + Riverpod events in one timeline)               |
| Localization             | gen-l10n — English, Bahasa Malaysia, Chinese (Simplified)           |
| Configuration            | `.env` per flavor (dev / staging / prod) via flutter_dotenv         |
| Push (optional)          | Firebase Cloud Messaging + flutter_local_notifications, guarded    |
| Lints                    | very_good_analysis                                                  |
| Testing                  | flutter_test + mocktail                                             |

See [03 · Core Infrastructure](03-core-infrastructure.md) and
[12 · Developer Guide](12-developer-guide.md) for the *why* behind these
choices and the version-pinning constraints imposed by the current Flutter
SDK.

## Design goals

1. **Easy to maintain** — one consistent pattern for every feature.
2. **Easy to test** — repositories and controllers depend on abstractions that
   are trivially mocked; pure error/result logic has no Flutter dependency.
3. **Easy to understand** — clear layering, no exceptions thrown across
   layers, small files with single responsibilities.
4. **Mainstream** — the tools and patterns most professional Flutter teams
   use, so new contributors are productive quickly.
5. **No backend lock-in** — every network/auth/RBAC assumption is a
   documented extension point, not a hidden dependency on one backend's
   shape.

## Glossary

| Term             | Meaning                                                                 |
| ----------------- | ------------------------------------------------------------------------ |
| **Flavor**        | A build environment: `dev`, `staging`, or `prod`. Selects the `.env`.   |
| **Result\<T>**    | A success-or-failure wrapper returned instead of throwing.              |
| **AppException**  | The app's typed error model (sealed hierarchy).                         |
| **BaseApi**       | The Dio wrapper every data source uses; returns `Result`.               |
| **Controller**    | A Riverpod `Notifier`/`AsyncNotifier` holding UI state + actions.       |
| **Repository**    | Data-access abstraction; combines remote + local sources.               |
| **DTO**           | Data Transfer Object — the JSON wire shape (Freezed). Maps to an entity. |
| **Entity**        | A framework-free domain object used by the UI.                          |
| **Slice**         | A feature folder containing `data` / `domain` / `presentation`.        |
| **CurrentUser**   | The app's minimal in-app identity (`id`, `displayName`, `email?`, open `roles` set) — mapped from your backend's user payload, not a backend DTO. |
| **SessionToken**  | The opaque string this template persists to represent "signed in" — shape (JWT, opaque id, …) is entirely up to your backend. |
