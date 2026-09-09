# 07 · Features

This is the **meta-guide** for building a feature: the anatomy of a slice, a
full walkthrough of the reference [`_template`](../lib/features/_template/)
feature, and the step-by-step flow for adding a new one. This template ships
no backend and no feature catalog to mirror — `_template` is the *only*
feature slice that exists besides `auth` (UI scaffolding) and the
presentation-only `dashboard`/`settings` screens, so it's both the
documentation and the code you copy.

Features live under [`lib/features/`](../lib/features/), one folder each.
Every feature is a **vertical slice** with three layers.

## Anatomy of a feature

```
features/<feature>/
├── data/
│   ├── datasources/   # talk to network (BaseApi) or local DB (Drift)
│   ├── models/        # DTOs: Freezed + json_serializable, with toEntity()
│   └── repositories/  # *Impl: combine sources, map DTO→entity, return Result
├── domain/
│   ├── entities/      # plain, framework-free business objects
│   └── repositories/  # abstract interface (the contract the UI depends on)
└── presentation/
    ├── controllers/   # @riverpod Notifier/AsyncNotifier (state + actions)
    ├── screens/       # full pages (ConsumerWidget)
    └── widgets/       # feature-specific widgets
```

Dependencies point **inward**: `presentation → domain ← data`. The domain
layer is plain Dart — no Flutter, no Dio, no Freezed — so it never imports
from `data/` or `presentation/`. `data/` imports `domain/` (to map DTOs into
entities and implement the repository interface); `presentation/` imports
`domain/` (to depend on the abstract repository, never the concrete `*Impl`).

**No cross-feature `data/`/`domain/` imports.** A feature must not reach into
a sibling feature's `data/` or `domain/` layer — that's how slices end up
silently coupled and impossible to delete independently. Two features
collaborate only through:

- **Riverpod providers** — one feature's controller/provider can be `ref.watch`ed
  or `ref.read` by another (this is how `dashboard`/`settings` compose other
  slices' state without owning any domain logic themselves).
- **`go_router` navigation** — pushing a named route (`context.goNamed(...)`)
  is the only allowed way to hand control to another feature's screen.

If two features seem to need the same domain type, that type isn't really
feature-specific — it belongs in the shared kernel (`lib/shared/`), not
duplicated into (or imported across) either feature's `domain/`.

## The reference template, file by file

[`lib/features/_template/`](../lib/features/_template/) is a complete,
compiling slice built around a minimal `Example` type. It's not a toy — it's
the pattern every real feature should follow line-for-line. Copy it, then
delete/rename.

### `domain/entities/example.dart` — the entity

```dart
class Example {
  const Example({required this.id, required this.name});

  final int id;
  final String name;
}
```

A plain class: no `@freezed`, no JSON annotations, no Flutter imports. This is
the shape the rest of the app — controllers, widgets, other features via
providers — actually works with. Serialization concerns never leak this far
up; they stop at the DTO.

### `domain/repositories/example_repository.dart` — the contract

```dart
abstract interface class ExampleRepository {
  FutureResult<List<Example>> getExamples();
  FutureResult<Example> getExample(int id);
}
```

`presentation/` depends only on this abstraction, not on `ExampleRepositoryImpl`.
That's what makes a controller unit-testable: override the provider with a
`mocktail` fake that implements this interface, and the controller never
knows the difference. `FutureResult<T>` is `Future<Result<T>>` — see
[`core/utils/typedefs.dart`](../lib/core/utils/typedefs.dart).

### `data/models/example_dto.dart` — the wire shape

```dart
@freezed
abstract class ExampleDto with _$ExampleDto {
  const ExampleDto._();

  const factory ExampleDto({required int id, required String name}) = _ExampleDto;

  factory ExampleDto.fromJson(Json json) => _$ExampleDtoFromJson(json);

  Example toEntity() => Example(id: id, name: name);
}
```

Freezed (immutability, `copyWith`, equality) + `json_serializable`
(`fromJson`). The DTO owns `toEntity()` — the one place the wire shape is
translated into the domain shape. DTOs never escape `data/`.

### `data/datasources/example_remote_data_source.dart` — talking to the network

```dart
class ExampleRemoteDataSource {
  ExampleRemoteDataSource(this._api);

  final BaseApi _api;

  FutureResult<List<ExampleDto>> fetchExamples() {
    return _api.get<List<ExampleDto>>(
      ApiEndpoints.examples,
      parser: (json) => (json['data'] as List<dynamic>? ?? [])
          .map((e) => ExampleDto.fromJson(e as Json))
          .toList(growable: false),
    );
  }

  FutureResult<ExampleDto> fetchExample(int id) {
    return _api.get<ExampleDto>('${ApiEndpoints.examples}/$id', parser: ExampleDto.fromJson);
  }
}
```

Always `BaseApi`, never raw `Dio` — it returns a typed `Result` and maps
transport failures (timeouts, 4xx/5xx, parse errors) into an `AppException`
for you, so no `try`/`catch` is needed here. The path comes from a constant in
[`api_endpoints.dart`](../lib/core/network/api_endpoints.dart) (`examples =
'/examples'`), not a string literal inline.

### `data/repositories/example_repository_impl.dart` — orchestration

```dart
class ExampleRepositoryImpl implements ExampleRepository {
  ExampleRepositoryImpl(this._remote);

  final ExampleRemoteDataSource _remote;

  @override
  FutureResult<List<Example>> getExamples() async {
    final result = await _remote.fetchExamples();
    return result.map((dtos) => dtos.map((d) => d.toEntity()).toList());
  }

  @override
  FutureResult<Example> getExample(int id) async {
    final result = await _remote.fetchExample(id);
    return result.map((dto) => dto.toEntity());
  }
}
```

This is the layer that would also coordinate a local cache (Drift) in an
offline-first feature — fetch from disk first, refresh from `_remote` in the
background, decide what "stale" means. `_template` keeps it to remote-only,
but the seam is here. Note `result.map(...)`: it transforms the success value
(`List<ExampleDto> → List<Example>`) while a `Failure` passes through
untouched — no `try`/`catch`, no exception ever thrown.

### `presentation/controllers/example_controller.dart` — state + wiring

```dart
final exampleRepositoryProvider = Provider<ExampleRepository>((ref) {
  final api = ref.watch(baseApiProvider);
  return ExampleRepositoryImpl(ExampleRemoteDataSource(api));
});

@riverpod
class ExampleController extends _$ExampleController {
  @override
  Future<List<Example>> build() => _load();

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(_load);
  }

  Future<List<Example>> _load() async {
    final result = await ref.read(exampleRepositoryProvider).getExamples();
    return result.when(
      success: (examples) => examples,
      failure: (error) => throw error,
    );
  }
}
```

Two things worth internalizing here:

1. **Composing the repo in a plain `Provider`** (`exampleRepositoryProvider`)
   is the lightweight way to wire a self-contained feature — it reads
   `baseApiProvider` (which exposes the GetIt-registered `BaseApi`) and is
   fully overridable in tests. The alternative — registering
   `ExampleRepository` in [`injector.dart`](../lib/core/di/injector.dart) — is
   for a repository that needs app-wide reuse outside this one controller (see
   "Wire DI" below).
2. **`Result` → `AsyncValue` happens in exactly one place**: `_load()` calls
   `result.when(...)` and *rethrows* the `AppException` on `failure`. Riverpod's
   generated `build()`/`AsyncValue.guard` catches that throw and turns it into
   `AsyncError`. This is the sanctioned place a `Result.failure` becomes a
   thrown exception — nowhere else in the slice throws across a layer
   boundary.

### `presentation/screens/example_screen.dart` — rendering the `AsyncValue`

```dart
class ExampleScreen extends ConsumerWidget {
  const ExampleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(exampleControllerProvider);
    final controller = ref.read(exampleControllerProvider.notifier);

    return AppScaffold(
      title: 'Examples',
      body: AppAsyncView<List<Example>>(
        value: state,
        onRetry: controller.refresh,
        onRefresh: controller.refresh,
        isEmpty: (items) => items.isEmpty,
        emptyBuilder: (context) => const AppEmptyState(
          title: 'No examples yet',
          message: 'Items from the backend will appear here.',
        ),
        data: (items) => RefreshIndicator(
          onRefresh: controller.refresh,
          child: AppListView.builder(
            itemCount: items.length,
            itemBuilder: (context, i) => ListTile(
              title: Text(items[i].name),
              subtitle: Text('ID: ${items[i].id}'),
            ),
          ),
        ),
      ),
    );
  }
}
```

`AppScaffold` (never a bare `Scaffold`), and `AppAsyncView` over the
`AsyncValue` — it switches loading/error/empty/data for you and gives the
screen the shared fade-through content transition for free. Reach for
`AppErrorView`/`AppEmptyState` rather than hand-rolling those states inline.

### How it's tested

There's no committed test for `_template` itself (it's a pattern to copy, not
a screen wired into the router's happy path), but the shape every feature
test takes is:

1. Create a `mocktail` `Mock` implementing the abstract repository
   (`ExampleRepository`), never the concrete `*Impl` — the controller only
   ever depends on the interface.
2. Stub its methods to return `Result.success(...)` / `Result.failure(...)`.
3. Wrap the widget under test in a `ProviderScope` that overrides
   `exampleRepositoryProvider` (or, for a GetIt-registered repo, register the
   mock in `getIt` for the test) with the mock.
4. Pump the widget, assert on the rendered state for each `Result` branch —
   including that a `Failure` renders `AppErrorView`, not a crash.

See [docs/08-testing.md](08-testing.md) for the full harness (fakes, pumping
helpers, golden setup).

## How to add a feature (step by step)

Say you're building **`inventory`**.

1. **Copy the template**
   ```bash
   cp -r lib/features/_template lib/features/inventory
   ```
   Rename every `Example*` symbol to `Inventory*` (`Example` → `InventoryItem`
   or similar — pick a real domain name, not a mechanical `Inventory`
   rename of `Example`) and delete what you don't need.

2. **Domain** — define the entity and the repository interface:
   ```dart
   // domain/entities/inventory_item.dart
   class InventoryItem {
     const InventoryItem({required this.id, required this.sku, required this.quantity});
     final int id;
     final String sku;
     final int quantity;
   }

   // domain/repositories/inventory_repository.dart
   abstract interface class InventoryRepository {
     FutureResult<List<InventoryItem>> getItems();
     FutureResult<InventoryItem> getItem(int id);
   }
   ```

3. **Data** — DTOs (Freezed + JSON), a remote data source using `BaseApi`, and
   the repository implementation that maps DTO→entity. Add endpoint constants
   to [`api_endpoints.dart`](../lib/core/network/api_endpoints.dart) (a new
   `static const items = '/inventory/items';` alongside the existing ones —
   this template ships no backend, so treat the existing entries as a
   placeholder shape to extend, not a contract to match).

4. **Presentation** — a `@riverpod` controller exposing an `AsyncValue`, and a
   `ConsumerWidget` screen that renders it with `AppAsyncView` (reuse
   `AppErrorView`/`AppEmptyState`, never a hand-rolled loading/error branch).

5. **Wire DI** — either register the repo in
   [`injector.dart`](../lib/core/di/injector.dart) for app-wide reuse (the file
   has a commented example showing the shape:
   `getIt.registerLazySingleton<ExampleRepository>(...)`), or compose it in a
   `Provider` next to the controller, as `_template` does. Prefer the
   `injector.dart` route once more than one controller/screen needs the same
   repository instance.

6. **Add a route** — a path/name constant in
   [`routes.dart`](../lib/app/router/routes.dart) and a matching `GoRoute` in
   [`app_router.dart`](../lib/app/router/app_router.dart). Decide whether the
   screen belongs inside the bottom-nav `StatefulShellRoute` (a top-level tab,
   like `home`/`settings`) or pushed over the shell (like `_template`'s own
   `/example` route) — most new features are the latter.

7. **Generate code** — `dart run build_runner build --delete-conflicting-outputs`
   (or keep `dart run build_runner watch -d` running while you work) after
   touching any `@freezed`, `@JsonSerializable`, or `@riverpod` type.

8. **Test** — mock the repository (or data source) with `mocktail`, override
   the provider in a `ProviderScope` (or register the mock in `getIt` if the
   repo is DI-registered), and assert on `Result`/`AsyncValue` for both the
   success and failure branch.

This mirrors [`CLAUDE.md`](../CLAUDE.md)'s "Adding a feature" section — treat
that as the quick checklist and this doc as the worked example behind each
step.

## Rules of thumb

- Dependencies point inward: `presentation → domain ← data`.
- Never throw across layers — return `Result<T>`; controllers convert a
  `Result.failure` to `AsyncError` by rethrowing the `AppException` (exactly
  once, in the controller's load method — see `_template`'s `_load()`).
- Use `BaseApi`, never raw `Dio`.
- DTOs stay in `data/`; map to `domain/entities` before returning upward.
- In widgets/controllers, depend on Riverpod providers, never `getIt`.
- No cross-feature `data/`/`domain/` imports — collaborate via Riverpod
  providers or `go_router` navigation only.
- Run code-gen after touching `@freezed` / `@JsonSerializable` / `@riverpod`.
- `AppScaffold`/`AppButton`/`AppIconButton` for screens and buttons, never a
  bare `Scaffold` or Material button — see
  [docs/10-widget-catalog.md](10-widget-catalog.md).

See also: [docs/02-architecture.md](02-architecture.md) for how this slice
shape fits into the app's overall layering and DI boundary, and
[docs/04-networking-and-api.md](04-networking-and-api.md) for `BaseApi`
details.
