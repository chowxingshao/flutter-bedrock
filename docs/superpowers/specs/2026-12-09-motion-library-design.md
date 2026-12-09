# Common motion library — design

Sub-project 9 of the [production-readiness roadmap](../2026-12-07-production-readiness-roadmap.md). Approved with the owner on 2026-12-09.

## Goal

Features stop hand-rolling animations. The template gains six shared motion widgets for the motions production apps reach for most often, documented recipes for three rarer ones, one consistent reduced-motion rule across all motion in the app (closing the gaps the roadmap found), and a token guard that keeps new code on the motion vocabulary. Shared widgets ship in production builds; this is not a dev-only feature.

## Decisions

| Question | Decision |
| --- | --- |
| Shape | A mix (roadmap option D): shared widgets for the common motions, recipes for the rest. |
| Tier 1: shared widgets | `AppShake`, `AppPop`, `AppPulse`, `AppCountUp`, `AppSwap`, `AppExpand`. |
| Tier 2: recipes, no shared API | `Hero` list → detail (worked example in Items), flip card and drawn success check (both in a catalog showcase). |
| Cut | Wobble (a shake variant), jump/hop (covered by pop), confetti (needs a package, rare), parallax, shimmer (`Skeletonizer` covers it), swipe-to-dismiss (`Dismissible`), pull-to-refresh (`RefreshIndicator`, already in Items), a staggered entrance for lazily built lists (replays on recycle; `AppReveal.list` covers finite lists). |
| Triggering one-shot motions | A trigger value: the widget replays whenever `trigger` changes (`!=`). No controller API. Repeated identical events use a counter, not a bool. |
| Continuous motion | `AppPulse` takes `active: bool` plus a repeat cap (default 3; `null` means until inactive). |
| Reduced motion | Skip movement, never meaning (table in section 3). No haptic or colour substitutes. |
| Existing gaps | Closed here: dialog motion and dialog scale, `AppScaffold`'s scroll-to-top, the splash Lottie, `AppMotion.stagger` off the duration scale, `AppPressable`'s local press scales. |
| Token guard | Two new rules in `tool/check_design_tokens.dart`: `Curves.` outside `lib/shared/theme/`, and importing `flutter_animate` outside `lib/shared/` and `lib/bootstrap.dart`. Scale literals are not checked. |
| Worked examples | The login form shakes on a failed sign-in; the item name is a `Hero` from the Items list to the detail screen. |
| Engines | Approach A: per kind of motion, extending `AppMotion`'s existing split (below). |
| Dependencies | None added or upgraded. `flutter_animate`, `motor` and `lottie` are already present. No native changes. |

### Engine rule (approach A)

- **Motor** drives *response* motion that must retarget mid-flight: press feedback (`AppPressable`) and `AppCountUp`.
- **flutter_animate** drives *mount reveals* only (`AppReveal`), unchanged.
- **Native controllers and implicit widgets** drive *on-demand timed effects* and route-bound transitions: `AppShake`, `AppPop`, `AppPulse`, `AppExpand` (an `AnimationController` each) and `AppSwap` (`AnimatedSwitcher`).

Rejected: building everything on flutter_animate effects (replaying needs a changed key, which rebuilds the child's state and would clear a shaking form's fields, or a controller passed in; every widget would still need its own reduced-motion check, and more API would sit on a `^` constraint), and building everything on Motor springs (shake and pulse are timed patterns, not springs; an endless pulse is awkward in Motor).

## 1. Components

### `lib/shared/widgets/motion/`

```
lib/shared/widgets/motion/
  triggered_motion.dart   mixin for AppShake/AppPop: trigger change detection, replay, reduced-motion short-circuit, disposal
  app_shake.dart
  app_pop.dart
  app_pulse.dart
  app_count_up.dart
  app_swap.dart
  app_expand.dart
```

`triggered_motion.dart` holds a `State` mixin, not a widget, so it needs no story. No widget here changes the child's layout size (shake and pop and pulse are paint transforms), and none keys or rebuilds the child, so the child's state survives every replay.

### The six widgets

