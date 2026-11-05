# Flutter Bedrock — Documentation

Engineering documentation for the **Flutter Bedrock** Flutter starter. Jump to
whichever doc covers the concern you're working on — they're grouped below,
not meant to be read start-to-front.

This template ships **no backend**. Every doc that touches a network/auth/RBAC
concern is explicit about what's a real, wired-up mechanism versus a
documented extension point you fill in once you have a backend — see
[01 · Overview](01-overview.md) for the full list.

## Foundations

| #   | Document | What it covers |
| --- | -------- | --------------- |
| 01 | [Overview](01-overview.md) | What's included, tech stack, design goals, the "no backend" principle, glossary |
| 02 | [Architecture](02-architecture.md) | Feature-first + layered design, DI boundary, data flow, folder map |

## Core toolkit (`lib/core/`)

| #   | Document | What it covers |
| --- | -------- | --------------- |
| 03 | [Core Infrastructure](03-core-infrastructure.md) | `Result`, errors, config/flavors, logging, DI, localization |
| 04 | [Networking & API](04-networking-and-api.md) | Dio, `BaseApi`, interceptors, error mapping, media URLs — and where to wire your own backend |
| 05 | [Local Persistence](05-local-persistence.md) | Secure storage, key-value store, Drift (SQLite) — what's actually wired up vs. scaffolded |
| 06 | [Security & Auth](06-security-and-auth.md) | Session lifecycle, `RoleGate`, route guards, biometric re-login — token/RBAC shape is yours to define |

## Building features

| #   | Document | What it covers |
| --- | -------- | --------------- |
| 07 | [Features](07-features.md) | The feature-slice anatomy, `_template`, the add-a-feature flow |
| 08 | [Testing](08-testing.md) | Screen tests with faked repos (no login/network), the harness, patterns, running |

## UI & theming

| #   | Document | What it covers |
| --- | -------- | --------------- |
| 09 | [Theme System](09-theme-system.md) | Tokens, `ThemeExtension`s, `AppTone`/`AppShape`, theme worlds (`AppColorScheme`), motion vocabulary |
| 10 | [Widget Catalog](10-widget-catalog.md) | A navigable tour of `shared/widgets` — what each one wraps, when to reach for it |
| 11 | [UI Conventions](11-ui-conventions.md) | Screen composition, component-first colocation, `AppCard`, dialog/sheet chrome, Do/Don't |
| 14 | [Skeleton Loading](14-skeleton-loading.md) | Loading-placeholder philosophy (skeleton = real widget + sample data via `skeletonizer`), the three patterns, Do/Don't |

## Operations

| #   | Document | What it covers |
| --- | -------- | --------------- |
| 12 | [Developer Guide](12-developer-guide.md) | Setup, flavors, code-gen, dependency pins, troubleshooting |
| 13 | [Deployment](13-deployment.md) | Build/release process, flavors, environment config, adding Firebase for push |
| 15 | [CI/CD](15-ci-cd.md) | GitHub Actions pipeline, the native toolchain contract, signing secrets, release tagging |
|    | [CI secrets](ci-secrets/README.md) | Step-by-step "how do I get this value" for every CI secret/variable |

## Quick links

- **Run the app:** `flutter run -t lib/main_dev.dart`
- **Run tests:** `flutter test` (see [08-testing.md](08-testing.md))
- **Code-gen:** `dart run build_runner watch -d`
- **Feature template:** [`lib/features/_template/`](../lib/features/_template/README.md)
- **Project README:** [`../README.md`](../README.md)
- **Agent operating guide:** [`../CLAUDE.md`](../CLAUDE.md)

## Conventions used in these docs

- File references are clickable and relative to the repo root, e.g.
  [`lib/core/result/result.dart`](../lib/core/result/result.dart).
- "Controller" = a Riverpod `Notifier`/`AsyncNotifier`. "Repository" = the
  data-access abstraction. "Service" = a long-lived singleton in GetIt.
