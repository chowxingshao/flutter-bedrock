# 14 · Skeleton Loading

How every first-load "shimmer" placeholder in this app is built: never a
hand-drawn parallel copy of a card, always the **real widget** rendered with
sample data and auto-boned by [`skeletonizer`](https://pub.dev/packages/skeletonizer).

## Why

A hand-drawn skeleton (a `Container` here, a `SizedBox` there, eyeballed to
"look about right") is a second copy of the real card's layout, maintained by
hand. It drifts: an avatar placeholder sized `32×32` when the real avatar is
`24`, a skeleton with 2 body lines when the real card shows 3, a missing chip
row the real card has.

`skeletonizer` renders the **real widget tree** and paints "bone" placeholders
over its actual geometry (text, avatars, chips, spacing — everything).
Text/avatar/chip/spacing match by construction, because it's the same
widget. This is the only approach that structurally guarantees the skeleton
can't drift from the card it stands in for.

## The rule

**Never hand-draw a skeleton.** If you're building a loading placeholder for
a card, list row, or screen section, it must render the *real* widget with a
hard-coded sample instance of its data, wrapped in a `Skeletonizer`. Reach for
`Container`/`SizedBox`/`DecoratedBox` boxes only inside the narrow fallbacks in
[Pattern 3](#pattern-3-hand-built-bone-layout-narrow-fallback) below — never as
the default approach.

## App-wide setup (already done — don't re-wire this)

[`AppSkeletonizerScope`](../lib/shared/widgets/feedback/app_skeletonizer_scope.dart)
wraps the whole app once, in `app.dart`'s `MaterialApp.router` `builder:`. It
sets a `SkeletonizerConfig` that every `Skeletonizer` in the tree inherits:

- **Effect** — a shimmer sweep in the theme's `shimmer` (base) /
  `surface@55%` (highlight) tokens, matching whatever `AppColorScheme` /
  dark-mode world is active. Swapped to a static `SolidColorEffect` when
  `context.reduceMotion` (the OS "reduce motion" setting) is on.
- **`ignoreContainers`** left at the package default (`false`) — `AppCard`/
  `Container` fills get boned too, alongside their text/icon/box contents, for
  one uniform shimmering shape.
- **`textBorderRadius`** from `AppRadius.sm`, so boned text reads as rounded
  bars, not sharp rectangles.

Because of this, **you never pass `effect:`/`ignoreContainers:`/etc.
yourself** when writing a skeleton — a plain `Skeletonizer(child: ...)`
inherits everything. Only override a field on a specific `Skeletonizer`
instance if that one card genuinely needs something different (rare — none do
today).

## The three patterns

Try them in this order; only drop to the next one when the widget you're
skeletonizing can't be built the simpler way.

### Pattern 1: tile-shaped cards → `AppCardTileSkeleton`

If the real card is (or can be) an [`AppCardTile`](../lib/shared/widgets/app_card_tile/app_card_tile.dart)
— leading slot, title/subtitle/detail column, trailing slot — you don't write
a new skeleton at all. `AppCardTileSkeleton` already renders a real
`AppCardTile` with sample text under a `Skeletonizer`; just toggle the same
regions your real tile shows:

```dart
// Placeholder for an icon + name row, no subtitle/trailing:
const AppCardTileSkeleton(hasLeading: true)

// Placeholder for a card with subtitle + a trailing chip:
const AppCardTileSkeleton(hasSubtitle: true, hasTrailing: true)
```

See [`app_card_tile_skeleton.dart`](../lib/shared/widgets/app_card_tile/app_card_tile_skeleton.dart).
This is the right fit for the majority of list-row cards a real feature will
add (anything icon-and-text shaped) with zero bespoke code.

### Pattern 2: bespoke cards → render the real widget with sample data

When the real card isn't a plain tile (a divided body row, an accent-strip
card, a card with a chip row and a media block, …), write a small skeleton
class that constructs the real widget with a hard-coded sample instance,
wrapped in `Skeletonizer`. For example, once a feature (copied from
`lib/features/_template/`) has a real `ExampleCard` widget over its `Example`
entity:

```dart
/// Sample data for the skeleton — long enough that every maxLines the real
/// card uses actually wraps, so the bone count matches (see [ExampleCard]).
final _sampleExample = Example(id: 0, name: 'Sample example name');

class ExampleCardSkeleton extends StatelessWidget {
  const ExampleCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Skeletonizer(child: ExampleCard(example: _sampleExample));
  }
}
```

Rules for the sample data:

- **Keep the class name and constructor signature identical** to whatever it
  was before (same params, same defaults) — every existing call site
  (`AppAsyncView.loadingBuilder`, a screen's direct usage) must keep compiling
  unchanged.
- **Colocate the sample** inline in the skeleton file when only that skeleton
  uses it (as above). Only promote it to a shared file if a second skeleton
  needs the same sample.
- **Match content length to what the real card actually shows** — if a field
  is capped at `maxLines: 3`, give it text long enough to wrap 3 lines; don't
  give a 1-line sample to a widget that shows 3 lines, or the bone count
  drifts right back to the bug this system exists to prevent.
- **Repeat one sample N times** for a list-shaped skeleton (an old `itemCount`
  param) — you don't need N different samples, just N copies of one.
- **Avatars/images**: pass a fake name with **no** `imageUrl` (`AppAvatar`
  renders sized initials when `imageUrl` is null/empty — no network fetch).
  For a real network image inside the card, see [Pattern 3b](#3b-media-a-real-widget-cant-safely-take-sample-data).
- **`DateTime(...)` is not a `const` constructor.** If your sample is a
  top-level/static **`const`** value and includes a `DateTime` field, that
  won't compile — use `final` instead (as with any sample entity that carries
  a timestamp; nested non-`DateTime` fields can still be `const`).

### Pattern 3: hand-built `Bone` layout (narrow fallback)

Two situations can't be solved by rendering the real widget directly. Reach
for these **only** when they apply — they're the exception, not the default:

#### 3a. The real widget's build method is private, in a different file

A screen's private `_Header`/`_MemberTile`/etc. can't be imported and
constructed from a skeleton file. Rebuild its exact layout with `Bone`/
`Bone.text`/`Bone.circle` (matching real sizes/text styles — read the private
widget's source to get them right), under `Skeletonizer.zone` (which shades
only explicit `Bone`s, not the surrounding layout containers):

```dart
class ProfileHeaderSkeleton extends StatelessWidget {
  const ProfileHeaderSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final text = context.appText;
    return Skeletonizer.zone(
      child: Column(
        children: [
          const Bone.circle(size: 64), // AppSize.large header avatar
          const SizedBox(height: AppSpacing.sm),
          Bone.text(width: 160, style: text.titleLarge),
          // ...
        ],
      ),
    );
  }
}
```

If the private widget is only private by accident (nothing else needs it
private), consider making it public instead — that lets you go back to
Pattern 2.

#### 3b. A widget reads a Riverpod provider on build (not just constructor params)

If a card is a `ConsumerWidget`/`ConsumerStatefulWidget` that `ref.watch`es a
provider itself — rather than taking all its data through constructor
params — rendering it directly under `Skeletonizer` would fire a **real**
network fetch every time the loading state shows. Give that one card a
`Skeletonizer.zone` + `Bone` approximation instead. This is rare — check the
real widget's source first; most cards that take an entity via constructor
are safe to render directly (Pattern 2).

#### Media/chart tuning: `Skeleton.replace`

A real widget that loads a network image/video, or draws a chart from live
numbers, needs one targeted annotation in the **real** widget file (not the
skeleton) — not a full Pattern-3 rewrite. Wrap just that sub-widget:

```dart
// In the real widget, not the skeleton file:
Skeleton.replace(
  replacement: const Bone(),
  child: Stack(/* the real PageView.builder of Image.network/VideoPlayer */),
),
```

`Skeleton.replace`'s replacement only applies while an ancestor
`Skeletonizer` is actually active — the real, loaded screen renders the
`child` exactly as before, untouched (and can skip image precaching while
skeletonized).

For a chart/bar whose paint depends on live numbers, prefer giving it
plausible sample numbers (Pattern 2) over `Skeleton.replace` when the widget
degrades cleanly with fake data — only reach for `.replace` when it doesn't.

## The generic fallback: `AppListSkeleton`

[`AppAsyncView`](10-widget-catalog.md)'s default `loadingBuilder` when a
screen doesn't pass a bespoke one. It has no specific card to render, so it
bones plain `Bone` blocks under `Skeletonizer.zone`:

```dart
class AppListSkeleton extends StatelessWidget {
  const AppListSkeleton({this.itemCount = 6, this.itemHeight = _defaultItemHeight, super.key});
  // ...
  Widget build(BuildContext context) => Skeletonizer.zone(
    child: AppListView.separated(
      itemCount: itemCount,
      itemBuilder: (_, _) => Bone(height: itemHeight, borderRadius: BorderRadius.circular(AppRadius.lg)),
    ),
  );
}
```

See [`skeleton.dart`](../lib/shared/widgets/feedback/skeleton.dart). Prefer
passing a real Pattern-1/2 `loadingBuilder` for any screen where you know the
card shape — this generic fallback is a safety net, not a target.

## Do / don't

- ✅ Try Pattern 1 (`AppCardTileSkeleton`) first, then Pattern 2 (real widget +
  sample data), and only drop to Pattern 3 when the widget is genuinely
  private or provider-driven.
- ✅ Keep every skeleton class's public name + constructor signature
  unchanged when migrating/touching one — call sites must not need edits.
- ✅ Match sample text length to the real widget's `maxLines`/typical content.
- ✅ Use `Skeleton.replace` for a real media/chart sub-widget, in the **real**
  widget file, not a parallel copy in the skeleton.
- ❌ Don't hand-draw a `Container`/`SizedBox` skeleton box for a widget that
  could just be rendered directly under `Skeletonizer`.
- ❌ Don't invent a second, shorter sample than what the real card actually
  shows — that's exactly the drift this system exists to prevent.
- ❌ Don't reach for `Skeleton.replace` on a chart that already degrades fine
  with sample numbers — that's a needless departure from "it's the real
  widget".
- ❌ Don't pass `effect:`/`ignoreContainers:`/etc. on an individual
  `Skeletonizer` — the app-wide config already provides them; only override
  when one specific card genuinely needs something different.

## Testing

[`skeleton_test.dart`](../test/shared/widgets/feedback/skeleton_test.dart)
covers the shared primitives: `AppSkeletonizerScope` resolves a
`SolidColorEffect` under `disableAnimations: true` and a `ShimmerEffect`
otherwise (checked via `SkeletonizerConfig.of(context)`), and `AppListSkeleton`
settles immediately under reduced motion but keeps a real ticker
(`SchedulerBinding.instance.transientCallbackCount > 0`) running otherwise —
never `pumpAndSettle()` on the animating case, it loops forever by design.

A bespoke skeleton built from Pattern 1/2 needs no test of its own — it's
just the real widget, already covered by that widget's own tests.

## Adding a skeleton for a new feature

1. Is the real card an `AppCardTile`? → use `AppCardTileSkeleton` directly,
   no new file.
2. Otherwise, write `<thing>_skeleton.dart`: a sample instance of its entity
   (colocated, `final` not `const` if it has a `DateTime` field), and a class
   with the same name/constructor the old hand-drawn one had (or a fresh
   descriptive name if there's no prior version), rendering
   `Skeletonizer(child: RealWidget(sample))`.
3. Only if the real widget is private-to-another-file or provider-driven, or
   has a media/chart sub-widget → apply the narrow Pattern 3 fallback for
   *just that piece*.
4. Wire it into `AppAsyncView(loadingBuilder: (context) => const YourSkeleton())`.
5. `flutter analyze` clean, then eyeball it: run the app, throttle/force the
   loading state, and confirm the bones trace the real card's shape.
