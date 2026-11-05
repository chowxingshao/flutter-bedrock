# CLAUDE.md — agent guide for flutter_bedrock

Guidance for AI agents (and humans) working in this repository. Read this
first; it's a lean operating manual — depth lives in [`docs/`](docs/README.md).

## What this is

A reusable **Flutter starter template**: feature-first + lite Clean
Architecture, GetIt+Riverpod DI, `Result<T>` error handling, `BaseApi`/Dio
networking, a Talker logging stack, a three-flavor bootstrap, a full
theme-token + shared-widget design system, a motion system, Skeletonizer
loading, l10n (en/ms/zh), and a `_template` feature scaffold to copy for new
features.

**It ships no backend.** Auth is UI scaffolding only (login/forgot-password/
otp/reset-password screens, no sign-up, no auth repository) — the login
screen's submit is a documented placeholder (`// TODO: call your backend`)
that flips the local session so the app still demonstrates the full
splash → login → shell guard flow. Every backend-contract point (HTTP
endpoints, DTO shapes, the token/refresh model, RBAC role values, pagination,
push device registration) is either dropped or left as a clearly-documented
extension point — see [docs/01-overview.md](docs/01-overview.md). New features
start by copying `lib/features/_template/` — see
[docs/07-features.md](docs/07-features.md).

## Golden rules (non-negotiable)

- **Changelog every change** → [`CHANGELOG.md`](CHANGELOG.md) (repo root):
  date+time and a user-facing description of what changed.
- **Localize all strings** → `.arb` + `context.l10n.x`, never a hard-coded
  string. Run `flutter gen-l10n` after editing `app_en`/`app_ms`/`app_zh.arb`.
- **Icons via `AppIcon` + the semantic catalog** (`AppIcons.x` /
  `AppImages.x`) — never a raw `HugeIcons.*` glyph or Material `Icon`. Run
  `dart run tool/check_material_icons.dart` — it fails the build on any
  violation.
- **`flutter analyze` must stay clean.** Run codegen after any
  `@freezed`/`@JsonSerializable`/`@riverpod`/Drift-table edit.
- **Built-in first for shared widgets.** Before adding or reworking anything
  in `lib/shared/widgets`, check whether a themed Flutter built-in can do the
  job — built-ins restyle centrally from `theme_data/`, a hand-rolled widget
  doesn't. Only custom-build when no built-in fits, and note why. The bottom
  nav (`AppBottomNavigationBar`) is itself a thin wrapper over Flutter's
  built-in `NavigationBar` — no hand-rolled custom nav, no drawer. See
  [docs/09](docs/09-theme-system.md) / [docs/10](docs/10-widget-catalog.md).
- **Never hand-draw a loading skeleton.** A skeleton renders the *real*
  widget with sample data under `Skeletonizer` (`skeletonizer` package) —
  never a parallel `Container`/`SizedBox` copy of the card's layout. Use
  `AppCardTileSkeleton` for tile-shaped cards; for anything bespoke, render
  the real widget with a hard-coded sample entity wrapped in `Skeletonizer`.
  Hand-built `Bone` layouts are a narrow fallback only for a private widget
  or one that reads a provider on build. See
  [docs/14](docs/14-skeleton-loading.md).
- **The native toolchain contract lives in `tool/native_contract.json`.**
  Gradle, AGP, Kotlin, JDK, minSdk, Java target, desugar, the iOS deployment
  target and Swift version are pinned there, and
  `dart run tool/check_native_config.dart` fails the build on any drift. On a
  deliberate upgrade, edit that file and the native file it points at **in
  the same commit**. The Flutter SDK version is pinned separately in
  `.flutter-version`. See [docs/15](docs/15-ci-cd.md).
