# 08 · Testing

How to test this app — especially **screen (widget) tests** that render a real
screen with **faked data and no login / no network**.

## Why it's easy here

The DI split (see [02-architecture](02-architecture.md)) is what makes this
work: every repository is exposed as a plain, overridable Riverpod `Provider`
(e.g. `exampleRepositoryProvider`), and the signed-in user is a plain
`Provider<CurrentUser?>` (`currentUserProvider`). A test swaps those out with
`ProviderScope(overrides: [...])`; the `@riverpod` controllers keep running
exactly as in production but now read your fakes. No `BaseApi`, no HTTP, no
session/token.

```
Screen → controller (@riverpod) → repositoryProvider  ← override this with a fake
                                   currentUserProvider ← override for "logged in"
```

## Running tests

```bash
flutter test                          # everything
flutter test test/shared/widgets/     # one folder
flutter test test/core/session/       # one folder
flutter test test/app/shell/app_bottom_navigation_bar_test.dart  # one file
```

## The test harness

Two shared helpers live under `test/support/`:

- **`pump_app.dart`** — `pumpApp(tester, widget, {overrides, surfaceSize, settle})`
  wraps a widget in a `ProviderScope` + the app theme (so `context.appColors` /
  `context.appText` resolve) + the localization delegates (so `context.l10n`
  resolves), then `pumpAndSettle`s so the controllers' async `build()` finishes
  (loading → data). Pass `surfaceSize` for tall/scrolling screens (the default
  test window is only 800×600, which overflows some screens and leaves lazy-list
  items unbuilt); pass `settle: false` for a screen with a continuous animation
  (e.g. a looping Lottie header) that would otherwise hang `pumpAndSettle`
  forever.
- **`fakes.dart`** — `fakeUser` (`roles: {'user'}`) and `fakeAdmin`
  (`roles: {'admin'}`) `CurrentUser`s for "logged-in" and role-gated states.
  `roles` is an **open string set** — this template makes no assumption about
  what role values your backend uses; adjust the fakes to match your own.
  There's also `fakeLogger` — a plain `AppLogger()` — for
  `loggerProvider.overrideWithValue(fakeLogger)` whenever a screen's
  controller logs directly (`loggerProvider` otherwise reads `getIt<AppLogger>()`,
  which is never registered in a widget test since no `bootstrap.dart` DI setup
  runs).

## Writing a screen test — the recipe

1. **Fake the repository** with `mocktail`. `Mock` supplies every method; you
   only stub the ones the screen actually triggers on load.
2. **`pumpApp`** the screen, overriding the repository provider (+
   `currentUserProvider` when the screen gates on role).
3. **Assert** on injected text or a widget type.

The example below follows [`lib/features/_template`](../lib/features/_template)
— the reference feature slice this template ships in place of any real
backend feature. Copy this shape for your own features' screens.

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/features/_template/domain/entities/example.dart';
import 'package:flutter_bedrock/features/_template/domain/repositories/example_repository.dart';
import 'package:flutter_bedrock/features/_template/presentation/controllers/example_controller.dart';
import 'package:flutter_bedrock/features/_template/presentation/screens/example_screen.dart';
import 'package:mocktail/mocktail.dart';

import '../../support/fakes.dart';
import '../../support/pump_app.dart';

class MockExampleRepository extends Mock implements ExampleRepository {}

