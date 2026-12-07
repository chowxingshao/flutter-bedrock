# Generators

`tool/generate.dart` scaffolds code that compiles, follows every repository rule and passes every check without manual edits. CI proves it on every pull request (`generators` job).

```sh
dart run tool/generate.dart feature <plural> <singular>
dart run tool/generate.dart feature <plural> <singular> --cached
dart run tool/generate.dart feature <plural> <singular> --local
dart run tool/generate.dart component <name>
```

Names are `lower_snake_case`; reserved Dart words are refused, and `<plural>` must differ from `<singular>`. Names whose class would clash with a Flutter or template type (`Notification`, `Page`, `Result`, `Card`, ...) are refused with advice to use a prefixed name such as `app_notifications app_notification`.

## Feature

`dart run tool/generate.dart feature purchase_orders purchase_order` creates a list slice that follows the standard in [State and navigation](state-and-navigation.md): a `PagedListController`, a `?q=` search kept in the URL, a route policy and four localized strings (Title, Empty, Search, More).

| File | Contents |
| --- | --- |
| `lib/features/purchase_orders/domain/purchase_order.dart` | Entity with `id` and `name` |
| `.../domain/purchase_orders_query.dart` | `PurchaseOrdersQuery` (`search`) with `==`/`hashCode` and a `UrlQueryCodec` for `?q=` |
| `.../domain/purchase_orders_repository.dart` | Repository interface `list(query, page:, pageSize:)` returning `Result<PageSlice<...>>` |
| `.../data/sample_purchase_orders_repository.dart` | Three in-memory sample records; replace with a `BaseApi` repository |
| `.../presentation/purchase_orders_controller.dart` | Repository provider, the `purchaseOrdersListProvider(query)` family and a `PurchaseOrdersController extends PagedListController` |
| `.../presentation/purchase_orders_screen.dart` | `AppScaffold` + `AppSearchBar` (writes `?q=` with `replace`) + `AppAsyncView`: loading, error with retry, empty state, rows, "Load more" footer, pull-to-refresh |
| `test/features/purchase_orders/*_test.dart` | Repository contract and screen loading/data/empty/error-retry tests |

It also edits existing files:

| File | Edit |
| --- | --- |
| `lib/app/router/routes.dart` | `Routes.purchaseOrders = '/purchase-orders'` and `Routes.purchaseOrdersName` |
| `lib/app/router/app_router.dart` | A `GoRoute` pushed over the shell whose screen reads the query from the URL, plus its imports |
| `lib/app/router/route_policy.dart` | `RoutePolicy(Routes.purchaseOrders)` above the anchor |
| `lib/l10n/app_*.arb` | `purchaseOrdersTitle`, `purchaseOrdersEmpty`, `purchaseOrdersSearch` and `purchaseOrdersMore` in every locale (English text in all of them) |

Then it runs `dart format` on the touched Dart files and `flutter gen-l10n`.

| Derived name | Example |
| --- | --- |
| Classes | `PurchaseOrder`, `PurchaseOrdersRepository`, `PurchaseOrdersController`, `PurchaseOrdersScreen` |
| Providers | `purchaseOrdersRepositoryProvider`, `purchaseOrdersListProvider` |
| Route | path `/purchase-orders`, name `purchase-orders` |
| l10n keys | `purchaseOrdersTitle`, `purchaseOrdersEmpty`, `purchaseOrdersSearch`, `purchaseOrdersMore` |

### After generating

The generator prints these steps:

1. Translate the new keys in `app_ms.arb` and `app_zh.arb`.
2. Link to the screen, for example `context.pushNamed(Routes.purchaseOrdersName)`.
3. Optional tab: move the `GoRoute` into a new `StatefulShellBranch` and add an `AppBottomNavItem` in `lib/app/shell/main_shell.dart`.
4. Replace the sample repository with a `BaseApi`-backed one (see `lib/features/items/data/item_repository_impl.dart`).
5. With auth enabled the route is public, like the Items list; to protect it, give its `RoutePolicy` in `lib/app/router/route_policy.dart` a `permission` or `signedIn: true`.

## Database modes

Two flags add a Drift-backed variant of the feature. They need the local database ([Local persistence](local-persistence.md)) and cannot be combined; `component` takes no flags.

`--cached` (example `price_lists price_list`) keeps the plain feature and adds a cache like Items, through `ReadCache` (`lib/core/storage/read_cache.dart`): page 1 for each query and every fetched row, fresh for 1 minute, shown for up to 7 days, with the saved-data banner.

