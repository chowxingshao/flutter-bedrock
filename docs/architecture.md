# Architecture

Flutter Bedrock is feature-first with lightweight inward dependencies.

- `lib/app`: composition, router, shell and preferences. This is where app-specific capability and navigation decisions belong.
- `lib/core`: config, DI, Result/errors, network, storage, logging, session and optional native integrations. Core must not import features/demo/catalog.
- `lib/shared`: semantic theme, tokens, reusable widgets and utilities. Prefer Flutter built-ins themed centrally; wrappers express stable shared behavior.
- `lib/features`: domain contracts/entities, data mapping/repositories, presentation controllers/screens. Features do not import another feature's data/domain layer.
- `lib/demo`: deterministic sample API behavior. Injected through Dio, never a core dependency.
- `lib/debug`: the dev/staging-only debug drawer. Only `lib/app/app.dart`, `lib/bootstrap.dart` and `lib/app/composition/` may import it, and `debugToolsAvailable` compiles it out of prod ([debug drawer](debug-drawer.md)).
- `lib/catalog`: standalone mobile component playground.
- `packages/bedrock_api`: generated transport contract, separate from domain entities.

Data flow: widget → Riverpod controller → domain repository → data adapter → shared transport → Result → UI state. Generated transport models stop at the data boundary. Controllers may expose AsyncError by throwing a typed AppException inside provider execution; repositories return Result rather than leaking network exceptions.

GetIt owns long-lived infrastructure. Riverpod exposes services/state and supports test overrides. Widgets use providers rather than GetIt. Optional services are registered explicitly based on validated configuration. A disabled service is not initialized; accessing its optional provider without enabling it is a composition error.

The optional Drift database is app-owned (`lib/app/database/`) and composed in bootstrap; each feature owns its tables and DAO under `data/local/`. Core holds only `FreshnessPolicy`, `Cached`/`CachedPage`, the list cache hook and session-end hooks ([local persistence](local-persistence.md#database-drift)).

Items demonstrates list/search/filter/page and CRUD, with a local read cache when the database is enabled. The initial route is public. Demo authentication can enforce writes at the mock backend; real backend authorization remains authoritative. The catalog has a separate entry point and no application service bootstrap.

Run `dart run tool/check_architecture.dart`. See [starting a project](starting-a-project.md), [optional capabilities](optional-capabilities.md), and [API/mocks](api-and-mocks.md).
