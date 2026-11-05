# Flutter Bedrock design

Status: approved by the user on 2026-11-05. Implementation planning follows this design.

## Intent and agreed direction

Turn the existing Flutter template into Flutter Bedrock: a neutral, complete starting point for Android and iOS applications. Preserve useful foundations while removing assumptions inherited from GMA Mobile. React Bedrock, available locally at `C:/Users/user/Desktop/JackyProject/Frontend-Template/react-bedrock`, is the reference for completeness, customization, and onboarding; its web architecture is not a requirement for Flutter.

The user selected an existing-template refactor over a clean rebuild and explicitly requires Android/iOS only, with no web support. The repository URL is `https://github.com/chowxingshao/flutter-bedrock.git`, and the repository should be usable through GitHub's template mechanism.

## Approaches

1. Refactor in place (selected): retain working infrastructure, neutralize defaults, and add missing end-to-end examples and tooling. Requires carefully auditing existing behavior and docs, but preserves tested work.
2. Rebuild from a minimal Flutter application: creates a cleaner initial separation but repeats existing infrastructure and native build work. Not selected.

## Goals and completion criteria

- A new developer can create a repository, rename the application, run it without credentials or a backend, customize its look, and replace the example using a single documented path.
- All active source, assets, native configuration, fixtures, documentation, and rules are audited for GMA-specific names, workflows, branding, and hidden assumptions. Historical git commits are not rewritten.
- Android and iOS use neutral application identifiers and Flutter Bedrock display names. Dart package name is `flutter_bedrock`; repository name is `flutter-bedrock`. Renaming a downstream project covers imports, native identifiers, storage keys, environment configuration, icons, and tests.
- Items demonstrates list/detail/create/edit/delete, search, filtering, pagination, validation, permission failures, and loading/empty/error/retry states through the real application layers.
- A finite, documented component inventory covers the current library, Flutter's applicable Material controls, and React Bedrock equivalents useful on mobile. Every inventory entry is implemented, deliberately mapped to a themed built-in, or explicitly excluded with a mobile-specific reason. No claim of supporting every conceivable widget.
- Light/dark/system appearance, localization, accessibility, API generation, scaffolding, native delivery, and their documentation are validated together.

## Non-goals and anti-goals

No Flutter web or desktop targets, browser component catalog, nginx deployment, production backend, real authentication provider, or mandatory Firebase setup. Do not port cookies, DOM behavior, CSS, or browser tooling literally. Do not turn the starter into another branded demo application or require project-specific navigation, font pickers, onboarding, messaging, or notification workflows.

## Architecture and optional capabilities

Keep feature-first layers, Riverpod state, GetIt service composition, go_router, Dio, Result/error mapping, logging, flavors, localization, and existing useful shared controls. Avoid unrelated dependency or SDK upgrades. Resolve contradictions in source/docs against the installed toolchain before changing version pins.

Use the app composition root to select implementations and register optional capabilities. Core infrastructure must not depend on Items or assume a particular business feature. Keep feature boundaries enforceable by a repository check.

Builder proposal: the default app contains Items and a small Settings screen. A separate mobile catalog entry point demonstrates components. Do not force sign-in before using Items. Retain authentication as a removable reference with a deterministic demo strategy, session restoration, route/permission guard examples, logout, and a clearly documented real-backend adapter. No placeholder that silently pretends to perform real authentication. Production configuration must explicitly select a real strategy or disable protected demo functionality.

Push/Firebase, biometrics, Drift persistence, media picking, and specialized messaging UI are optional integrations. Keep reusable implementations where useful, isolate registrations and native setup, document dependencies/permissions and removal, and remove GMA-specific behavior. Disabled integrations must not initialize or prompt for permissions. Do not swallow arbitrary initialization errors to decide whether a capability is enabled. Package dependencies may remain where compilation requires them; document removal rather than claiming a runtime flag removes binary dependencies.

## Reference Items feature and mock transport

Items is an intentionally removable feature with domain entity/repository, data mapping/source/repository implementation, controller state, routes, and screens. Fields are neutral: identifier, name, description, status, and timestamps. Define a small sample API contract with explicit pagination/filtering/error envelopes; these are example-contract choices, not universal core types.

Builder proposal: use a deterministic in-process mock Dio transport, shared by hand-written and generated clients, so physical devices and simulators require no companion server. Demonstrate success, latency, field errors, unauthorized/forbidden, not found, conflict, and server failure using controlled fixtures. Mock mutations persist for the running demo session; resetting/restarting restores fixtures. Tests can reset state. No runtime internet dependency for mock behavior.

Mocks are enabled explicitly for development/demo configuration and disabled for production. Production must fail clearly if required real configuration is absent; never silently fall back to demo data. Keep secrets out of bundled environment files and logs.

## Styling, appearance, and component catalog

Use one discoverable brand configuration backed by semantic tokens and ThemeData/ThemeExtension. Central controls cover light/dark semantic colors, typography, radius/shape, border widths, spacing, density/control sizes, elevation, focus indication, icons, and motion. Define precedence: brand defaults, component defaults, then documented instance overrides. Preserve minimum touch targets when density changes.

Default to platform/system fonts with no runtime font downloads. Custom bundled fonts are a documented opt-in. Replace theme-world and curated-font selection as default product UI with system/light/dark preference; alternate brands and typography belong in the catalog. Apps may fix a theme or omit Settings entirely without changing core infrastructure.