- `Result<T>` everywhere — never throw across layers.
- Riverpod providers in widgets/controllers — never `getIt` directly in UI.
- `BaseApi`, never raw `Dio` (`postMultipart`/`putMultipart` for uploads —
  don't hand-roll `FormData`).
- `AppScaffold`, never a bare `Scaffold`, for feature screens.
- **`AppButton` / `AppIconButton`, never a bare Material button** (`TextButton`,
  `FilledButton`, `OutlinedButton`, `ElevatedButton`, `IconButton`) — even an
  inline text link is `AppButton(variant: AppButtonVariant.text, size:
  AppSize.small, fullWidth: false)`, not a raw `TextButton`. This keeps every
  button on the shared press/tone/size system.
- **No `FloatingActionButton`** — primary actions go in the app bar.
- Theme tokens (`AppSpacing`/`AppRadius`/`context.appColors`/…) — never magic
  numbers or hard-coded colors.
- No cross-feature `data/`/`domain/` imports — collaborate via Riverpod
  providers or `go_router` navigation only (see
  [docs/02-architecture.md](docs/02-architecture.md)).

## Commands

```bash
flutter pub get
dart run build_runner watch -d        # codegen during dev (freezed/json/riverpod/drift)
flutter gen-l10n                      # localization
flutter analyze                       # must stay clean (very_good_analysis)
flutter run -t lib/main_dev.dart      # run (dev flavor)
flutter test                          # tests — runs normally, no workaround needed
dart run tool/doctor.dart             # is this machine set up correctly?
dart run tool/check_native_config.dart      # native pins vs native_contract.json
dart run tool/check_release_readiness.dart  # what a release build would produce
```

CI runs all of the above on every PR (`.github/workflows/ci.yml`) and is green
with zero repository secrets configured — see [docs/15](docs/15-ci-cd.md).

## Environment facts

- Flutter **3.44.6** / Dart **3.12.2**. The Flutter version is pinned in
  [`.flutter-version`](.flutter-version) — the single source of truth read by
  CI and `tool/doctor.dart`. Change it there, not here.
- ⚠️ **Dependency versions are deliberately pinned** one minor behind latest
  because Flutter pins `meta 1.18.0` (caps analyzer at 9.x). Do **not** bump a
  single codegen dep alone — `pub get` will fail. `custom_lint`/`riverpod_lint`
  are intentionally absent. See
  [docs/12-developer-guide.md](docs/12-developer-guide.md#dependency-version-constraints).
- Push (Firebase Cloud Messaging) is **opt-in and guarded**:
  `Firebase.initializeApp()` is wrapped in a try/catch in `bootstrap.dart`, so
  the app runs fine with no `google-services.json` /
  `GoogleService-Info.plist` at all. Add your own to enable push, and wire a
  device-registration endpoint (there is none in this template).

## Architecture in one screen

- **Feature-first + lite Clean Architecture.** Each feature = a slice with
  `data/` `domain/` `presentation/`, dependencies pointing inward. A feature
  must not import another feature's `data/`/`domain/` — cross-feature
  collaboration is providers or route navigation only. See
  [docs/02](docs/02-architecture.md).
- **DI boundary:** GetIt owns *services* (`lib/core/di/injector.dart`);
  Riverpod owns *state* + exposes services via providers
  (`lib/core/di/providers.dart`). Never use `getIt` directly in widgets.
- **No exceptions across layers.** Data sources/repos return `Result<T>`
  (`core/result`); controllers rethrow the `AppException` to become an
  `AsyncError`.
- **Networking:** all HTTP via `BaseApi` (`core/network`) — see
  [docs/04](docs/04-networking-and-api.md). This template ships no backend;
  `api_endpoints.dart` is an illustrative, minimal set to wire your own
  datasources to.
- **Auth/RBAC:** session state machine + route guard + `RoleGate` — see
  [docs/06](docs/06-security-and-auth.md). The token/refresh shape and role
  values are entirely up to your backend; there is no auth repository here.
- **Startup:** `bootstrap.dart` (runZonedGuarded → Env → DI → error handlers →
  session restore → runApp) then `app/app.dart` (`MaterialApp.router`).

```
lib/
├── bootstrap.dart, main*.dart      # entry points
├── app/        # MaterialApp, router (go_router), guards, observer, shell
├── core/       # config, di, error, result, network, storage, session, logging, localization
├── shared/     # theme tokens + reusable widgets + context extensions
├── features/   # auth (UI-only) + _template (copy this to start a real feature)
└── l10n/       # .arb files (+ generated/)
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
[lib/features/_template/README.md](lib/features/_template/README.md).

## Where to look

| Need                             | Doc                                                       |
| --------------------------------- | ---------------------------------------------------------- |
| Template overview, tech stack     | [01 · Overview](docs/01-overview.md)                       |
| Layered design, folder map, DI    | [02 · Architecture](docs/02-architecture.md)                |
| `Result`/error/config/DI/logging  | [03 · Core Infrastructure](docs/03-core-infrastructure.md) |
| HTTP / `BaseApi` / media URLs     | [04 · Networking & API](docs/04-networking-and-api.md)     |
| Storage (secure/prefs/Drift)      | [05 · Local Persistence](docs/05-local-persistence.md)     |
| Session / RBAC / route guards     | [06 · Security & Auth](docs/06-security-and-auth.md)       |
| Feature-slice anatomy, `_template`| [07 · Features](docs/07-features.md)                        |
| Screen tests, fakes, harness      | [08 · Testing](docs/08-testing.md)                          |
| Theme tokens, motion, haptics     | [09 · Theme System](docs/09-theme-system.md)                |
| What shared widget to reach for   | [10 · Widget Catalog](docs/10-widget-catalog.md)            |
| Screen composition, dialogs/sheets| [11 · UI Conventions](docs/11-ui-conventions.md)            |
| Loading skeletons/shimmer         | [14 · Skeleton Loading](docs/14-skeleton-loading.md)        |
| Setup, flavors, dependency pins   | [12 · Developer Guide](docs/12-developer-guide.md)          |
| Build/release process             | [13 · Deployment](docs/13-deployment.md)                    |
| CI, signing secrets, native pins  | [15 · CI/CD](docs/15-ci-cd.md)                        |

## Do / don't

- ✅ Keep `flutter analyze` clean; run codegen after annotation changes.
- ✅ Mirror existing patterns; reuse shared widgets and `core` abstractions.
- ✅ Reach for a Flutter built-in (themed via `theme_data/`) before hand-rolling
  a `shared/widgets` component.
- ✅ Update the relevant `docs/` page when you change architecture.
- ✅ Log every change in `CHANGELOG.md`, localize every string, run the icon
  check.
- ❌ Don't build a custom widget when a themeable built-in already does the
  job — it makes the design harder to change from `theme_data/`.
- ❌ Don't bump codegen deps individually (version-lock — see above).
- ❌ Don't throw across layers, use `getIt` in UI, or hard-code strings/colors.
- ❌ Don't import another feature's `data/`/`domain/` — providers or routes only.