void main() {
  testWidgets('renders examples from the repository', (tester) async {
    final repo = MockExampleRepository();
    when(repo.getExamples).thenAnswer(
      (_) async => const Success([Example(id: 1, name: 'First example')]),
    );

    await pumpApp(
      tester,
      const ExampleScreen(),
      overrides: [
        exampleRepositoryProvider.overrideWithValue(repo),
        currentUserProvider.overrideWithValue(fakeUser),
      ],
    );

    expect(find.text('First example'), findsOneWidget);
  });
}
```

## Patterns

- **Data + empty** — stub the repo with a list / an empty list; assert the
  data widget is present / the `AppEmptyState` shows instead.
- **Role gating** — pump the same screen twice with
  `currentUserProvider.overrideWithValue(fakeUser)` vs `fakeAdmin`; assert a
  `RoleGate`-wrapped action appears only for the role that passes its
  predicate (see [10 · Widget Catalog § Role-gated UI](10-widget-catalog.md#role-gated-ui-rbac)).
- **Navigation** — mount the screen inside a minimal real `GoRouter` with a
  stub destination, tap, and assert the destination renders (avoids brittle
  `GoRouter` mocking).
- **Tall / scrolling screens** — pass `surfaceSize: const Size(1200, 2400)` so
  nothing overflows and lazy lists build (e.g. a screen with a long list or a
  lot of vertical content).

## Faking with mocktail — tips

- **Stubbing:** for a no-arg method use the tear-off — `when(repo.getExamples)`;
  for a method with arguments use a closure with matchers —
  `when(() => repo.getExample(any()))`. Only specify the arguments the caller
  actually passes.
- **Return `Result`:** `Success(value)` / `Failure(exception)` from
  `core/result`. Async methods: `.thenAnswer((_) async => Success(...))`.
- **`any()` for non-primitives** needs a fallback registered once:
  `setUpAll(() => registerFallbackValue(DateTime(2020)));` (primitives — String,
  int, bool… — don't need this).
- **Streams:** stub a stream-returning method with a fixed `Stream<T>` (e.g.
  `const Stream<MyEvent>.empty()` for "no events") rather than driving a real
  one through the fake.

## Gotchas

- **`Override` import.** The element type of `ProviderScope.overrides` isn't
  re-exported by the main Riverpod barrel in 3.x — `pump_app.dart` imports it
  from `package:flutter_riverpod/misc.dart`. You rarely need it directly
  (list literals infer), but that's where it lives.
- **Assert on injected values or types**, not on exact l10n strings you didn't
  verify — use the entity text you passed in (a name, a title) or
  `find.byType(SomeWidget)`. That keeps tests robust to copy changes.
- **Only stub what's called.** mocktail throws on an unstubbed call — a useful
  signal that a screen hit the repo in a way you didn't expect.
- **`tester.tap` on an *enabled* `AppPressable` needs a `pumpAndSettle()`
  afterward** — the press-release spring is still running a transient ticker
  at teardown otherwise, tripping `debugAssertNoTransientCallbacks`. A spring
  settles (unlike a looping Skeletonizer shimmer), so this always terminates.
  **Skip the settle when the target is disabled** (a loading `AppButton`, a
  null `onTap`) — no press ever registers, so there's no spring to settle; if
  the same widget also shows its own looping animation (a spinner, a shimmer)
  while disabled, `pumpAndSettle()` would hang on *that* instead. To assert a
  *mid-press* value instead, drive the gesture manually —
  `tester.startGesture(...)`, then `pump()` (let the pressed `WidgetState`
  reach the tree) followed by `pump(duration)` (advance the spring), never
  `tester.tap` — and key assertions off the **settled** value with a
  `closeTo` tolerance: a snappy spring can overshoot slightly past its target
  before resting, so don't assert an exact midpoint or an exact `1.0` on
  release.
- **What settles vs. what hangs forever under `pumpAndSettle()`.** Every
  Motor spring (`AppPressable`, `AppAnimatedNumber`, the loading overlay's
  backdrop/scale ramp) and every flutter_animate reveal (`AppReveal`) settles
  — `pumpAndSettle()` is safe on all of them. Exactly three things don't: a
  `Skeletonizer`-wrapped loading skeleton (its shimmer effect, from
  `AppSkeletonizerScope`, loops continuously), the loading overlay's spinner
  (`AppLoadingIndicator`), and a screenshot capture taken while either is
  still on screen. Use a bounded `pump(duration)` around those instead of
  `pumpAndSettle()`.
- **Never wrap `AppReveal`/`AppAnimatedNumber` (or anything built on
  `SingleMotionBuilder`) around a `ListView.builder` row.** Both play once
  (reveal) or settle-then-retarget (count) *for their position in the tree*
  — a recycled row (scrolled out and back into view) reuses the same
  element for a different data item, so it re-reveals or counts from the
  previous row's leftover value instead of its own. Use them only on
  finite/above-the-fold content (a fixed stats row, a bounded `Column`),
  never inside an `itemBuilder`.

## What's covered

```
test/
├── support/           # pump_app.dart, fakes.dart — the harness above
├── core/               # error mapping, session manager, locale controller, BaseApi, Result
├── shared/
│   ├── theme/          # AppMotion
│   ├── utils/          # AppHaptics
│   └── widgets/        # AppButton, AppPressable, AppReveal, AppAnimatedNumber,
│                        # AppContentTransition, AppFilterChipsBar, AppSearchBar,
│                        # feedback/ (LoadingOverlay, skeleton)
├── app/shell/           # ShellBranchContainer, AppBottomNavigationBar
├── screenshots/         # screenshot_util.dart — capture helper (see below)
└── l10n_test.dart       # ships every supported locale; spot-checks a couple of keys
```

There's no `test/features/` folder — this template ships no real backend
feature to test end-to-end, only [`lib/features/_template`](../lib/features/_template)
as a pattern to copy. When you add a real feature, add its screen test next to
it the way the recipe above shows, mocking that feature's own repository.

`test/screenshots/screenshot_util.dart` is a `captureScreen`/`captureBothThemes`
helper for full-screen PNG captures of a screen with faked data (`flutter test
--update-goldens test/screenshots`) — useful once you have real screens to
document visually. It renders with no custom font (so it doesn't hit the
network for a Google Font under `flutter test`) across the app's two
representative theme worlds (one light, one dark); treat a diff as "re-run
with `--update-goldens`", not a failure, since the fallback font differs from
the shipped one. There are no committed screenshots in this template — add
your own screen test alongside it once you have screens worth capturing.
