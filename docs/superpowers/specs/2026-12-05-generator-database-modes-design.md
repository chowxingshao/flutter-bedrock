# Generator database modes — design

Sub-project 7 of the [React gap roadmap](../2026-12-01-react-gap-roadmap.md). Approved with the owner on 2026-12-05. It builds on sub-project 6 ([local database](2026-12-04-local-database-design.md)), whose Items read cache is the pattern `--cached` generates.

## Goal

Let `tool/generate.dart feature` scaffold features that use the local database:

1. `--cached`: today's list slice plus the Items read cache (stale-while-revalidate over a remote source).
2. `--local`: a device-only CRUD slice whose rows live only in SQLite.
3. Both modes make a complete schema change: tables, DAO, version bump, migration step, snapshot and schema test files, with no manual edits.
4. The race-sensitive cache logic exists once, in core, and Items uses it too.

## Decisions

| Question | Decision |
| --- | --- |
| `--local` scope | Full CRUD: list with search and paging, create/edit form, delete with confirmation, unsaved-changes guard. |
| `--local` rows at session end | Wiped like every other table (`keptOnWipe` stays empty). Docs say plainly that local rows are lost at sign-out. |
| `--local` with `ENABLE_DATABASE` off | The screens show a localized "not available" state; the repository returns a `Failure`. The generator's next steps say to turn the flag on in every env that ships the feature. |
| Where the cache logic lives | Approach A: extract the feature-agnostic half of `CachedItemRepository` into `ReadCache<T>` in core and refactor Items onto it; generated features are thin. (Rejected: B, copying the full Items pattern into each feature; C, JSON rows in one shared table, which reverses sub-project 6's typed-tables decision.) |
| `SavedDataBanner` | Promoted to `lib/shared/widgets/feedback/app_saved_data_banner.dart` as `AppSavedDataBanner`, because generated features must not import the Items demo. |
| Delivery | Branch `feat/generator-database-modes`, PR to `main` after the owner's go-ahead. |

Out of scope: offline writes or an outbox for `--cached`, a detail screen in any mode, per-user partitions, entity fields beyond `id`/`name` (plus timestamps for `--local`), adding a mode to an already-generated feature.

## 1. Command

```sh
dart run tool/generate.dart feature <plural> <singular>            # unchanged
dart run tool/generate.dart feature <plural> <singular> --cached
dart run tool/generate.dart feature <plural> <singular> --local
```

- The flag comes after the two names. `--cached` and `--local` exclude each other. Both flags, an unknown flag or a flag on `component` print the usage and exit 64.
- Plain `feature` output is byte-for-byte what it is today.
- Name validation is unchanged.

## 2. Shared read cache (core)

### `lib/core/storage/read_cache.dart`

No Drift import, so it obeys core's boundary next to `cached.dart` and `freshness.dart`.

```dart
typedef StoredRow<T> = ({T value, DateTime cachedAt});

/// What a feature's DAO implements for [ReadCache].
abstract interface class ReadCacheStore<T> {
  Future<CachedPage<T>?> readFirstPage(String queryKey);
  Future<void> saveFirstPage(String queryKey, PageSlice<T> slice, DateTime now);
  Future<StoredRow<T>?> readRow(String id);
  Stream<StoredRow<T>?> watchRow(String id);
  Future<void> saveRow(T value, DateTime now);
  Future<void> deleteRow(String id);
  Future<void> clearListOrders();
}

class ReadCache<T> {
  ReadCache({
    required ReadCacheStore<T> store,
    required FreshnessPolicy freshness,
    required int Function() generation,
    required String label,
    AppLogger? logger,
    DateTime Function()? now,
  });

  static String keyOf(Map<String, String> params);
  Future<CachedPage<T>?> readFirstPage(String key);
  Freshness freshnessOf(DateTime cachedAt);
  FutureResult<PageSlice<T>> list(String key, {required int page, required FutureResult<PageSlice<T>> Function() fetch});
  FutureResult<T> get(String id, {required FutureResult<T> Function() fetch});
  FutureResult<T> saved(FutureResult<T> Function() write);
  FutureResult<void> deleted(String id, FutureResult<void> Function() write);
  Stream<Cached<T>> watch(String id, {required FutureResult<T> Function() fetch});
}
```

Behavior, moved unchanged from `CachedItemRepository`:

- `keyOf`: the URL parameters sorted by key, each value `Uri.encodeQueryComponent`-encoded, joined with `&`.
- Generation guard: `generation()` is read before `fetch`/`write` runs; the store is written only if it is unchanged afterwards.
- A failing store write is logged and never fails the request. A failing read is logged and returns `null` (the caller uses the network).
- `list` stores only page 1, and only on `Success`.
- `get`: `Success` saves the row; `NotFoundException` deletes it; other failures leave it.
- `saved` (after create/update): saves the row and calls `clearListOrders`. `deleted`: deletes the row and calls `clearListOrders`.
- `watch`: the current state machine, line for line (a non-expired row is emitted at once; a fresh row skips the fetch; a failed fetch rides on the row as `revalidateError`, or with no usable row is the stream's one error, after which it ends; a 404 deletes the row).
- Logging: fixed messages `'$label cache read failed'` / `'$label cache write failed'`, context `{'errorType': '<runtimeType>'}` only, because SQLite errors carry cached content.

### Items refactor (behavior unchanged)

- `ItemsDao implements ReadCacheStore<Item>`: `readItem` → `readRow`, `watchItem` → `watchRow`, `saveItem` → `saveRow`, `deleteItem` → `deleteRow`; typedef `CachedItem` → `StoredRow<Item>`. DAO tests change only those names.
- `CachedItemRepository` keeps its public API (`cacheKey`, `readCachedFirstPage`, `freshness`, `watch`, `implements ItemRepository`) and delegates to `ReadCache<Item>(label: 'Items')`.
- `ItemsController`, the screens and the integration test are not changed beyond the banner import (§5).
- Proof: `test/features/items/cached_item_repository_test.dart` passes with no assertion changes; `test/core/storage/read_cache_test.dart` tests `ReadCache` with a fake store.

## 3. Templates

### Overlays

- `tool/templates/feature/` (base) is unchanged.
- `tool/templates/feature_cached/` and `tool/templates/feature_local/` mirror output paths. The base renders first; an overlay file at the same output path replaces it; new paths are added.
- A mode can drop base outputs through a list in code (`--local` drops `data/sample___plural___repository.dart` and the base repository test, which assumes the sample).
- New placeholders `{{singularCamel}}`, `{{singularKebab}}` and `{{pluralSentence}}` (e.g. `fieldNote`, `field-note`, `Field notes`); adding them leaves plain output unchanged. A leftover placeholder still fails generation.

### `--cached` (example `price_lists price_list`)

Base files stay unless listed.

| Output | Contents |
| --- | --- |
| `lib/features/price_lists/data/local/price_lists_tables.dart` | `PriceListRecords` (`id` text PK, `name`, `cachedAt`), `PriceListLists` (`queryKey` PK, `total`, `cachedAt`), `PriceListListEntries` (`queryKey` → lists, `position`, `itemId` → records, both FKs `onDelete: cascade`, PK `{queryKey, position}`) |
| `.../data/local/price_lists_dao.dart` | `@DriftAccessor` `PriceListsDao extends DatabaseAccessor<AppDatabase> with _$PriceListsDaoMixin implements ReadCacheStore<PriceList>`; `maxQueries = 20`, `keepFor = 7 days`, eviction as in `ItemsDao`. `part 'price_lists_dao.g.dart'` (build_runner output, committed). |
| `.../data/cached_price_lists_repository.dart` | `CachedPriceListsRepository implements PriceListsRepository`; `list` and `getById` through `ReadCache<PriceList>(label: 'Price lists')`; `cacheKey(query)` = `ReadCache.keyOf(PriceListsQuery.codec.encode(query))`; `readCachedFirstPage(query)`; `freshness`. |
| `.../presentation/price_lists_controller.dart` (replaces base) | `priceListsFreshnessProvider` (1 minute / 7 days). `priceListsRepositoryProvider`: `CachedPriceListsRepository` over `SamplePriceListsRepository` when `appDatabaseProvider` is non-null (generation from `sessionManagerProvider` when auth is on, else `0`, as Items does), otherwise the sample. The controller overrides `readCachedFirstPage` and `freshnessOf` like `ItemsController`. |
| `.../presentation/price_lists_screen.dart` (replaces base) | Base screen plus `AppSavedDataBanner(cachedAt: list.cachedAt, revalidateError: list.revalidateError, onRetry: controller.refresh)` above the rows. |
| `test/features/price_lists/price_lists_dao_test.dart` | In-memory `AppDatabase`: save/read a page, an empty page, replacing a page, eviction beyond 20 queries, pruning old unused rows, row read/watch/save/delete. |
| `.../cached_price_lists_repository_test.dart` | Fake remote: page 1 saved, page 2 not, cached page read back, failed refresh keeps rows, generation change drops the write, 404 deletes the row, read error falls back to null. |
| `.../price_lists_screen_test.dart` (replaces base) | Base cases plus the banner shown for cached data while offline, and hidden for network data. |

### `--local` (example `field_notes field_note`)

| Output | Contents |
| --- | --- |
| `lib/features/field_notes/domain/field_note.dart` (replaces base) | `FieldNote` (`String id`, `name`, `createdAt`, `updatedAt`); `FieldNoteDraft` (`name`); `fieldNoteNameMaxLength = 120`, shared by the repository and the form. |
| `.../domain/field_notes_repository.dart` (replaces base) | `list(query, page:, pageSize:)`, `getById`, `create(draft)`, `update(id, draft)`, `delete(id)`, all `FutureResult`. |
| `.../data/local/field_notes_table.dart` | `FieldNoteRecords`: `id` integer autoincrement, `name` text, `createdAt`, `updatedAt`. |
| `.../data/local/field_notes_dao.dart` | `FieldNotesDao`: `page(search, limit, offset)` (`name LIKE %term%` with `%`/`_` escaped, `updatedAt` desc then `id` desc), `count(search)`, `byId`, `add`, `rename`, `remove` (named so they do not clash with Drift's `update`/`delete`). |
| `.../data/local_field_notes_repository.dart` | `Result` over the DAO. Trimmed name empty or over 120 characters → `ValidationException` with a `name` error. Missing row or non-numeric id → `NotFoundException`. Any database error → logged (fixed message, error type only) and `Failure(UnknownException('Local storage failed.', code: 'LOCAL_STORAGE'))`, without the original error as `cause` (its text can carry row contents). The domain id is the integer id's string form. |
| `.../data/unavailable_field_notes_repository.dart` | Every method returns `Failure(UnknownException('The local database is turned off.', code: 'DATABASE_DISABLED'))`. |
| `.../presentation/field_notes_controller.dart` (replaces base) | `fieldNotesRepositoryProvider` (local when `appDatabaseProvider` is non-null, else unavailable), `fieldNotesDatabaseAvailableProvider`, the list family, and `fieldNoteProvider(id)` (auto-dispose `FutureProvider` family, `retry: null`). |
| `.../presentation/field_notes_screen.dart` (replaces base) | Base list plus an `AppFloatingActionButton` (semantic label `fieldNotesAdd`) pushing `Routes.fieldNoteNewName`; a row tap pushes the edit route. With the database off: `AppEmptyState(title: l10n.fieldNotesUnavailable)` only, no search, no button. |
| `.../presentation/field_note_form_screen.dart` | `FieldNoteFormScreen({FieldNote? fieldNote})` holds the form; create mode passes no row. A separate `FieldNoteEditRoute({required String id})` in the same file backs the edit route: with the database off it shows the not-available state (`fieldNotesUnavailable`, Ruling 6), otherwise it loads `fieldNoteProvider(id)` through `AppAsyncView` and then shows the form with the loaded row. `AppTextField` (`fieldNotesName`, validator → `fieldNotesNameInvalid`), `AppButton` save (`fieldNotesSave`), `AppUnsavedChangesGuard(dirty:, busy:)`. Edit mode adds a Delete `AppButton` that asks `showAppConfirmDialog(title: fieldNotesDelete, message: fieldNotesDeleteConfirm, confirmLabel: fieldNotesDelete)`. After a successful write: invalidate the list family and `fieldNoteProvider(id)`, then `context.popOrGoHome(true)`. A failure shows `AppErrorView`/field error like the Items form. |
| `test/features/field_notes/fake_field_notes_repository.dart` | In-memory `FakeFieldNotesRepository` shared by the two widget tests (not a test file itself). |
| `test/features/field_notes/field_notes_dao_test.dart` | Search (including `%`/`_`), paging, order, count, CRUD. |
| `.../local_field_notes_repository_test.dart` | Validation, not found, non-numeric id, database error → `Failure`, the unavailable repository. |
| `.../field_notes_screen_test.dart` (replaces base) | Rows, empty, unavailable state, add button navigates. |
| `.../field_note_form_screen_test.dart` | Create, edit, validation message, delete after confirm, cancel keeps the row, dirty guard. |

## 4. Wiring

### Database (`lib/app/database/app_database.dart`, both modes)

Three new anchors, added to `anchors` in `tool/generator/wiring.dart` (so `test/tool/generator_anchors_test.dart` guards them) and to the anchor table in `docs/generators.md`:

```dart
@DriftDatabase(
  tables: [
    CacheEntries,
    ItemRecords,
    ItemLists,
    ItemListEntries,
    // bedrock:anchor database-tables
  ],
  daos: [
    ItemsDao,
    // bedrock:anchor database-daos
  ],
)
...
    onUpgrade: stepByStep(
      from1To2: (m, schema) async { ... },
      // bedrock:anchor migration-steps
    ),
```

The generator:

1. Adds the feature's table and DAO imports (`addImport`).
2. Inserts the table classes above `database-tables` and the DAO above `database-daos`.
3. Replaces `int get schemaVersion => N;` with `N + 1`. It refuses unless that pattern matches exactly once.
4. Inserts `fromNToN+1: (m, schema) async { await m.createTable(schema.<table>); ... },` above `migration-steps` (one `createTable` per new table, parents before children).
5. Refuses, writing nothing, when a generated table or DAO class name (`PriceListRecords`, `PriceListsDao`, ...) already appears in `app_database.dart` or anywhere under `lib/`.

### Routes, policies, l10n

- `--cached`: identical to plain `feature` (one route, one policy, four ARB keys).
- `--local`: `Routes.fieldNotes` (`/field-notes`), `fieldNoteNew` (`/field-notes/new`), `fieldNoteEdit` (`/field-notes/:id/edit`), their `...Name` constants and `fieldNoteEditPath(id)`. Three `GoRoute`s (the `new` route before `:id`) and three `RoutePolicy` entries, public like today's generated route. Thirteen ARB keys in every locale: `fieldNotesTitle`, `Empty`, `Search`, `More`, `New`, `Edit`, `Name`, `NameInvalid`, `Save`, `Delete`, `DeleteConfirm` ("Delete this field note? It is stored only on this device and cannot be recovered."), `Add`, `Unavailable`. No shared keys are added, so the unused-key test stays green in projects that never generate a local feature.

### After writing

Database modes run, in order: `dart run build_runner build --delete-conflicting-outputs`, `dart run drift_dev make-migrations`, `dart run build_runner build --delete-conflicting-outputs`, then `dart format` on the touched Dart files and `flutter gen-l10n`. Results: `drift_schemas/app_database/drift_schema_vN+1.json`, the regenerated `app_database.steps.dart`, `test/drift/app_database/generated/schema_vN+1.dart` and `schema.dart`. The existing generic loop in `migration_test.dart` then tests every upgrade path through `GeneratedHelper.versions`, and `schema_version_test` checks the snapshot matches the version.

If a command fails or is not on `PATH`, the files are already written (as today). The output lists the commands still to run, in order, and every created or modified path so the change can be reverted with git. Refusals still write nothing.

Next steps printed for database modes add: for `--cached`, replace the sample remote with a `BaseApi` repository (the cache keeps working); for `--local`, set `ENABLE_DATABASE=true` in every env that ships the feature, and note that rows are wiped at sign-out.

### Known risk (checked first)

It is not yet confirmed that build_runner accepts a `fromNToN+1` argument before make-migrations has regenerated the steps file, or that make-migrations leaves the hand-written data-integrity test in `migration_test.dart` untouched. The plan's first task is a throwaway check of both. If the order fails, the generator inserts the step in a second edit after make-migrations and before the last build_runner run. The end state in this section is required either way.

## 5. Shared banner

- `lib/features/items/presentation/widgets/saved_data_banner.dart` moves to `lib/shared/widgets/feedback/app_saved_data_banner.dart` as `AppSavedDataBanner` (same API and behavior). Items' list and detail screens use it.
- `test/features/items/saved_data_banner_test.dart` moves to `test/shared/widgets/feedback/app_saved_data_banner_test.dart`.
- A catalog entry in `lib/catalog` and a line in `docs/component-inventory.md`.
- The `cachedDataNotice` key is already app-wide.

## 6. Testing, docs, delivery

### Generator tests

`test/tool/generate_test.dart`, with `bedrock_probe_*` names on copies of the real files:

- `--cached` and `--local` plans: created paths, overlay replacement, dropped base files, `app_database.dart` edits (imports, tables, DAO, version `N + 1`, step), routes and policies, ARB keys.
- Refusals: both flags; unknown flag; flag on `component`; missing database anchor; duplicated anchor; `schemaVersion` not matched exactly once; table/DAO class name clash.
- Plain `feature` output unchanged (existing tests).

### `tool/verify_generators.dart`

One temp copy generates `purchase_orders purchase_order`, `price_lists price_list --cached` (schema v3) and `field_notes field_note --local` (schema v4), plus `status_pill`, then runs format, `flutter analyze --fatal-infos --fatal-warnings`, the architecture and design-token checks and `flutter test` (which includes the v1→v4 migration tests and `schema_version_test`). Expected cost about 3-4 extra minutes; the CI `generators` job limit is 30 minutes.

### Docs

- `docs/generators.md`: modes, file tables, the three database anchors, post-write commands, refusals.
- `docs/local-persistence.md`: generated features; local rows are lost at sign-out; `--local` needs `ENABLE_DATABASE` in every env that ships it.
- `docs/component-inventory.md`: `AppSavedDataBanner`.
- `docs/rules/`: updated only if a check a rule cites changes (`check_rulebook`).
- `CHANGELOG.md`: Kuala Lumpur date/time entry.
- Roadmap: status log row 7 and carry-forward notes when done.

### Local verification

`flutter test --no-pub` (only the two known Windows `AppEmptyState` goldens may fail), `flutter analyze --fatal-infos --fatal-warnings`, `dart run tool/check_architecture.dart`, `check_design_tokens.dart`, `check_material_icons.dart`, `check_native_config.dart`, `check_rulebook.dart`, build_runner and make-migrations with no diff, `flutter gen-l10n` with no diff, `dart run tool/verify_generators.dart`, and the integration flows on the Pixel_9 emulator (Items refactor and banner move). iOS is not checked (no macOS).

### Done when

- Both modes generate features that pass format, analyze, every guard and the full test suite with no manual edits, proven by `verify_generators` locally and on CI.
- Items runs on `ReadCache` with its existing cache tests passing unchanged.
- `AppSavedDataBanner` is shared, catalogued and used by Items.
- Docs, changelog and roadmap are updated; the PR is open after the owner's go-ahead.
