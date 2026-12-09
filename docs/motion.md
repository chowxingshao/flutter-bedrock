# Motion

Every motion in the app comes from one vocabulary (`AppMotion`, `AppDuration`, `AppCurve`, `AppScale`) and honours the OS reduced-motion setting. Features use the shared widgets below; they never hand-roll a controller for these motions or call flutter_animate directly (`tool/check_design_tokens.dart` enforces it, docs/rules/styling.md).

## Which motion for what

| Need | Use | Fires on |
| --- | --- | --- |
| Entrance of finite content, staggered lists | `AppReveal`, `AppReveal.list` | mount |
| Press feedback | `AppPressable` (built into `AppButton`, `AppCard`, ...) | press |
| Skeleton to content | `AppContentTransition` (built into `AppAsyncView`) | child change |
| Failed validation, wrong PIN | `AppShake` | `trigger` change |
| Favourite, like, add to cart | `AppPop` | `trigger` change |
| Draw the eye to a badge or dot | `AppPulse` | while `active` |
| Totals, points, stats | `AppCountUp` | `value` change |
| Icon or state swap | `AppSwap` | `value` change |
| Show more, inline detail | `AppExpand` | `expanded` change |
| Text shared between two routes | `AppTextHero` | route push/pop |

The new widgets live in `lib/shared/widgets/motion/`. Each has a catalog story.

## Engines

Each kind of motion has one engine, so the feel is consistent and reduced motion is handled in one place per kind.

- **Motor** (springs and fixed timelines that retarget mid-flight with velocity kept): response motion. `AppPressable` uses `AppMotion.press`; `AppCountUp` uses `AppMotion.count`. Resolve a preset with `AppMotion.resolve(context, preset)` so reduced motion becomes `NoMotion`. `NoMotion` jumps to a new target, but a builder given `from:` holds that start value on mount, so a widget that must show its target under reduced motion renders it directly instead (as `AppCountUp` does).
- **flutter_animate** (global defaults set in `bootstrap.dart`): mount reveals inside `AppReveal` only. It has no reduced-motion awareness, so features never call `.animate()`.
- **Native controllers**: on-demand timed effects fired after mount (`AppShake`, `AppPop`, `AppPulse`, `AppExpand`, and the catalog recipes).
- **`AnimatedSwitcher`**: `AppSwap`.

For a one-off native transition, the `AppMotion.duration`, `AppMotion.fade`, `AppMotion.offset` and `AppMotion.curve` helpers apply reduced motion for you.

## Triggers

`AppShake` and `AppPop` replay whenever `trigger` changes (compared with `!=`). The first value is the baseline and never plays. A change in the middle of a play restarts it. There is no controller to hold.

Use a counter, not a bool, when the same event can repeat: a bool that is already `true` does not change on the second failure, so nothing would play.

```dart
AppShake(
  trigger: state.failedAttempts, // incremented on every failed sign-in
  child: form,
)
```

Do not pass an object you build fresh on every rebuild as the trigger: it differs each time and replays on every rebuild. The login screen is the worked example (`login_screen.dart` bumps `_failedAttempts` in the same `setState` that sets the error).

`AppPulse` is level-driven instead: it beats while `active` is true (`repeats`, default 3, `null` for until inactive), eases back to rest when `active` turns false, and restarts when it turns true again.

## Meaning never rides on motion alone

Motion is reinforcement. A shake needs error text next to it; a pulse needs a semantics label on its child; a swap must not be the only sign that a state changed. Keep any repeating motion under three flashes a second (`AppPulse` scales only and one beat takes 1.2 s).

## Reduced motion

`context.reduceMotion` (the OS "remove animations" setting) decides. Reduced motion skips movement, never meaning.

| Motion | Under reduced motion |
| --- | --- |
| `AppShake` | No movement. The error text carries the meaning. |
| `AppPop` | No scale; the child stays at rest. |
| `AppPulse` | Still; the child stays visible and its semantics label carries the meaning. |
| `AppCountUp` | Renders the final value directly (no Motor builder). |
| `AppSwap` | Cross-fades at `AppMotion.fade` (`AppDuration.micro`), no scale. |
| `AppExpand` | Snaps to the new size. |
| `AppTextHero` | Hero is off (`HeroMode`); the route just changes. |
| Dialogs (`AppDialogMotion.of(context)`) | Zero-duration transition and no scale. |
| `AppScaffold` scroll-to-top button | Appears and disappears instantly. |
| Splash | The Lottie does not play; it shows its last frame and the splash completes at once. |
| Flip card recipe | Instant face swap. |
| Success check recipe | Drawn complete at once. |
| `AppReveal`, `AppContentTransition`, shell tab fade | Skip or cross-fade as before. |

If reduced motion turns on while a motion is running, the widget stops it and shows the rest state (`AppExpand` jumps to its end size). The exception is `AppSwap`: a switch already running finishes its short fade.

## Recipes

### Shared element (Hero)

Use `AppTextHero` on both sides with the same tag. It wraps a `Hero`, blends the two text styles in flight so the font does not jump (the shuttle supplies a complete `DefaultTextStyle`, so it needs no `Material`), and turns itself off under reduced motion. `maxLines` can bound a short heading; a heading that must show its whole text goes in a height-bounded scroll view instead.

For a list row, `AppListTile.titleHeroTag` makes the row's title the hero. The Items feature is the worked example:

- `items_screen.dart` gives each row `titleHeroTag: itemNameHeroTag(item.id)` and passes the item name as the route `extra`, always.
- `item_detail_screen.dart` renders `AppTextHero` with the same tag above the async view, in a `SingleChildScrollView` capped at 30% of the screen height, so a long name stays fully readable and Edit and Delete stay on screen.
- `app_router.dart` reads `extra` as `initialName`.

The first-frame rule: a hero flies only if the destination route has a hero with the same tag in its first frame. Detail data usually arrives after a loading frame, so the detail heading must not sit inside `AppAsyncView` (during the content cross-fade it would also duplicate the tag). Seed it from `extra` (the name the list already has), switch to the loaded name when it arrives, and accept that a deep link without `extra` shows no flight.

Heroes fly between routes in one overlay: from the shell-branch list to a detail route on the root navigator works (a test covers it). Heroes do not fly between separate navigators that never share a transition, so check a new pair of routes with a push test.

### Flip card and success check

`lib/catalog/motion_recipes.dart` holds both as consumer example code, shown in the catalog's "Motion recipes" showcase. Copy one into a feature when a product needs it; they are deliberately not shared API.

## Testing motion

Pump real durations, not zero: `await tester.pump(AppDuration.moderate)` then assert. Finite motions settle, so `pumpAndSettle` works for them. An endless `AppPulse` (`repeats: null`) never settles, so use `pump(duration)` there.

`tester.hasRunningAnimations` is unreliable under the shared `pumpApp` and `pumpRouter` helpers: an ambient ticker keeps it true. Assert the motion's own state instead (a position, a scale, a controller's status). A bare `MaterialApp` host does not have that ticker.

Reduced motion: wrap the widget in `MediaQuery(data: MediaQueryData(disableAnimations: true), ...)`. For dialogs and routes above `home`, which sit outside that wrapper, set `tester.platformDispatcher.accessibilityFeaturesTestValue` to `FakeAccessibilityFeatures(disableAnimations: true)` instead, and reset it with `addTearDown`.