| Widget | API | Behaviour | Engine and timing |
| --- | --- | --- | --- |
| `AppShake` | `trigger: Object?`, `child` | A horizontal shake that settles back: +d, −d, +d/2, −d/2, 0 (keyframe ratios private to the widget). Never plays on first build; plays when `trigger` changes; a change mid-shake restarts from the start. | `AnimationController`, `AppDuration.moderate`; d = `AppMotion.shakeDistance` |
| `AppPop` | `trigger: Object?`, `child` | Scales up to `AppScale.pop` and settles back to 1 with `AppCurve.overshoot` (finally giving that curve a use). Same trigger rules as `AppShake`. | `AnimationController`, `AppDuration.moderate` |
| `AppPulse` | `active: bool`, `repeats: int? = 3`, `child` | Scale breathing between 1 and `AppScale.pulse` while `active`, for at most `repeats` cycles (`null`: until inactive). When `active` turns false mid-cycle it eases back to 1 and stops. false → true restarts it. Scale only, no opacity: one cycle takes 1.2 s, far under three flashes a second. | `AnimationController`, `AppDuration.slow` each way |
| `AppCountUp` | `value: num`, `format: String Function(double)?`, `from: num?`, `style: TextStyle?` | Shows `value` and animates to each new one; a new value mid-count retargets with velocity kept. With `from`, counts from it to `value` on mount; without, shows `value` on mount. Default format rounds to an integer. Uses tabular figures so digits don't jitter. Semantics expose only the final formatted value, never intermediate numbers. | Motor `SingleMotionBuilder` with `AppMotion.resolve(context, AppMotion.count)` (the current `docs/motion.md` recipe, promoted) |
| `AppSwap` | `value: Object?`, `child` | Swaps with scale and fade whenever `value` changes. Keys the child by `value` internally (`KeyedSubtree(key: ValueKey(value))`), so callers cannot forget the key `AnimatedSwitcher` needs. The incoming child scales from `AppScale.swapIn` to 1 and fades in; the outgoing one fades out. Children are stacked centred during the swap. | `AnimatedSwitcher`, `AppDuration.normal`, `AppCurve.enter` in / `AppCurve.exit` out |
| `AppExpand` | `expanded: bool`, `child`, `alignment: AlignmentGeometry = AlignmentDirectional.topStart` | Animates height between 0 and the child's natural height. The child's state is kept while collapsed. Once fully collapsed (not during the animation) the child is `Offstage`, its tickers are off (`TickerMode(enabled: false)`), and it is excluded from focus (`ExcludeFocus`) and semantics (`ExcludeSemantics`), as `ExpansionTile` handles a closed tile. Starts in its `expanded` state without animating. | `AnimationController` + `SizeTransition` in a `ClipRect`, `AppDuration.normal`, `AppCurve.swap` |

`AppExpand` uses `SizeTransition`, not `AnimatedSize`: `AnimatedSize` would drop the child (and its state) on collapse and cannot keep collapsed content out of focus traversal.

`AppContentTransition` stays as it is (the skeleton → content fade-through); `AppSwap` is not a generalisation of it.

Typical composition, a favourite toggle: `AppPop(trigger: favouritesAdded, child: AppSwap(value: isFavourite, child: AppIcon(...)))`, where `favouritesAdded` increments only when a favourite is added, so un-favouriting swaps without popping.

## 2. Tokens