| File | Contents |
| --- | --- |
| `lib/features/price_lists/data/local/price_lists_tables.dart` | `PriceListRecords`, `PriceListLists` and `PriceListListEntries` (cascade foreign keys) |
| `.../data/local/price_lists_dao.dart` | `PriceListsDao implements ReadCacheStore<PriceList>`: at most 20 queries, rows unused for 7 days pruned |
| `.../data/cached_price_lists_repository.dart` | `CachedPriceListsRepository`, `list` and `getById` through `ReadCache` |
| `.../presentation/price_lists_controller.dart` | Replaces the plain one: freshness provider, cached repository over the sample when the database is on, `readCachedFirstPage` and `freshnessOf` |
| `.../presentation/price_lists_screen.dart` | Replaces the plain one: adds `AppSavedDataBanner` above the rows |
| `test/features/price_lists/*_test.dart` | DAO, cached repository and screen tests |

`--local` (example `field_notes field_note`) makes a device-only CRUD feature: no remote, a create/edit form and delete.

| File | Contents |
| --- | --- |
| `lib/features/field_notes/domain/field_note.dart` | `FieldNote`, `FieldNoteDraft` and `fieldNoteNameMaxLength` (120) |
| `.../domain/field_notes_repository.dart` | `list`, `getById`, `create`, `update`, `delete`, all returning `Result` |
| `.../data/local/field_notes_table.dart`, `field_notes_dao.dart` | `FieldNoteRecords` and `FieldNotesDao` (search with escaped `%`/`_`, newest first, count, add, rename, remove) |
| `.../data/local_field_notes_repository.dart` | Validation (`ValidationException`), `NotFoundException`; storage errors return `UnknownException(code: 'LOCAL_STORAGE')` |
| `.../data/unavailable_field_notes_repository.dart` | Every method returns `UnknownException(code: 'DATABASE_DISABLED')` |
| `.../presentation/field_notes_controller.dart`, `field_notes_screen.dart` | List with an add button; with the database off, the not-available state only |
| `.../presentation/field_note_form_screen.dart` | Create and edit form, delete with confirmation, unsaved-changes guard; shows the not-available state with the database off |
| `test/features/field_notes/*_test.dart` | DAO, repository, list and form tests and a shared fake repository |

`--local` adds three routes (`/field-notes`, `/field-notes/new`, `/field-notes/:id/edit`), three route policies and thirteen l10n keys; the base repository and its test are dropped.

Both modes also edit `lib/app/database/app_database.dart`: the table and DAO imports, the table classes above `database-tables`, the DAO above `database-daos`, `schemaVersion` raised by one, and a `fromNToN+1` step creating the new tables above `migration-steps` (the step is written before the commands run).

Then they run, in order: `dart run build_runner build --delete-conflicting-outputs`, `dart run drift_dev make-migrations`, `dart run build_runner build --delete-conflicting-outputs`, `dart format` on the touched files and `flutter gen-l10n`. Commit their output: `drift_schemas/app_database/drift_schema_vN.json`, `app_database.steps.dart`, `test/drift/app_database/generated/schema_vN.dart` and `schema.dart`, and the `*.g.dart` files. `make-migrations` leaves `test/drift/app_database/migration_test.dart` alone; its generic loop tests the new version.

If a command fails or is missing, the files stay written, the remaining commands are skipped and the generator exits with code 1 (the generated code does not compile without the `part` files they write). It prints "Run these yourself, in order:" with the remaining commands and the list of created and modified files. To undo instead, revert those files with git, and also clean up what the commands already wrote: run `git status`, `git restore` the modified generated files and delete the new ones (`git clean`), namely `drift_schemas/app_database/drift_schema_vN.json`, `test/drift/app_database/generated/schema_vN.dart`, the regenerated `schema.dart`, `app_database.steps.dart` and any `*.g.dart`. An orphan snapshot makes `schema_version_test` fail and the next generation reuse the same version.

Plain `feature` and `component` keep their exit codes: 64 for a usage error, 1 when nothing was written because of a refusal or when `dart format` or `flutter gen-l10n` fails, 0 otherwise.

`--local` rows are wiped when a session ends, like every table, and the feature needs `ENABLE_DATABASE` on in every environment that ships it. With auth on, the generated `--local` routes are public (the policy entries have no `signedIn`), so a signed-out user can create rows that the next signed-in user sees until the session-end wipe. Mark the list, `new` and `edit` entries of `--local` features `signedIn: true` in `lib/app/router/route_policy.dart` (`RoutePolicy(Routes.fieldNotes, signedIn: true)`).

Two branches that each generate a database feature both produce `fromNToN+1` and `drift_schema_vN+1.json`. After merging one of them, regenerate the other on top of it: undo its generation (see above), merge, then run the generator again so it takes the next version.

