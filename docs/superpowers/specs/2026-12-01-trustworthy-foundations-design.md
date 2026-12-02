# Trustworthy foundations: design

Date: 2026-12-01. Status: **approved design, awaiting spec review.** Roadmap: [2026-12-01-react-gap-roadmap.md](../2026-12-01-react-gap-roadmap.md), sub-project 1.

## Goal

Make the template's generators and rules trustworthy: a generated feature must work and pass every check with no manual edits, and the "theme tokens only" rule the PR template promises must actually be enforced. Remove stale references that would mislead someone starting a project.

## Problem (verified 2026-12-01)

- `dart run tool/generate.dart feature notes note` produces code that `flutter analyze` accepts but that turns `flutter test` red: `test/tool/shared_widget_usage_test.dart` rejects the raw `ListTile` and `CircularProgressIndicator` in the generated screen. Reproduced in a throwaway worktree.
- The generated feature is a thin sample: `FutureProvider` only; the screen takes `title`/`errorLabel`/`emptyLabel` constructor strings nothing supplies; `Text` for error/empty states; no route, no l10n keys; the sample repository starts empty. The component generator emits a raw `Card`.
- `test/tool/generate_test.dart` only checks file names. CI never runs a generator.
- `.github/pull_request_template.md` says "Theme tokens only, no magic numbers, no hard-coded colors" is CI-enforced. Nothing enforces it; about 24 numeric spacing literals exist in `lib/features`, `lib/app/screens` and `lib/catalog`.
- `lib/app/router/routes.dart` carries unused constants and comments pointing at a nonexistent `features/_template`.

## Decisions

| Topic | Decision |
| --- | --- |
| Feature generator output | Wired list slice (no create/edit forms) |
| Wiring | Anchor comments + automatic insertion for routes; ARB keys inserted into all locales; bottom-nav tabs stay manual |
| Template storage | Real template files under `tool/templates/` |
| Token guard | Strict, with a `// token-ok: <reason>` escape hatch; existing violations fixed, not allow-listed |
| Generator set | `feature` and `component` only |
| Providers in generated code | Hand-written `Provider`/`AsyncNotifierProvider` (as Items does), not `@riverpod` codegen, so the generator never runs `build_runner` |

## Non-goals

- A `page` generator; CRUD, detail or form generation.
- Guarding font sizes, icon sizes, `Duration` literals or z-order.
- Migrating Items to `AppAsyncView` or replacing the hard-coded Items paths in `route_guards.dart` (sub-project 3).
- A general unused-ARB-key sweep tool (sub-project 4).
- Bottom-nav tab wiring.

## Components

### 1. Template rendering (`tool/generate.dart`, `tool/templates/`)

Template files mirror their output paths. Path segments `__plural__` and `__singular__` are replaced, and the `.tmpl` suffix is stripped:

```
tool/templates/feature/lib/features/__plural__/domain/__singular__.dart.tmpl
tool/templates/feature/lib/features/__plural__/domain/__plural___repository.dart.tmpl
tool/templates/feature/lib/features/__plural__/data/sample___plural___repository.dart.tmpl
tool/templates/feature/lib/features/__plural__/presentation/__plural___controller.dart.tmpl
tool/templates/feature/lib/features/__plural__/presentation/__plural___screen.dart.tmpl
tool/templates/feature/test/features/__plural__/__plural___repository_test.dart.tmpl
tool/templates/feature/test/features/__plural__/__plural___screen_test.dart.tmpl
tool/templates/component/lib/shared/widgets/__name__/__name__.dart.tmpl
```

Content placeholders, shown for `purchase_orders purchase_order` in package `flutter_bedrock`:

| Placeholder | Value |
| --- | --- |
| `{{package}}` | `flutter_bedrock` (read from `pubspec.yaml`) |
| `{{plural}}` / `{{singular}}` | `purchase_orders` / `purchase_order` |
| `{{Plural}}` / `{{Singular}}` | `PurchaseOrders` / `PurchaseOrder` |
| `{{pluralCamel}}` | `purchaseOrders` |
| `{{pluralKebab}}` | `purchase-orders` |
| `{{pluralWords}}` / `{{singularWords}}` | `purchase orders` / `purchase order` |
| `{{name}}`, `{{Name}}` (component) | `status_pill`, `StatusPill` |