| File | Addition |
| --- | --- |
| `lib/shared/theme/resources/app_scale.dart` | `pressSubtle` 0.98, `press` 0.96, `pressStrong` 0.92 (moved from `AppPressable`'s local `_scaleSubtle`/`_scaleModerate`/`_scaleStrong`), `pop` 1.2, `pulse` 1.12, `swapIn` 0.8, `dialogIn` 0.94. `dialogIn` is its own name, not `pushedBack`: the two mean different things although both are 0.94 today. |
| `lib/shared/theme/resources/app_duration.dart` | `stagger` 60 ms, a real step on the scale. `AppMotion.stagger` becomes `= AppDuration.stagger`; the feel does not change. |
| `lib/shared/theme/app_motion.dart` | `shakeDistance` 8.0 (logical pixels). The class doc gains the engine rule above. |

## 3. Reduced motion

`context.reduceMotion` (`MediaQuery.disableAnimationsOf`) decides. The new widgets go through `AppMotion`'s resolvers where one fits, per `context_x.dart`'s own doc.

| Motion | Under reduced motion |
| --- | --- |
| `AppShake` | No movement. Meaning comes from the error text, which `docs/motion.md` requires alongside any shake. |
| `AppPop` | No scale; the child is shown at rest. |
| `AppPulse` | Still. The child stays visible; its semantics label carries the meaning. |
| `AppCountUp` | Jumps to the final value (`NoMotion` through `AppMotion.resolve`). |
| `AppSwap` | A cross-fade at `AppMotion.fade` (`AppDuration.micro`), no scale. Same rule as `AppContentTransition`. |
| `AppExpand` | Snaps to the new size. |
| `Hero` (Items) | Off: `HeroMode(enabled: !context.reduceMotion)`. |
| Flip recipe | Instant face swap. |
| Success check recipe | Drawn complete at once. |

If reduced motion switches on while a motion is running, the widget stops it and shows the rest state on the next build.

### Gap fixes

- **Dialogs.** `AppDialogMotion.style` (a `const AnimationStyle`) becomes `AppDialogMotion.of(BuildContext)`, which returns zero durations under reduced motion (through `AppMotion.duration`). Its three call sites change: `app_confirm_dialog.dart`, `app_custom_dialog.dart` and `features/app_gate/presentation/widgets/update_prompt.dart`. `AppDialogLayout` (`app_dialog.dart`) skips its `ScaleTransition` under reduced motion and otherwise scales from `AppScale.dialogIn` instead of the literal 0.94.
- **Scroll-to-top.** `AppScaffold`'s `_ScrollToTop` resolves its `AnimatedScale`/`AnimatedOpacity` durations through `AppMotion.duration`, so the button appears and disappears instantly under reduced motion.
- **Splash.** `splash_screen.dart` does not play the Lottie under reduced motion; it holds on the last frame and proceeds on the same timing it uses after the animation today.
- **Shell tab fade.** Already jumps under reduced motion; unchanged.
- **`AppPressable`.** Reads its three intensities from the new `AppScale` tokens; behaviour unchanged.

## 4. Token guard

Two rules join `tool/check_design_tokens.dart`, each honouring the existing `// token-ok: <reason>` escape (on the line or the line above):

1. **Curves from `AppCurve`.** Any `Curves.` reference in `lib/` outside `lib/shared/theme/` fails: "use AppCurve". There are no existing violations.
2. **Motion through shared widgets.** Importing `package:flutter_animate/` in `lib/` outside `lib/shared/` and `lib/bootstrap.dart` fails: "use the shared motion widgets (AppReveal and lib/shared/widgets/motion/)". It checks the import, not `.animate(`, because `Tween(...).animate(parent)` is an ordinary native call. Today only `bootstrap.dart` and `AppReveal` import it.

Generated files (`*.g.dart`, `*.freezed.dart`) are skipped as the tool already skips them. `docs/rules/styling.md` gains two entries, "Curves from AppCurve" and "Motion through shared widgets", each with Incorrect/Correct code and the check that enforces it, keeping `test/tool/docs_rulebook_test.dart` green. The tool's header comment lists the two new rules.

## 5. Worked examples

### Login shake

`login_screen.dart` gains `int _failedAttempts`, incremented in the same `setState` that sets `_error = true` after a failed `signIn`. The form's fields (not the whole screen, not the app bar) are wrapped in `AppShake(trigger: _failedAttempts)`. Local validation failures do not shake; they already show inline field errors. The existing error text stays.

### Items `Hero`

- The list row's item name and the detail screen's heading share the tag `item-name-<id>`.
- A flight shuttle blends the list's and the detail's text styles so the font does not jump mid-flight, and wraps the text in a transparent `Material` so it renders correctly in the overlay.
- `HeroMode(enabled: !context.reduceMotion)` turns it off under reduced motion.
- **First-frame risk.** The detail heading sits inside `AppAsyncView`. If the detail route's first frame is the loading state, the `Hero` has no destination and silently does not fly. The plan's first Items task checks this (a widget test pumping the push). If the first frame is the loading state, the list passes the name it already has as the route's `extra`, and the detail screen renders that heading immediately, outside `AppAsyncView`, while the rest loads; once the item arrives the heading shows the loaded name. A deep link without `extra` shows the loaded heading as today, with no flight. If the first frame is already the data state (the Drift cache may make it synchronous), this step is skipped and recorded.

## 6. Catalog

- Six stories under `lib/catalog/stories/motion/`, registered above the `// bedrock:anchor` in `story_registry.dart`; `test/catalog/story_coverage_test.dart` requires them. One-shot stories (`AppShake`, `AppPop`, `AppSwap`, `AppCountUp`) have a "Play" (or "Change") button that bumps the trigger or value; `AppPulse` has an `active` toggle and a repeats knob; `AppExpand` has an `expanded` toggle. The catalog root's existing reduced-motion control applies to all of them.
- A new **"Motion recipes"** showcase next to "Motion engine" in `catalog_showcases.dart`, with its code in `lib/catalog/motion_recipes.dart` (consumer example code, not shared API):
  - **Flip card**: tap to flip; `Transform` with a perspective `rotateY`, the back face shown past 90°; an instant swap under reduced motion. Native controller, `AppDuration.slow`, `AppCurve.swap`.
  - **Success check**: a `CustomPainter` drawing a check path trimmed by `PathMetric` progress; drawn whole under reduced motion. `AppDuration.moderate`, `AppCurve.enter`. Drawn rather than Lottie, so no new asset.
- Catalog strings stay English-only literals, as for every catalog story.

## 7. Docs

- **`docs/motion.md`** is rewritten around a "which motion for what" table: the six new widgets plus `AppReveal`, `AppPressable` and `AppContentTransition`; the engine rule; the trigger rule ("use a counter, not a bool, when the same event can repeat"); "never carry meaning by motion alone" (a shake needs error text, a pulse needs a semantics label); the reduced-motion table; the three recipes (Hero with the first-frame note and the shuttle, flip, check) pointing at the Items code and the catalog showcase; and a testing note (an endless `AppPulse` never settles, so tests use `pump(duration)` rather than `pumpAndSettle`; a finite one settles).
- **`docs/ui-conventions.md`** keeps its link to `docs/motion.md`, adding one line on reaching for the shared motion widgets.
- **`docs/rules/styling.md`**: the two new entries (section 4).
- **`CHANGELOG.md`**: an entry with Kuala Lumpur date and time.
- **Roadmap**: sub-project 9's Status log entry and carry-forward notes; the header's status line.

## 8. Tests

- **`test/shared/widgets/motion/`**, one file per widget:
  - `AppShake`/`AppPop`: no play on first build; plays when the trigger changes; no play when it is rebuilt with an equal trigger; restarts when it changes mid-play; nothing moves under `disableAnimations`; the child's state (a `TextField`'s text) survives a replay.
  - `AppPulse`: a finite pulse settles (`pumpAndSettle` completes) after `repeats` cycles; `repeats: null` keeps running until `active` turns false, then returns to scale 1; false → true restarts; still under `disableAnimations`.
  - `AppCountUp`: shows `value` on mount without `from`; counts from `from`; retargets mid-count; uses `format`; semantics expose only the final value; jumps under `disableAnimations`.
  - `AppSwap`: swaps on a `value` change and not on a rebuild with the same value; no scale under `disableAnimations`.
  - `AppExpand`: starts in its state without animating; animates height; a collapsed child keeps its state, is offstage, and is excluded from focus and semantics; snaps under `disableAnimations`.
