# Generators

`tool/generate.dart` scaffolds code that compiles, follows every repository rule and passes every check without manual edits. CI proves it on every pull request (`generators` job).

```sh
dart run tool/generate.dart feature <plural> <singular>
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

## Component

`dart run tool/generate.dart component status_pill` creates `lib/shared/widgets/status_pill/status_pill.dart`, a `StatelessWidget` that wraps `AppCard`. It edits nothing else.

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

Do not delete, rename or duplicate them. `test/tool/generator_anchors_test.dart` fails if one is missing, and the generator refuses to run.

## Refusals

The generator computes every file and edit first, and writes nothing when:

- the feature directory or a target file already exists, or a target goes through a symlink;
- an anchor is missing or appears more than once;
- the route constant, the path or an l10n key already exists.

If `dart` or `flutter` is not on `PATH`, files are still written and the command to run is printed.

## Verifying the generators

```sh
dart run tool/verify_generators.dart        # add --keep to inspect the copy
```

It copies the project to a temp directory, generates `purchase_orders` and `status_pill`, then runs format, `flutter analyze --fatal-infos`, the architecture and design-token checks, and the full test suite. Your working tree is never touched. Expect roughly two minutes.

## Changing the templates

Templates live in `tool/templates/feature/` and `tool/templates/component/`, mirroring their output paths. `__plural__`, `__singular__` and `__name__` in paths, and `{{package}}`, `{{plural}}`, `{{singular}}`, `{{Plural}}`, `{{Singular}}`, `{{pluralCamel}}`, `{{pluralKebab}}`, `{{pluralWords}}`, `{{singularWords}}`, `{{name}}`, `{{Name}}` in content, are replaced. A leftover placeholder fails generation. Run `verify_generators` after every template change.

Reserved names: do not use `bedrock_probe_*` names for real features or components, because the generator unit tests (`test/tool/generate_test.dart`) generate `bedrock_probe_orders`, `bedrock_probe_notes` and `bedrock_probe_pill` against copies of the real routes and ARB files.