Rendering fails with a clear error if any `{{…}}` or `__…__` remains in a path or file after substitution. Templates are written as normal formatted Dart; output is still passed through `dart format`.

The CLI is unchanged: `dart run tool/generate.dart feature <plural> <singular>` and `dart run tool/generate.dart component <name>`. Name validation (`lower_snake_case`, `reservedNames` from `tool/name_validation.dart`) is unchanged. `plural` and `singular` must differ.

### 2. Generated feature content

For `feature purchase_orders purchase_order`:

- **`domain/purchase_order.dart`**: `PurchaseOrder` with `id` and `name` (`final String`), `const` constructor.
- **`domain/purchase_orders_repository.dart`**: `abstract interface class PurchaseOrdersRepository` with `FutureResult<List<PurchaseOrder>> getAll()` and `FutureResult<PurchaseOrder> getById(String id)`.
- **`data/sample_purchase_orders_repository.dart`**: in-memory implementation seeded with three entries (`Sample purchase order 1` to `3`), a doc comment saying it is sample data to replace with a `BaseApi`-backed repository, and `getById` returning `Failure(NotFoundException(...))` for an unknown id.
- **`presentation/purchase_orders_controller.dart`**:
  - `purchaseOrdersRepositoryProvider = Provider<PurchaseOrdersRepository>((ref) => SamplePurchaseOrdersRepository())`.
  - `PurchaseOrdersController extends AsyncNotifier<List<PurchaseOrder>>`: `build()` awaits `getAll()` and returns the value or throws the `AppException`; `refresh()` calls `ref.invalidateSelf()` and awaits `future`.
  - `purchaseOrdersControllerProvider = AsyncNotifierProvider<PurchaseOrdersController, List<PurchaseOrder>>(PurchaseOrdersController.new, retry: (_, _) => null)`. Riverpod 3 retries failing providers automatically by default; that would hide the error state behind repeated loading and make tests timing-dependent, and the screen already offers an explicit retry. Network-level retry policy belongs to sub-project 2.
  - `refresh()` swallows the `AppException` from `await future` (the error is already shown through the provider's error state), so `RefreshIndicator` and the retry button never receive an unhandled error.
- **`presentation/purchase_orders_screen.dart`**: `PurchaseOrdersScreen` (no constructor parameters besides `key`):
  - `AppScaffold(title: context.l10n.purchaseOrdersTitle, body: AppAsyncView<List<PurchaseOrder>>(...))`.
  - `AppAsyncView` gets `onRetry` and `onRefresh` (both the controller's `refresh`), `isEmpty: (items) => items.isEmpty` and `emptyBuilder` returning `AppEmptyState(title: context.l10n.purchaseOrdersEmpty)`.
  - `data` returns `RefreshIndicator(onRefresh: refresh, child: AppListView.separated(physics: const AlwaysScrollableScrollPhysics(), ...))`, each item an `AppCard(padding: EdgeInsets.zero, child: AppListTile(title: item.name))`. `AppAsyncView` does not refresh the data state itself, hence the explicit `RefreshIndicator`.
  - Loading and error states come from `AppAsyncView` (skeleton list; `AppErrorView` with the mapped `AppException` and a retry button), so no error l10n key is generated.
- **Tests**:
  - `purchase_orders_repository_test.dart`: three seeded entries; `getById` success; `getById` unknown id returns `NotFoundException`.
  - `purchase_orders_screen_test.dart`, using `pumpApp` with a fake repository override: data state shows the names; empty state shows the localized empty title; a failing repository shows the error view, and tapping retry with a now-succeeding fake shows data.

The generated code imports only `core/` and `shared/`, uses only shared widgets and `AppSpacing`/`AppRadius`, and must pass every guard in this spec.

### 3. Wiring into existing files

**Anchors.** Exactly one each:

- `lib/app/router/routes.dart`, inside `Routes`: `// bedrock:anchor route-constants`.
- `lib/app/router/app_router.dart`, inside the top-level `routes:` list (routes pushed over the shell): `// bedrock:anchor routes`.

New code is inserted immediately above the anchor line, matching its indentation:

```dart
static const purchaseOrders = '/purchase-orders';
static const purchaseOrdersName = 'purchase-orders';
```

```dart
GoRoute(
  path: Routes.purchaseOrders,
  name: Routes.purchaseOrdersName,
  builder: (_, _) => const PurchaseOrdersScreen(),
),
```

**Imports.** The screen import is added to `app_router.dart` and the contiguous import block is re-sorted (`dart:`, then `package:`, alphabetical), satisfying `directives_ordering`.

**ARBs.** For each `lib/l10n/app_*.arb`, the generator inserts `"purchaseOrdersTitle": "Purchase orders"` (`{{pluralWords}}` with its first letter capitalized) and `"purchaseOrdersEmpty": "No purchase orders yet"` (`No {{pluralWords}} yet`) as text before the final `}`, adding a comma to the previous last entry and matching the file's indentation. Values are escaped with `jsonEncode`. Malay and Chinese receive the English text. The file is not parsed and re-encoded, so existing formatting and escapes are preserved. The generator validates that each edited ARB still decodes as JSON before writing.

**All-or-nothing.** The generator computes every new file and every edit in memory, then validates. It refuses (non-zero exit, nothing written) when:
- a target file or the feature directory already exists, or a target path goes through a symlink (existing `_checkTargets` behavior);
- an anchor is missing or appears more than once;
- the route constant, route path or either l10n key already exists.

Line endings are detected per file (CRLF or LF) and preserved. Only after validation does it write all files.

**Post-write steps.** It runs `dart format` on the written and edited Dart files, then `flutter gen-l10n`. If `flutter`/`dart` cannot be started, it prints the command to run and exits 0. If a post-step command fails, it prints the output and exits non-zero (files remain written; the message says so).

**Printed next steps:**
1. Translate the listed keys in `app_ms.arb` and `app_zh.arb` (they contain English).
2. Link to the screen: `context.pushNamed(Routes.purchaseOrdersName)`.
3. Optional bottom-nav tab: the exact `StatefulShellBranch` and `AppBottomNavItem` snippets for `app_router.dart` and `main_shell.dart`.
4. Replace `SamplePurchaseOrdersRepository` with a `BaseApi`-backed repository.
5. Note: with auth enabled, this route is public like the Items list; protecting it means editing `route_guards.dart` (sub-project 3 will generalize this).

### 4. Component generator

`component status_pill` emits `lib/shared/widgets/status_pill/status_pill.dart`: a `StatelessWidget` wrapping `AppCard(child: child)` with the existing doc comment ("Thin themed composition; pass localized content from the feature."). No wiring.

### 5. ARB key-parity test

Extend `test/l10n_test.dart` with a test that reads every `lib/l10n/app_*.arb`, takes the keys not starting with `@`, and asserts every file has the same key set as `app_en.arb`, reporting missing and extra keys per file. This protects the generator's ARB edits and any hand edits.

### 6. Design-token guard

**Files:**
- `tool/check_design_tokens.dart` exposes `Map<double, String> parseTokenScale(String source)` (reads `static const double <name> = <value>;`) and `List<String> tokenViolations(String file, String source, {required Map<double, String> spacing, required Map<double, String> radius})`.
- Its `main` scans `lib/`, prints violations as `path:line: message`, exits 1 if any.
- This mirrors `tool/check_architecture.dart` and `architectureViolations`.

**Scope:** `lib/**/*.dart` excluding `lib/shared/theme/**`, `*.g.dart`, `*.freezed.dart` and `lib/l10n/generated/**`.

**Preprocessing:** comments and string literals (single, double, triple-quoted, raw) are blanked out while preserving line numbers, before matching.

**Rules:**

| Rule | Flagged | Message suggests |
| --- | --- | --- |
| Spacing | A numeric literal other than `0`/`0.0` anywhere inside the balanced parentheses of `SizedBox(`, `SizedBox.square(`, `SizedBox.fromSize(`, `EdgeInsets.<ctor>(`, `EdgeInsetsDirectional.<ctor>(` | The `AppSpacing` token with that value, or "not on the AppSpacing scale" plus the scale |
| Radius | A numeric literal other than `0` inside `BorderRadius.circular(`, `Radius.circular(`, `Radius.elliptical(`, `BorderRadiusDirectional.circular(` | The `AppRadius` token with that value, or "not on the scale" |
| Color | `Color(`, `Color.fromARGB(`, `Color.fromRGBO(`, or `Colors.<name>` where `<name>` is not `transparent`, matched only when not preceded by an identifier character (so `AppColors.primary` never matches) | `context.appColors.<token>` |

**Escape hatch:** a line is exempt when it, or the line directly above it, carries `// token-ok: <reason>` with a non-empty reason. `// token-ok` without a reason is itself reported.

The scales are parsed at run time from `lib/shared/theme/resources/app_spacing.dart` and `app_radius.dart`, so messages track the real tokens.

**Where it runs:** `test/tool/design_tokens_test.dart` (fixtures plus the real `lib/`), and the CI `guards` job (`dart run tool/check_design_tokens.dart`).

### 7. Fixing existing violations

- Replace every numeric spacing literal in `lib/features/items`, `lib/features/auth`, `lib/app/screens` and `lib/catalog` with the `AppSpacing` token of the same value. Observed values (8, 16, 24) are all on the scale, so there is no visual change. If the implementation finds an off-scale value, it uses `token-ok` with a reason rather than silently changing the layout, and records it in the plan ledger.
- `lib/shared/widgets/overlays/app_modal_blur.dart:29`: `Color(0x00000000)` becomes `Colors.transparent`.
- `lib/shared/widgets/layouts/app_scaffold/app_scaffold.dart:370`: keep `Colors.black`. The existing comment already explains it is a theme-independent dim whose alpha follows push-back depth; convert that into `// token-ok: theme-independent push-back dim; alpha follows depth`.
- Anything else the guard reports on first run is fixed the same way.

### 8. Stale reference cleanup

- `routes.dart`: remove the unused `example`/`exampleName`, `forgotPassword`/`forgotPasswordName`, `otpVerification`/`otpVerificationName`, `resetPassword`/`resetPasswordName` and `publicRoutes` (zero references outside the file), and the `_template` comment. Add the anchor.
- `main_shell.dart` and `core/network/api_endpoints.dart`: rewrite comments that point at `features/_template`. Remove `ApiEndpoints.examples` if it has no references.
- ARBs: remove `tabHome`, `homeWelcome`, `homeWelcomeSubtitle`, `homeViewExample` from all three files (zero references), then run `flutter gen-l10n`.
- Every removal is re-verified with a reference search at implementation time; anything found in use is kept.

### 9. Verification command and CI

`tool/verify_generators.dart`:
1. Copies the project to a fresh temp directory, skipping every directory named `.dart_tool`, `.git`, `.gradle`, `.idea`, `build`, `coverage` or `Pods` at any depth, and skipping symlinks.
2. Runs `flutter pub get`.
3. Runs `generate.dart feature purchase_orders purchase_order` and `generate.dart component status_pill`.
4. Runs `dart format --output=none --set-exit-if-changed lib test`, `flutter analyze --fatal-infos --fatal-warnings`, `dart run tool/check_architecture.dart`, `dart run tool/check_design_tokens.dart` and the full `flutter test`.
5. Deletes the temp directory (unless `--keep`).

It exits non-zero on the first failing step, printing that step's output.

**CI** (`.github/workflows/ci.yml`):
- New `generators` job on `ubuntu-latest` using `./.github/actions/setup-flutter`, running `dart run tool/verify_generators.dart`.
- The `guards` job gains `dart run tool/check_design_tokens.dart`.

### 10. Documentation

| File | Change |
| --- | --- |
| `docs/generators.md` (new) | What each generator emits, the naming table, the anchors (do not delete or rename), all-or-nothing behavior, next-steps list, `verify_generators` |
| `docs/ui-conventions.md` | Token guard rules with Incorrect/Correct examples and the `token-ok` policy |
| `CLAUDE.md` | Add `dart run tool/check_design_tokens.dart` to the checks; "do not remove `// bedrock:anchor` markers" |
| `.github/pull_request_template.md` | The tokens item names `check_design_tokens`; remove the claim that unenforced items are CI-enforced |
| `README.md` | Everyday commands: add `check_design_tokens` and `verify_generators` |
| `docs/README.md` | Link `generators.md` |
| `docs/ci-cd.md` | Document the `generators` job and the new `guards` step |
| `docs/react-bedrock-parity.md` | Scaffolding row reflects wired generators; link the roadmap |
| `CHANGELOG.md` | Entry with Kuala Lumpur date/time |
| Roadmap | Mark sub-project 1 done; carry-forward notes (see below) |

## Testing

All in `test/`, run by `flutter test`:

- **`test/tool/generate_test.dart`** (rewritten). Copies the real `routes.dart`, `app_router.dart`, the three ARBs and `pubspec.yaml` into a temp root, then asserts:
  - the files are rendered with no leftover placeholders;
  - the route constants, `GoRoute` and import are inserted at the anchors, and the imports are sorted;
  - each ARB decodes as JSON, has both new keys, and the key sets are equal;
  - a CRLF input file stays CRLF;
  - each refusal case (existing directory, existing route constant, existing ARB key, missing anchor, duplicated anchor, `plural == singular`, invalid names) throws and writes nothing (directory listing and file contents unchanged);
  - the component generator emits `AppCard`.
- **`test/tool/generator_anchors_test.dart`**: each anchor appears exactly once in its real file.
- **`test/tool/design_tokens_test.dart`**:
  - fixtures flagged: each spacing form, multi-line `EdgeInsets.symmetric(...)`, radius forms, `Color(0x…)`, `Colors.black`, `token-ok` without a reason;
  - fixtures not flagged: `AppSpacing.md`, `0`, `EdgeInsets.zero`, `AppColors.primary`, `context.appColors.primary`, `Colors.transparent`, literals inside comments and strings, `token-ok: reason` on the same line and on the line above;
  - message correctness for an on-scale and an off-scale value;
  - the real `lib/` has zero violations.
- **`test/l10n_test.dart`**: ARB key parity (component 5).
- **Generated tests:** run by `verify_generators`, locally and in CI.

## Definition of done

- `dart run tool/verify_generators.dart` passes locally and in the CI `generators` job: a freshly generated feature and component pass format, analyze, architecture, token and the full test suite with no manual edits.
- `dart run tool/check_design_tokens.dart` reports zero violations and runs in CI.
- The existing suite, `check_architecture`, `check_material_icons`, `check_native_config`, `api_codegen --check` and the generated-output drift checks all pass.
- Docs and `CHANGELOG.md` are updated, and the roadmap status log and carry-forward notes are filled in.
- iOS/macOS-only checks not run on this Windows machine are reported as not run.

## Risks

| Risk | Mitigation |
| --- | --- |
| Text scanner false positives or misses | Fixture tests for each form; string and comment blanking; escape hatch. If it proves fragile, an analyzer-based scan is a contained follow-up |
| Someone deletes an anchor | `generator_anchors_test` fails; the generator refuses with a message naming the missing anchor |
| Untranslated Malay/Chinese text ships | Printed next-step list names the keys; parity test guarantees keys exist |
| `verify_generators` is slow (full pub get, analyze, test) | Run in its own CI job, in parallel with others; locally it is opt-in |
| Template drift from house style | `verify_generators` runs the same guards the app uses, so drift fails CI |

## Carry-forward for later sub-projects

- Sub-project 3 should standardize list state on the generated `AsyncNotifier` + `AppAsyncView` pattern (or change the template in `tool/templates/feature/` when it picks a different one), migrate Items to it, and generalize `route_guards.dart` so generated routes can be protected without hand edits.
- Sub-project 4 can build its unused-ARB-key sweep and rulebook on top of the token guard and the parity test.
