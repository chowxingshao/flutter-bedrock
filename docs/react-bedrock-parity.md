# React Bedrock parity

The local React Bedrock source is the reference for completeness, not a requirement to duplicate browser architecture.

| Capability | Flutter decision | Milestone |
| --- | --- | --- |
| Feature layers, state and DI | Retain Riverpod/GetIt/Result | 2 |
| Runtime environment validation | Add explicit mock/remote and capabilities | 2 |
| Tokens, icons, variants, light/dark | Adapt ThemeData and semantic extensions | 3 |
| Storybook | Native mobile component catalog | 4 |
| MSW | Deterministic in-process Dio mock adapter | 5 |
| OpenAPI/Orval | Generated Dio client using shared transport | 6 |
| Items CRUD | Native reference feature | 7 |
| Cookie session | Removable bearer/demo auth adapter | 8 |
| Forms and server errors | Shared controls plus typed field errors | 7 |
| Locale formatting | gen-l10n, intl; en/ms/zh | 3/10 |
| Scaffolding and project rename | Validated Dart CLI tools; generators wire routes and l10n and are verified in CI ([Generators](generators.md)) | 9 |
| Architectural lint | Import boundary check | 9 |
| Playwright/axe | Widget guideline checks and native integration tests | 10 |
| Docker/nginx | Excluded: no web application; optional generator container only | 6 |
| Browser storage/CSP | Native preferences, secure storage, native transport policy | 2/10 |
| Error reporting | Redacting AppLogger with pluggable LogTransport, opt-in via ENABLE_CRASH_REPORTING; Sentry/Crashlytics examples ([guide](error-handling-and-logging.md)) | 2/10, resilience |
| Error boundary | Release ErrorWidget.builder → AppBuildErrorView | resilience |
| Offline banner | connectivity_plus + reachability probe → onlineStatusProvider → AppOfflineBanner in AppScaffold | resilience |
| Query retry | Dio RetryInterceptor for GET/HEAD, opt-in elsewhere | resilience |
| TanStack Query | `PagedListController` + Riverpod families ([State and navigation](state-and-navigation.md)) | state and navigation |
| `useUrlState` | `UrlQueryCodec` + go_router query params | state and navigation |
| `useUnsavedChangesWarning` | `AppUnsavedChangesGuard` | state and navigation |
| Route guards | `lib/app/router/route_policy.dart` | state and navigation |
| Feature flags | Build-time `AppCapabilities`; typed remote config (`ConfigKey`, opt-in `ENABLE_REMOTE_CONFIG`) for feature values ([guide](product-services.md#remote-config)) | 2, product services |
| CI/dependency updates/PR templates | Retain and adapt existing GitHub workflows and Dependabot | 10 |
| Delivery | Android/iOS build/signing, no web/desktop | 10 |
| Starting a project/upstream updates | Dedicated guide and removal rehearsal | 10 |

See [validation evidence](superpowers/validation.md) for completed checks, adaptations and remaining platform verification.

Remaining gaps and their order: [React gap roadmap](superpowers/2026-12-01-react-gap-roadmap.md).