- **Gap fixes**: dialogs open and close without a scale or duration under `disableAnimations` (`app_dialog` tests); `_ScrollToTop` toggles instantly; the splash does not animate its Lottie under `disableAnimations`; `AppPressable`'s existing tests pass unchanged on the tokens.
- **Token guard**: tool tests for each new rule (a violation, an allowed location, the `token-ok` escape), alongside the existing rule tests.
- **Worked examples**: a login widget test that a failed sign-in moves the form and a successful one does not; an Items widget test that both screens hold a `Hero` with the same tag, and that the flight happens (or, if the `extra` seed is added, that the detail heading is present on its first frame).
- **Catalog**: `story_coverage_test.dart` passes with the six stories; a smoke test that the "Motion recipes" showcase builds and its flip and check respond to a tap.
- **Goldens**: none added; motion is tested by behaviour.
- **Emulator**: no new flow. The existing 9 flows in `integration_test/bedrock_test.dart` must still pass (the login and Items changes run through them).

## Out of scope

Everything in the "Cut" row; a controller API for the motions; haptic or colour substitutes under reduced motion; checking scale literals in the token guard; changing `AppContentTransition`, `AppReveal` or the shell tab fade; new Lottie assets; a staggered entrance for lazily built lists.

## Verification

- `flutter test --no-pub`, `flutter analyze --fatal-infos --fatal-warnings`, `dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver`.
- `dart run tool/check_architecture.dart`, `check_native_config.dart`, `check_design_tokens.dart` (with the two new rules, clean on the codebase), `check_material_icons.dart`, `check_rulebook.dart`.
- `flutter test integration_test/bedrock_test.dart --flavor dev -d emulator-5554`: 9/9.
- Manual: the catalog's six stories and "Motion recipes" with reduced motion on and off; the login shake and the Items `Hero` on the emulator. Not verifiable here: iOS on a device (CI builds iOS on the PR only).

## Done when

- The six widgets ship in `lib/shared/widgets/motion/` with behaviour tests and catalog stories.
- The "Motion recipes" showcase exists with the flip card and the success check.
- The login form shakes on a failed sign-in and the Items name flies to the detail screen.
- The reduced-motion gaps are closed and the tokens are moved.
- `check_design_tokens` enforces both new rules, with rulebook entries.
- `docs/motion.md` is rewritten; the CHANGELOG and the roadmap are updated.
- Every check, test and the 9 emulator flows pass.