Inventory groups: actions; text and numeric/password/search inputs; checkbox/radio/switch/select/multi-select/autocomplete; date/time/range selection; sliders; chips/badges/avatars; cards/tiles/sections/dividers; app bars, tabs, bottom navigation, drawer/rail where mobile layouts justify them, and floating actions; dialogs, sheets, menus, tooltips; snackbars/banners/toasts; progress/skeleton/loading/error/empty states; refresh/pagination; expandable sections, tables suitable for mobile, and attachment controls. Audit specialized widgets separately. Charts and rich editors are documented extensions unless the parity audit reveals an existing reusable implementation worth keeping.

Prefer themed Flutter built-ins and thin wrappers. Remove blanket bans motivated by the old product, including the no-FAB rule. Preserve consistent semantic icon access while making the icon set replaceable. Controls must cover relevant size/tone/variant/shape/state combinations without inventing meaningless variants.

Builder proposal: use a dedicated Flutter mobile catalog application entry point, with a maintained Flutter catalog package if compatible with existing SDK/dependency pins; otherwise build a small local catalog. It must run on Android/iOS, expose interactive controls, show tokens and variants, and support light/dark, locale, text scaling, disabled/error/loading/focus states and reduced motion. No web artifacts or browser service. Package choice is left to compatibility investigation during planning.

## Localization and accessibility

Retain gen-l10n and existing English/Malay/Chinese examples, with English fallback and configurable supported/default locales. Localize app, example, validation, mock error, accessibility, and catalog labels; document adding/removing a locale and locale-aware dates/numbers/currency. Support RTL behavior through layout direction and a verification case without promising an untranslated language.

Verify semantics, labels, focus traversal, screen reader behavior, scalable text, contrast, touch targets, platform back navigation, safe areas, keyboard avoidance, and reduced motion. Golden tests supplement behavioral checks; they are not accessibility proof.

## API generation and developer tooling

Commit a local OpenAPI sample for Items and demo auth, generation configuration, and generated Dart output in a clearly owned directory. Select a maintained generator compatible with the repository's pins during planning. Generated code must use the shared configured Dio transport and existing error/auth policy rather than a second network stack. Keep domain types distinct from generated contract models. Verify regeneration is deterministic and generated-client calls work with mocks. Developers can use hand-written repositories without adopting OpenAPI generation.

Provide documented Dart tooling for feature/component scaffolding and project identity setup. Generators validate names, refuse accidental overwrites, emit localized/testable examples, and report remaining registrations. Rename tooling offers a dry run and validates native/package identifiers; no blanket text replacement of generated files or unrelated content.

Docker has no application-serving role. Builder proposal: omit it from the default developer path; include it only if generation benefits from a pinned container, with a documented native alternative. Docker cannot replace Xcode/macOS for iOS builds or host emulator/device setup. Record this deliberate difference from React Bedrock in the parity guide.

## Repository, documentation, and delivery

Update the origin URL to the user-supplied repository; verify access before any remote write. Enable GitHub's template-repository setting when authenticated repository permissions allow it. Do not create a replacement remote repository or rewrite history to work around missing access. No push or release is implied by design approval.

Provide README quick start and focused guides: starting a project, architecture, optional capabilities/removal, customization/tokens, widget catalog, Items/feature creation, API/mocks/codegen, auth/security, localization, testing/accessibility, native environments/signing/release, and contributing. Rewrite agent rules to match the neutral template. Include a React-to-Flutter parity table explaining equivalents and exclusions.

The new-project guide covers GitHub Use this template versus history-preserving clone/upstream, baseline checks, app/package/bundle identifiers, icons, branding, languages, backend/auth, removing demo/catalog/optional integrations, signing, secrets, first release, and future template updates. Commands must work on Windows and macOS or clearly identify host-specific steps. Remove unsupported web scaffolding and claims.

Retain and adapt native-contract diagnostics, no-secret CI checks, analysis/tests/codegen checks, Android build validation, and macOS iOS validation. Add architecture, localization, generated-output drift, and scaffolding/rename verification where meaningful. Review dependency/security automation and PR templates against React Bedrock; include platform-appropriate equivalents. Release signing and distribution remain explicitly configured integrations.

## Validation and delivery boundaries

Capture baseline failures before implementation. Acceptance includes clean format/analyze, unit/widget tests for infrastructure and feature behavior, mock/generated-client integration, generator smoke checks, native-contract checks, Android debug build, and iOS build/test checks on macOS when available. Add mobile integration coverage for CRUD, navigation, appearance, localization, validation and auth permission flows. Visually inspect representative catalog controls and Items in both appearances and large text.

Report unavailable devices, macOS, credentials, or remote permissions honestly; do not label those checks passed. Windows can validate Dart/Flutter and Android but cannot prove an iOS build. Completion requires an explicit status for each acceptance check and a removal walkthrough that leaves a coherent application.

## Builder decisions and remaining approval

The architecture, mock approach, default landing experience, optional integration strategy, catalog packaging fallback, and Docker omission above are proposals made by the assistant, not decisions already approved by the user. Exact compatible packages, file decomposition, generation commands, and implementation order belong in the subsequent plan. Obtain user approval of this design before implementing.
