# Feature template

Copy this folder to scaffold a new feature (e.g. `attendance`, `leave`,
`overtime`). It demonstrates the **feature-first + layered (lite Clean
Architecture)** pattern every feature follows. Delete the `Example*` files and
replace them with your real types.

## Layers

```
<feature>/
├── data/
│   ├── datasources/   # talk to the network (BaseApi) or local DB (Drift)
│   ├── models/        # DTOs: Freezed + json_serializable, with toEntity()
│   └── repositories/  # *Impl: combine sources, map DTO->entity, return Result
├── domain/
│   ├── entities/      # plain, framework-free business objects
│   └── repositories/  # abstract interface (the contract the UI depends on)
└── presentation/
    ├── controllers/   # @riverpod Notifier/AsyncNotifier (state + actions)
    ├── screens/       # full pages (ConsumerWidget)
    └── widgets/       # feature-specific widgets
```

## Rules of thumb

- **Dependencies point inward.** `presentation` → `domain` ← `data`. The
  domain layer imports nothing from data/presentation.
- **Never throw across layers.** Data sources and repositories return
  `Result<T>` (`core/result`). Controllers convert a `Result.failure` into an
  `AsyncError` by rethrowing the `AppException`.
- **Use `BaseApi`, not raw `Dio`.** It returns typed `Result`s and maps
  transport errors to `AppException`s for you.
- **DTOs stay in `data/`.** Map them to `domain/entities` before returning.
- **Expose services via Riverpod**, not GetIt, inside widgets/controllers.
  Compose the repository in a `Provider` (see `example_controller.dart`) or
  register it in `core/di/injector.dart` for app-wide reuse.
- **Run code-gen** after adding `@freezed`, `@JsonSerializable`, or `@riverpod`
  types: `dart run build_runner watch -d`.

## Wiring a real screen

Add a route in `lib/app/router/routes.dart` + `app_router.dart`, then render
the controller's `AsyncValue` with `AppAsyncView` (see `example_screen.dart`),
which also gets the screen the shared fade-through content transition
(`AppContentTransition`) between its loading/error/empty/data states for free.
