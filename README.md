# Flutter Bedrock

A reusable Flutter starter template: feature-first + lite Clean Architecture,
GetIt+Riverpod DI, `Result<T>` error handling, `BaseApi`/Dio networking, a
Talker logging stack, a three-flavor bootstrap, a full theme-token +
shared-widget design system, a motion system, Skeletonizer loading, l10n
(en/ms/zh), and a `_template` feature scaffold to copy for new features.

**It ships no backend.** Auth is UI scaffolding only (login / forgot-password
/ otp / reset-password screens, no sign-up, no auth repository) — the login
screen's submit is a documented placeholder (`// TODO: call your backend`)
that flips the local session so the app still demonstrates the full
splash → login → shell guard flow. Every backend-contract point (HTTP
endpoints, DTO shapes, the token/refresh model, RBAC role values, push device
registration) is either dropped or left as a clearly-documented extension
point — see [docs/01-overview.md](docs/01-overview.md).

UI conventions (see [docs/11](docs/11-ui-conventions.md)): screens use
`AppScaffold` with its standard padding; primary actions live in the app bar
(no FABs); rows are `AppCard`/`AppCardTile`; status/type pills are `AppChip`;
dialogs/sheets use the shared overlay chrome.

## Tech stack

| Concern            | Choice                                                  |
| ------------------ | -------------------------------------------------------- |
| State management   | Riverpod **+ code-gen** (`@riverpod`)                     |
| DI                 | GetIt (services) + Riverpod (state/exposure)              |
| Routing            | go_router (with auth-aware redirects)                     |
| Networking         | Dio + interceptors, behind a `BaseApi` abstraction        |
| Models / codegen   | Freezed + json_serializable                                |
| Local persistence  | Drift (SQLite) · shared_preferences · secure_storage      |
| Errors             | sealed `AppException` + `Result<T>` (no thrown errors)     |
| Logging            | Talker (logs + Dio + Riverpod in one timeline)             |
| Localization       | gen-l10n — English, Bahasa Malaysia, Chinese               |
| Config             | `.env` per flavor (dev / staging / prod)                   |
| Push (optional)    | Firebase Cloud Messaging, opt-in and guarded                |
| Lints              | very_good_analysis                                          |

> **Note on package versions:** Flutter 3.44.6 pins `meta 1.18.0`, which caps
> `analyzer` at 9.x. Several codegen packages are therefore held one minor
> behind their absolute latest (`riverpod_generator 4.0.3`, `drift 2.31`,
> `flutter_riverpod 3.2.1`) so the toolchain resolves cleanly. Don't bump a
> single codegen dep alone — see
> [docs/12-developer-guide.md](docs/12-developer-guide.md).

## Project layout

```
lib/
├── main.dart / main_dev.dart / main_staging.dart / main_prod.dart  # entry points
├── bootstrap.dart                # guarded init: env, DI, error handlers, session
├── app/                          # MaterialApp, router, provider observer, shell screens
├── core/                         # cross-cutting infra (see below)
├── shared/                       # design system (theme tokens) + reusable widgets
├── features/                     # one folder per feature (data/domain/presentation)
│   ├── auth/                     # UI scaffolding only — no backend calls wired up
│   └── _template/                # copy this to start a feature (see its README)
└── l10n/                         # .arb translations (+ generated/)
```

`core/` holds: `config` (Env/Flavor), `result` (`Result<T>`), `error`
(`AppException` + mapper), `network` (Dio client, `BaseApi`, interceptors),
`storage` (secure / key-value / Drift), `session` (`SessionManager`,
`CurrentUser`), `logging` (`AppLogger`), `localization` (`LocaleController`),
`notifications` (guarded push), `di` (GetIt injector + Riverpod providers).

## Running

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs   # codegen (freezed/json/riverpod/drift)
flutter gen-l10n                                            # localization sources

flutter run -t lib/main_dev.dart        # development
flutter run -t lib/main_staging.dart    # staging
flutter run -t lib/main_prod.dart --release   # production
```

During active development, keep codegen running: `dart run build_runner watch -d`.

Environment values live in `.env.dev`, `.env.staging`, `.env.prod` (committed,
non-secret placeholders). Copy `.env.example` and point `API_BASE_URL` at your
own backend once you have one.

The app boots straight to a splash screen, the router guard redirects to
**login** (placeholder sign-in, no backend call), and from there into a
2-tab shell (Home + Settings). Settings demonstrates live theme-world / font /
language switching and sign-out, wired from day one.

## Testing

```bash
flutter analyze
dart run tool/check_material_icons.dart
flutter test
```

## Adding a feature

1. `cp -r lib/features/_template lib/features/<feature>`; rename `Example*`.
2. Define entity + abstract repository (`domain/`).
3. DTOs + remote data source (`BaseApi`) + repository impl (`data/`); add
   endpoints to `core/network/api_endpoints.dart`.
4. `@riverpod` controller + `ConsumerWidget` screen (`presentation/`); reuse
   `AppErrorView`/`AppEmptyState`.
5. Register the repo in `injector.dart` (or compose in a provider, as
   `lib/features/_template/presentation/controllers/example_controller.dart`
   does).
6. Add a route in `app/router/routes.dart` + `app_router.dart`.
7. `build_runner`, then test (mock the repo, override the provider).

Full walkthrough: [docs/07-features.md](docs/07-features.md) and
[lib/features/_template/README.md](lib/features/_template/README.md). See
[docs/README.md](docs/README.md) for the full documentation index, and
[CLAUDE.md](CLAUDE.md) for the agent-facing operating rules.
