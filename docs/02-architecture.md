# 02 · Architecture

## The big picture

This template uses **feature-first organization** layered with a **lite Clean
Architecture** inside each feature, plus the **Repository pattern** for data
access. Cross-cutting concerns live in `core/`; the design system lives in
`shared/`.

```
┌─────────────────────────────────────────────────────────────┐
│                        Presentation                           │
│  Screens / Widgets  ──watch──►  Controllers (@riverpod)       │
│        (Flutter, ConsumerWidget)        │                     │
└─────────────────────────────────────────┼─────────────────────┘
                                           │ calls (returns Result<T>)
┌──────────────────────────────────────────▼────────────────────┐
│                          Domain                                │
│   Entities  ◄────────────  Repository (abstract interface)     │
│   (plain Dart)                                                 │
└──────────────────────────────────────────┬─────────────────────┘
                                            │ implemented by
┌───────────────────────────────────────────▼───────────────────┐
│                           Data                                 │
│   RepositoryImpl ──► RemoteDataSource (BaseApi) ──► your API    │
│        │             LocalDataSource (Drift / prefs)           │
│        └──► maps DTO → Entity, returns Result<Entity>          │
└────────────────────────────────────────────────────────────────┘
```

**Dependency rule:** dependencies point *inward*. `presentation → domain ← data`.
The domain layer imports nothing from `data` or `presentation`. This keeps
business contracts stable and the layers independently testable.

## Folder map

```
lib/
├── main.dart                     # default entry point (→ dev flavor)
├── main_dev.dart / main_staging.dart / main_prod.dart
├── bootstrap.dart                # guarded init: env, DI, error handlers, session
│
├── app/                          # the application shell
│   ├── app.dart                  # root MaterialApp.router
│   ├── observers/                # Riverpod ProviderObserver → Talker
│   ├── router/                   # GoRouter config, routes, guards
│   ├── screens/                  # shell screens (splash, home, settings)
│   └── shell/                    # authenticated bottom-nav shell (StatefulShellRoute host)
│
├── core/                         # cross-cutting infrastructure (no UI)
│   ├── config/                   # Env, Flavor
│   ├── di/                       # GetIt injector + Riverpod providers
│   ├── error/                    # AppException, error mapper
│   ├── localization/             # LocaleController
│   ├── logging/                  # AppLogger (Talker)
│   ├── navigation/                # PushBackController (double-back-to-exit bookkeeping)
│   ├── network/                  # Dio client, BaseApi, interceptors
│   ├── notifications/            # Push notifications (Firebase, opt-in — see below)
│   ├── result/                   # Result<T>
│   ├── security/                 # BiometricService
│   ├── session/                  # SessionManager, CurrentUser, CredentialStore
│   ├── storage/                  # SecureStorage, KeyValueStore, AppDatabase
│   └── utils/                    # typedefs
│
├── shared/                       # design system + reusable widgets
│   ├── theme/                    # colors, spacing, typography, ThemeData
│   ├── widgets/                  # AppButton, AppTextField, AppScaffold, …
│   ├── utils/                    # haptics, media pick/open/export, relative time
│   └── extensions/               # BuildContext helpers
│
├── features/                     # one folder per feature
│   ├── _template/                 # reference slice — copy to start a feature
│   └── auth/                      # UI scaffolding only — see below
│
└── l10n/                         # .arb translation files (+ generated/)
```

This template ships **no backend and no domain-specific business features**.
`features/` holds only `_template/` (the copy-this-to-start-a-feature
scaffold — see [07 · Features](07-features.md)) and `auth/` (login /
forgot-password / otp / reset-password **screens only** — no auth
repository, data source, DTOs, or controller, and no sign-up). The login
screen's submit is a documented placeholder that calls
`sessionManager.markAuthenticated(...)` directly with a placeholder
`CurrentUser`, so the splash → login → shell guard flow runs end-to-end with
no backend wired up. See [06 · Security & Auth](06-security-and-auth.md).

> **Not included in this template:** a shared cross-feature domain kernel
> (`shared/domain/`), a hand-rolled drawer/side-nav
> (`shared/widgets/layouts/app_drawer/`), and cursor-based pagination
> (`core/pagination/`, `app_paged_list_view`). These existed in the app this
> template was derived from, where multiple real feature slices needed to
> share domain enums and page long lists; add them back if and when your own
> features need the same. See [05 · Local Persistence](05-local-persistence.md)
> and [10 · Widget Catalog](10-widget-catalog.md) for what remains.

## State management & dependency injection

Two systems work together with a clear boundary:

### GetIt — owns *services*
Long-lived singletons created once at bootstrap: `Env`, `AppLogger`,
`SecureStorage`, `AppDatabase`, `KeyValueStore`, `SessionManager`,
`CredentialStore`, `BiometricService`, `Dio`, `BaseApi`,
`PushNotificationService`, and (later) feature repositories. Registered in
[`lib/core/di/injector.dart`](../lib/core/di/injector.dart) — order matters
(storage → session → Dio → BaseApi).

### Riverpod — owns *state* and *exposure*
- Exposes the GetIt services to the widget tree via thin `Provider`s in
  [`lib/core/di/providers.dart`](../lib/core/di/providers.dart)
  (`sessionManagerProvider`, `baseApiProvider`, `keyValueStoreProvider`, …).
- Holds all UI/async state via code-generated `@riverpod` controllers
  (`LocaleController`, `LoadingController`, `ColorSchemeController`,
  `FontController`, feature controllers).

> **Rule:** Widgets and controllers depend on **Riverpod providers**, never on
> `getIt` directly. This keeps the UI decoupled and overridable in tests via
> `ProviderScope(overrides: [...])`.

Why both? GetIt is a fast, simple service locator for "wiring"; Riverpod is the
reactive state layer with first-class testing/override support. Using each for
what it's best at avoids forcing infrastructure construction into providers
while keeping UI state reactive.

## Error handling philosophy

**No exceptions cross layer boundaries.** Instead:

1. The network layer catches `DioException` and maps it to a typed
   [`AppException`](../lib/core/error/app_exception.dart) (sealed). The
   mapper makes no assumption about your backend's error-body shape — it
   maps by HTTP status code and tries a few common JSON conventions, so adjust
   it to your API's actual contract.
2. `BaseApi` and repositories return [`Result<T>`](../lib/core/result/result.dart)
   = `Success<T>` | `Failure<T>`.
3. Controllers convert a `Result.failure` into an `AsyncError` (by rethrowing
   the `AppException`), so the UI renders it via `AppErrorView`.
4. Truly *unexpected* errors (bugs) are caught by the global handlers in
   `bootstrap.dart` and routed to the logger — never a raw red screen.

See [04 · Networking & API](04-networking-and-api.md) for the full flow.

## App startup sequence

[`bootstrap.dart`](../lib/bootstrap.dart) runs everything inside
`runZonedGuarded`:

1. `WidgetsFlutterBinding.ensureInitialized()`
2. Set the default `flutter_animate` duration/curve and edge-to-edge system UI.
3. `Firebase.initializeApp()` wrapped in `try`/`catch` — push is **opt-in**;
   the app runs fine with no Firebase config at all (see below).
4. `Env.load(flavor)` — read the flavor's `.env`, then `configureDependencies(env)`
   builds the GetIt graph.
5. Mirror the resolved API base URL into `KeyValueStore` so the FCM background
   isolate (which never loads `Env`) can still build requests for a
   notification action.
6. Install `FlutterError.onError` + `PlatformDispatcher.onError` → `AppLogger`.
7. `SessionManager.restore()` — load any persisted session token before the
   first frame.
8. `runApp(ProviderScope(observers: [...], child: App()))`.

Then [`app/app.dart`](../lib/app/app.dart) builds `MaterialApp.router`, wiring
theme (`ColorSchemeController` + `FontController` — a selectable theme world,
not a light/dark toggle), locale (`LocaleController`), the router, the global
`LoadingOverlay`, and the skeleton-loading scope.

## Navigation

[`app/router/app_router.dart`](../lib/app/router/app_router.dart) exposes a
`goRouterProvider`. Its `refreshListenable` merges `SessionManager` with a
`SplashGate` (so the splash intro plays out even when the session resolves
near-instantly); [`route_guards.dart`](../lib/app/router/route_guards.dart)'s
`guardRedirect` re-runs on every change and redirects between the public auth
routes and the authenticated area automatically. Route paths/names are
constants in [`routes.dart`](../lib/app/router/routes.dart).

The authenticated area is a `StatefulShellRoute` (two branches: Home,
Settings) hosted by [`app/shell/main_shell.dart`](../lib/app/shell/main_shell.dart),
which renders `AppBottomNavigationBar` — a thin wrapper over Flutter's
built-in `NavigationBar`, no drawer, no raised center action. Screens pushed
over the shell (e.g. the `_template` example) cover the bottom bar. A
`PushBackRouteObserver` (`core/navigation/`) feeds `AppDoubleBackToExit`.

## Why this scales

- **Adding a feature** never touches `core/` — you copy `_template`, add a
  route, and register a repository. See [07 · Features](07-features.md).
- **Swapping an implementation** (e.g. a new cache strategy) happens behind the
  repository interface; callers don't change.
- **Testing** is mechanical: override a provider with a fake, assert on `Result`.