To remove a shipped generated database feature, do not just delete its files: downgrades are not supported, so add a migration step that drops its tables (`m.deleteTable(...)` in a new `fromNToN+1` step), raise `schemaVersion` and run `make-migrations`; then remove the feature's code, the table and DAO entries and the route entries. After generating a `--cached` feature, replace the sample remote with a `BaseApi` repository; the cache keeps working.

## Component

`dart run tool/generate.dart component status_pill [--family <family>]` creates three files:

- `lib/shared/widgets/status_pill/status_pill.dart`, a `StatelessWidget` that wraps `AppCard`;
- `lib/catalog/stories/<family>/status_pill_story.dart`, a `WidgetStory` with a working `Default` state and commented `Disabled`, `Loading` and `Error` placeholders;
- `test/shared/widgets/status_pill_test.dart`, a starter test that pumps the widget with `pumpApp` and finds it.

`--family` is a `CatalogSection` name: `actions`, `inputs`, `selection`, `surfaces`, `navigation`, `overlays`, `feedback`, `lists`, `motion` or `api`. The default is `surfaces`. An unknown family is an error that lists the valid names.

It also edits `lib/catalog/stories/story_registry.dart`: the story entry goes above the `// bedrock:anchor catalog-stories` marker, and the import is added and sorted. The next steps ask you to give the widget its real API, fill in the story states ([component catalog](component-catalog.md)) and replace the starter test.

## Anchors

The generator inserts code directly above these markers:

| File | Marker |
| --- | --- |
| `lib/app/router/routes.dart` | `// bedrock:anchor route-constants` |
| `lib/app/router/app_router.dart` | `// bedrock:anchor routes` |
| `lib/app/router/route_policy.dart` | `// bedrock:anchor route-policies` |
| `lib/app/database/app_database.dart` | `// bedrock:anchor database-tables` |
| `lib/app/database/app_database.dart` | `// bedrock:anchor database-daos` |
| `lib/app/database/app_database.dart` | `// bedrock:anchor migration-steps` |
| `lib/catalog/stories/story_registry.dart` | `// bedrock:anchor catalog-stories` |

Do not delete, rename or duplicate them. `test/tool/generator_anchors_test.dart` fails if one is missing, and the generator refuses to run.

## Refusals

The generator computes every file and edit first, and writes nothing when:

- the feature directory or a target file already exists, or a target goes through a symlink;
- an anchor is missing or appears more than once;
- the route constant, the path or an l10n key already exists;
- both `--cached` and `--local` are given, a flag is unknown, the name starts with a dash, or `component` gets a flag (the usage is printed and the exit code is 64);
- a database anchor is missing or duplicated, or `schemaVersion` is not found exactly once in `app_database.dart`;
- a table, data class (for example `PriceListRecord`, `PriceListListEntry`), DAO class or the feature's domain class (`PriceList`) name already exists under `lib/`, generated files included.

If `dart` or `flutter` is not on `PATH`, files are still written and the command to run is printed.

## Verifying the generators

```sh
dart run tool/verify_generators.dart        # add --keep to inspect the copy
```

It copies the project to a temp directory, generates three features (a plain one, a `--cached` one and a `--local` one) and `status_pill`, then runs format, `flutter analyze --fatal-infos`, the architecture and design-token checks, and the full test suite. Your working tree is never touched. Expect about 6-8 minutes.

## Changing the templates

Templates live in `tool/templates/feature/` and `tool/templates/component/`, mirroring their output paths. `tool/templates/feature_cached/` and `tool/templates/feature_local/` are overlays: the base renders first, an overlay file at the same output path replaces it and new paths are added; a mode drops base outputs through a list in code. `__plural__`, `__singular__` and `__name__` in paths, and `{{package}}`, `{{plural}}`, `{{singular}}`, `{{Plural}}`, `{{Singular}}`, `{{pluralCamel}}`, `{{pluralKebab}}`, `{{pluralWords}}`, `{{singularWords}}`, `{{singularCamel}}`, `{{singularKebab}}`, `{{pluralSentence}}`, `{{name}}`, `{{Name}}` in content, are replaced. A leftover placeholder fails generation. Keep every import in a template on a single line: `sortImportBlock` (`tool/generator/imports.dart`) stops at the first multi-line import. Run `verify_generators` after every template change.

Reserved names: do not use `bedrock_probe_*` names for real features or components, because the generator unit tests (`test/tool/generate_test.dart`) generate `bedrock_probe_orders`, `bedrock_probe_notes` and `bedrock_probe_pill` against copies of the real routes and ARB files.
