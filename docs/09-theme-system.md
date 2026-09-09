# 09 · Theme System

**Theme = how widgets _look_.** Global, declarative, defined once in
[`lib/shared/theme/`](../lib/shared/theme/). Every Material component is themed,
so a raw `FilledButton`, `Card`, or `Switch` is already on-brand.

> **The one rule:** style with the theme; build a widget wrapper _only_ when it
> adds **behavior, composition, or a safer API** — never just to re-skin
> something the theme already styles. See
> [10 · Widget Catalog](10-widget-catalog.md) for the wrapper widgets and
> [11 · UI Conventions](11-ui-conventions.md) for how they're organised and
> composed into screens.

Design tokens live in [`lib/shared/theme/resources/`](../lib/shared/theme/resources/)
— that's the source of truth (there is no separate `docs/design-tokens/` export).

---

## 1. How the theme works

A theme is built from **tokens** in two layers:

### Layer A — Material `ColorScheme` + `TextTheme`

Drives all the built-in Material widgets. We derive it from our own tokens (see
below) so `Theme.of(context).colorScheme` / `.textTheme` stay correct. The
`TextTheme` is a **1:1 projection** of our Material-3 type scale (`displayLarge`
→ `displayLarge`, …).

### Layer B — semantic `ThemeExtension`s

Material's `ColorScheme` doesn't model everything we need (status colours,
explicit text roles, chart accents). So we add two `ThemeExtension`s, which are
theme-scoped and **animate (`lerp`) when the theme changes**:

| Token | File | What it holds |
| ----- | ---- | ------------- |
| `AppColors` | [`resources/app_colors.dart`](../lib/shared/theme/resources/app_colors.dart) | Semantic colours: `primary`/`secondary`/`tertiary` (+ `on*` + `*Container`/`on*Container`), `background`/`backgroundSecondary`, `surface`/`surfaceVariant`/`surfaceContainer`/`inverseSurface`/`onInverseSurface`, text roles (`textPrimary`/`textSecondary`/`textDisabled`/`textInverse`), `success`/`warning`/`info`/`error` (+ `on*` + `*Container`/`on*Container`), `border`, `divider`, `outline`, `shadow`, `scrim`, `barrier` (lighter tint for a blurred backdrop — see `AppModalBlur`), `disabled`, `shimmer`, `chart1`–`chart6`, plus a derived `brandGradient` (the soft background→backgroundSecondary page backdrop `AppScaffold` paints by default) and two theme-independent constants for content drawn over real media (`onMedia`, `mediaBackdrop` — a video/QR overlay shouldn't flip with light/dark) |
| `AppTextStyles` | [`resources/app_text_styles.dart`](../lib/shared/theme/resources/app_text_styles.dart) | The **Material-3 type scale** in the app's active font (see [§5](#5-switching-the-theme-at-runtime)): `display`/`headline`/`title`/`body`/`label` × `Large`/`Medium`/`Small` (15 styles) |

`AppColors` has a base **light** and a base **dark** palette; every selectable
theme **world** (see `AppColorScheme` below) builds its own complete palette
from one of these two via `copyWith`. The soft `*Container` colours (a
low-alpha tint of their base) pair with a solid `on*Container` foreground —
this is what tinted chips/badges/banners fill from (via `AppTone`, below).

The Material-3 type scale is the **only** text scale — there is no separate set
of semantic role names (`pageTitle`, `caption`, …). Code uses the M3 names
(`context.appText.titleLarge`, etc.).

### Mode-independent sizing tokens

These never change between variants. Each is **one class per file**, with
[`app_dimens.dart`](../lib/shared/theme/resources/app_dimens.dart) kept as a
**barrel** that re-exports them all (so `import '.../app_dimens.dart'` still
resolves every token; new code may import the specific file):

| Class | File | Values |
| ----- | ---- | ------ |
| `AppSpacing` | `app_spacing.dart` | `xs`4 · `sm`8 · `md`16 · `lg`24 · `xl`32 · `xxl`48 (4-pt scale) |
| `AppRadius` | `app_radius.dart` | `sm`4 · `md`12 · `lg`16 · `xl`32 · `pill`999 |
| `AppIconSize` | `app_icon_size.dart` | `xs`14 · `sm`18 · `md`24 · `lg`32 · `xl`48 · `xxl`64 |
| `AppBorderWidth` | `app_border_width.dart` | `thin`1 · `regular`1.5 · `thick`2 |
| `AppSizes` | `app_sizes.dart` | `controlHeight`48 · `minTapTarget`32 |
| `AppElevation` | `app_elevation.dart` | `none`/`low`/`medium`/`high`/`modal` |
| `AppDuration` | `app_duration.dart` | `micro`100 · `fast`150 · `normal`250 · `moderate`400 · `slow`600 (ms) |
| `AppCurve` | `app_curve.dart` | `enter` (`easeOutCubic`, the house default) · `exit` (`easeInCubic`) · `swap` (`easeInOut`) · `overshoot` (`easeOutBack`, one celebration only) — see [§6 Motion](#6-motion) |
| `AppBlur` | `app_blur.dart` | `modal`8 (backdrop blur sigma behind dialogs / the loading overlay) |
| `AppScale` | `app_scale.dart` | `pushedBack`0.94 (how far `AppScaffold` shrinks behind an open sheet/dialog) |

### Semantic tone — `AppTone`

[`enums/app_tone.dart`](../lib/shared/theme/enums/app_tone.dart) is the **one shared UI enum**:
a semantic tone/intent used by every toned component so a tone reads identically
everywhere.

```dart
enum AppTone { primary, secondary, tertiary, success, warning, info, error }
```

Its `resolve(AppColors)` extension is the single tone→colour map, returning a
record of the four roles a component might need:

```dart
final c = AppTone.success.resolve(context.appColors);
// c.color / c.onColor       → solid fill + its foreground
// c.container / c.onContainer → soft (tinted) fill + its foreground
```

Use `AppTone` (not a per-widget copy) whenever a component needs a semantic
colour — chips, badges, dialogs, banners. Component-specific enums (shape,
variant, type) stay **local** to their widget; only genuinely cross-cutting
concepts like tone are promoted to shared.

Alongside it, [`enums/app_shape.dart`](../lib/shared/theme/enums/app_shape.dart)
holds `AppShape` — a `rounded`/`pill` corner treatment, radius-**free** (each
component maps it to its own radius token). Use it for any toned/shaped
component the same way as `AppTone`.

### Theme worlds — `AppColorScheme`

There is **no separate light/dark toggle**. The user picks one of ten
self-contained theme **worlds** — five light, five dark — and that single
choice carries its own background, surface, border, text, and accent.
`AppColorScheme` ([`app_color_scheme.dart`](../lib/shared/theme/app_color_scheme.dart))
enumerates them (`sage`/`forestNight`/`coral`/`ember`/`amber`/`sky`/`midnight`/
`lilac`/`plum`/`charcoal`) and builds each world's `AppColors` via `copyWith`
from the base `AppColors.light` or `.dark` palette (per the world's mood),
overriding `primary`/`onPrimary`/`primaryContainer`/`onPrimaryContainer` (the
accent) plus the neutral chrome the world reskins:
`background`/`backgroundSecondary`/`surface`/`surfaceVariant`/
`surfaceContainer`/`border`/`divider`/`shimmer`/`textPrimary`/`textSecondary`.
`secondary`/`tertiary` are deliberately left as the base's neutral tone in
every world (the "muted, works anywhere" role — see the `AppTone.secondary`
idiom for quiet icon buttons), and semantic colours
(`success`/`warning`/`info`/`error` + containers) are left completely
untouched everywhere, to protect their meaning. `sage` is byte-identical to
`AppColors.light` — it's the default, so switching to it never changes
anything. Default is `sage`.
[`color_scheme_controller.dart`](../lib/shared/theme/color_scheme_controller.dart)
persists the choice; `app.dart` threads it into the single `theme:` — there's
no `darkTheme`/`themeMode` to also wire.

### The app font — `AppFontFamily`

Orthogonal to the theme world: [`app_font_family.dart`](../lib/shared/theme/app_font_family.dart)
is a small, curated enum of selectable fonts (`montserrat` — the shipped
default — `fredoka`, `nunito`, `inter`, `manrope`, `poppins`, and `system` for
the platform default, which skips Google Fonts entirely).
[`font_controller.dart`](../lib/shared/theme/font_controller.dart) selects +
persists the choice the same way `color_scheme_controller.dart` does for the
colour world, and `app.dart` threads both into the single `theme:` (see
[§5](#5-switching-the-theme-at-runtime)). `kAppFontFamily` in
[`theme_variant.dart`](../lib/shared/theme/theme_variant.dart) is the one line
that sets the shipped default (`'Montserrat'`) — change it to restyle every
text in the app without touching the picker.

### Assembly

[`app_theme.dart`](../lib/shared/theme/app_theme.dart) turns an `AppColorScheme`
world (+ optionally a font family name) into a `ThemeData`:

```dart
ThemeData = AppTheme.of();                                        // default world (sage), default font
ThemeData = AppTheme.of(AppColorScheme.midnight);                  // a world, default font
ThemeData = AppTheme.of(AppColorScheme.midnight, AppFontFamily.inter.googleName); // + a font
```

`AppTheme.build(spec)` (an `AppThemeSpec` — palette + resolved type scale):

1. Derives a `ColorScheme` from the world's `AppColors` (via
   `ColorScheme.fromSeed(...).copyWith(...)` so it's complete _and_ exact).
2. Projects `AppTextStyles` (M3 scale, built for the chosen font) onto
   Material's `TextTheme` 1:1.
3. Registers `[AppColors, AppTextStyles]` as `extensions`.
4. Wires **every** component sub-theme from the tokens.

### Component themes — colocated, grouped, or in `theme_data/`

Each Material component's `*ThemeData` is built by a small pure function
`(AppColors, AppTextStyles) → XThemeData` and **registered centrally** in
`app_theme.dart`. Where the file *lives* depends on its widget ownership — see
[11 · UI Conventions](11-ui-conventions.md#component-first-colocation) for the
full folder layout and rules; in brief:

- **Paired 1:1 with a component → colocated** in that component's folder (e.g.
  `widgets/app_badge/app_badge_theme.dart`, `widgets/app_card/app_card_theme.dart`).
- **Shared across a group of components → at the group's parent folder** — e.g.
  `widgets/forms/app_input_theme.dart` builds the one `InputDecorationTheme` every
  form input reads.
- **No `App*` widget owner → stays in** [`theme_data/`](../lib/shared/theme/theme_data/)
  (snackbar, tabs, navigation, toggles, sliders, pickers, tooltips, list tiles,
  page transitions, scrollbar, divider, bottom sheet).

### Folder map

```
lib/shared/theme/
├── app_theme.dart            # AppTheme.of / .build  (assembly + central registration)
├── app_color_scheme.dart     # AppColorScheme (10 theme worlds, each a full palette)
├── app_font_family.dart      # AppFontFamily (curated selectable app fonts)
├── app_motion.dart           # AppMotion — the motion vocabulary, see §6
├── theme_variant.dart        # AppThemeSpec + kAppFontFamily
├── color_scheme_controller.dart  # selects + persists the active world
├── font_controller.dart      # selects + persists the active font
├── enums/                    # shared cross-cutting UI enums (one per file)
│   ├── app_shape.dart        # AppShape (rounded/pill corner treatment)
│   ├── app_size.dart         # AppSize (small/medium/large) — shared by AppButton/AppIconButton/AppChip
│   ├── app_tone.dart         # AppTone + resolve()  (semantic tone/intent)
│   └── app_chart_color.dart  # AppChartColor (categorical avatar/chart tints)
├── resources/                # design tokens
│   ├── app_colors.dart       # AppColors ThemeExtension + the base light/dark palettes every world builds on
│   ├── app_text_styles.dart  # AppTextStyles ThemeExtension (M3 scale) + builder
│   ├── app_dimens.dart       # barrel → re-exports the per-class sizing files
│   ├── app_spacing.dart · app_radius.dart · app_icon_size.dart
│   └── app_border_width.dart · app_sizes.dart · app_elevation.dart · app_duration.dart
│       · app_curve.dart · app_blur.dart · app_scale.dart
└── theme_data/               # component themes with no App* widget owner
    ├── app_app_bar_theme.dart · app_button_theme.dart · … (a theme that pairs
        1:1 with an App* widget lives in that widget's folder; a group's shared
        theme — forms' app_input_theme.dart — lives at the group parent)
```

---

## 2. Using the theme in screens

Read tokens through `BuildContext` — never hard-code colours, font sizes, radii,
or spacing. Accessors are in
[`shared/extensions/context_x.dart`](../lib/shared/extensions/context_x.dart):

| Need | Use | Example |
| ---- | --- | ------- |
| Semantic colour | `context.appColors` | `context.appColors.success` |
| Semantic text style | `context.appText` | `Text(x, style: context.appText.titleLarge)` |
| Material colour role | `context.colors` | `context.colors.primary` |
| Material text role | `context.textTheme` | `context.textTheme.bodyLarge` |
| Spacing / radius / size | `AppSpacing` / `AppRadius` / `AppIconSize` | `EdgeInsets.all(AppSpacing.md)` |
| Semantic tone → colour | `AppTone.x.resolve(colors)` | `AppTone.error.resolve(c).color` |

```dart
Container(
  padding: const EdgeInsets.all(AppSpacing.md),
  decoration: BoxDecoration(
    color: context.appColors.surface,
    borderRadius: BorderRadius.circular(AppRadius.md),
  ),
  child: Text('Hello', style: context.appText.bodyLarge),
);
```

**For text, prefer a style over a wrapper widget** — a normal `Text` with
`style: context.appText.x`. There is intentionally no `AppText` widget.

### Raw vs wrapped — what to use

| Use **raw** (theme styles it) | Use a **shared widget** (adds behavior/composition) |
| ----------------------------- | --------------------------------------------------- |
| `FilledButton`, `TextButton`, `OutlinedButton` | `AppButton` (loading state, variants, full-width) |
| `Card`, `Chip`, `Divider`, `Switch`, `Checkbox`, `Radio`, `Slider`, `Badge` | `AppCard`, `AppChip`, `AppBadge` (tinted from `AppTone`) |
| `TabBar`, `NavigationBar`, `Tooltip`, `ProgressIndicator` | `AppScaffold` |
| `ListTile`, `TextField` | `AppTextField`, `AppAsyncView` |

**Built-ins first.** Before adding or reworking a `shared/widgets` component,
check whether a Flutter built-in (or a thin wrapper over one) can do the job.
Built-ins are restyled centrally from their component theme + the semantic
`ThemeExtension`s, so the design stays changeable in one place; a fully
hand-drawn widget can only be restyled by editing the widget itself. Only
custom-build when no built-in can meet the requirement — and note why. This
template's own bottom navigation (`AppBottomNavigationBar`) is itself a thin
wrapper over Flutter's built-in `NavigationBar` — no hand-rolled custom bar,
no drawer.

Examples of thin wrappers over built-ins: `AppDropdownField` → `DropdownMenu`,
`AppSwitch` → `Switch`, `AppButton` → the Material button family, `AppChip` /
`AppBadge` → `Chip` / `Badge`. The wrapper only adds composition/behaviour — the
*look* lives in the component theme.

Do **not** create `App*` wrappers that mirror a Material widget 1:1 with no added
value — that's pure maintenance cost and drift from Material. See
[10 · Widget Catalog](10-widget-catalog.md) for the full inventory of what
already exists.

---

## 3. Adding a new theme world

One edit, no plumbing changes: add a value to the `AppColorScheme` enum in
[`app_color_scheme.dart`](../lib/shared/theme/app_color_scheme.dart), with a
`switch` branch building its `AppColors` via `AppColors.light.copyWith(...)`
(a light-mood world) or `AppColors.dark.copyWith(...)` (dark-mood) — override
at least `primary`/`onPrimary`/`primaryContainer`/`onPrimaryContainer` and the
neutral chrome (`background`/`backgroundSecondary`/`surface`/
`surfaceVariant`/`surfaceContainer`/`border`/`divider`/`shimmer`/
`textPrimary`/`textSecondary`) — plus a `label`. The picker UI and theming
pick it up automatically. A world's `brightness` comes along for free from
whichever base palette (`.light`/`.dark`) it copies from.

---

## 4. Adding / changing a component theme

To restyle a Material component app-wide, edit its builder — the change applies to
every variant because builders take the tokens as input. Put it in the widget's
folder if it pairs with an `App*` widget, else in `theme_data/`. To theme a
component that isn't wired yet:

1. Add a builder:
   ```dart
   abstract final class AppFooTheme {
     static FooThemeData build(AppColors c, AppTextStyles t) => FooThemeData(
       // …from tokens only — no hard-coded colours/sizes
     );
   }
   ```
2. Wire it in `AppTheme.build`: `fooTheme: AppFooTheme.build(c, t),`.

### Keep theme-owned properties out of the widget

If a component theme can express a visual property, set it **only** in the theme
and let the built-in inherit it. A hard-coded value on the widget silently
**overrides** the theme, so the design can no longer be changed from one place.

```dart
// ✅ widget supplies only content + per-instance knobs; chrome from AppBarTheme
return AppBar(title: Text(title), centerTitle: centerTitle, actions: actions);
```

The one allowed exception is a **composition** the theme can't express (e.g.
a transparent inner bar composed with a `DecoratedBox` border) — keep it, but
comment *why*.

### No magic numbers — pull from `resources/`

Sizes/colours in a theme come from tokens, never literals — e.g. a badge's dot
size is `AppSpacing.sm`, its label height `AppIconSize.sm`, not `8` / `18`.

---

## 5. Switching the theme at runtime

Two independent axes, each persisted separately — no separate brightness call
on either one (every `AppColorScheme` world already carries its own
brightness; every `AppFontFamily` applies regardless of world):

```dart
ref.read(colorSchemeControllerProvider.notifier).select(AppColorScheme.midnight);
ref.read(fontControllerProvider.notifier).select(AppFontFamily.inter);
```

The picker sheets (`lib/app/screens/settings_screen.dart`'s theme and font
pickers, opened from Settings) list `AppColorScheme.values` as mini
world-preview chips (a small gradient of that world's own background, its own
border, and an accent dot — not just an accent swatch) and `AppFontFamily.values`
as a plain font-name list.

---

## 6. Motion

Motion is a shared vocabulary, same as colour/type/spacing: **tokens →
primitives → components → features**, so a feature says "reveal this" or
"this is pressable" rather than "fade over 400 ms" or "scale 1.0→0.94". It's
built on **two engines**, split by what each is actually good at, plus native
transitions for the surfaces neither reaches.

### The two-engine split

> **Motor owns *response* motion. flutter_animate owns *reveal* motion.
> Native owns the route/backdrop/intrinsic-measure motion neither package
> can reach.**
>
> **The tell:** if the animation must **retarget from its current value
> mid-flight with velocity preserved** (the target changes under the user's
> finger, or under new data) → **Motor**. If it **plays a fixed timeline to
> completion on a trigger** (mount, content-arrival, celebration) →
> **flutter_animate**. If it's coupled to a **route's enter+reverse**, needs
> a **keyed two-child swap**, samples the **backdrop**, or needs the child's
> **intrinsic size mid-transition** → **native**.

| Concern | Engine | Primitive / call site |
| ------- | ------ | ---------------------- |
| Press scale | Motor | `AppPressable` (+ `.ink`) |
| Metric counters | Motor | `AppAnimatedNumber` |
| Ranking / progress bars | Motor | inline `SingleMotionBuilder` |
| Loading-overlay blur/scale/tint ramp | Motor | `LoadingOverlay`'s ramp |
| Page push-back (scale/dim behind a sheet/dialog) | Motor | `AppScaffold`'s `_PushBack` |
| Entrance & stagger | flutter_animate | `AppReveal` (+ `.list`) |
| Content-state swap (skeleton→data) | native swap + flutter_animate reveal | `AppContentTransition` (the swap) + `AppReveal` (the arriving items' rise) |
| Dialog scale-in | native, route-coupled | `AppDialogLayout` + `AppDialogMotion` |
| Shell tab fade-through | native, branch-container-coupled | `ShellBranchContainer` |
| Card/row expand | native (`AnimatedSize`) | one-off, no shared primitive |
| Bottom sheets | skipped | sheet chrome is plain Flutter; content may use `AppReveal` ad hoc |
| Drag-drop | deferred | no consumer yet — see `AppDraggable` below |

flutter_animate deliberately does **not** touch press, counters, or bars
(interruptible/retargeting is exactly what it can't do), the keyed content
crossfade (needs `AnimatedSwitcher`'s child-swap lifecycle), the backdrop
blur (`BlurEffect` is `ImageFiltered` — it blurs its *child*, not the
`BackdropFilter`-based backdrop behind it), the route-coupled dialog scale,
or the shell's branch container (it owns go_router's `IndexedStack`, which
neither engine has a hook into).

### `AppMotion` — the single motion vocabulary

[`app_motion.dart`](../lib/shared/theme/app_motion.dart) (needs a
`BuildContext`, so it's **not** in the `app_dimens` barrel):

```dart
abstract final class AppMotion {
  // Motor presets — `static final`, not `const`: a Motion is resolved fresh
  // per build so a hot-reloaded tuning change is picked up without a
  // full restart.
  static final Motion press = CupertinoMotion.snappy();               // press feedback
  static final Motion count = CurvedMotion(AppDuration.moderate, AppCurve.enter); // counters/bars, no bounce

  static Motion resolve(BuildContext c, Motion m) =>
      c.reduceMotion ? const NoMotion() : m;

  // flutter_animate globals — durations/curves only; the effect chain itself
  // lives in AppReveal, so there's exactly one place that composes it.
  static const Duration revealIn = AppDuration.moderate;
  static const Duration stagger  = Duration(milliseconds: 60);

  // Native-transition resolvers — reduced motion means "skip the animation",
  // not "animate at zero opacity", so `fade` floors at `AppDuration.micro`
  // rather than `Duration.zero` (a switcher's outgoing child would otherwise
  // linger a frame, invisibly, instead of swapping).
  static Duration duration(BuildContext c, Duration v);
  static Duration fade(BuildContext c, Duration v);
  static Offset   offset(BuildContext c, Offset v);
  static Curve    curve(BuildContext c, Curve v);
}
```

flutter_animate's own defaults (`Animate.defaultDuration` /
`Animate.defaultCurve`) are set once at startup (`bootstrap.dart`) to the
same house tokens, so any stray `.animate()` call still inherits the app's
timing — but the **convention is `AppReveal`**, never an ad-hoc `.animate()`
at a call site (see reduced motion, next).

### Haptics — `AppHaptics`

[`app_haptics.dart`](../lib/shared/utils/app_haptics.dart), five
fire-and-forget methods — deliberately **no `tap()`** (the platform's own
tap feedback already covers a plain tap; giving `AppPressable` a haptic
parameter would let every adoption site inherit a buzz it never asked for):

| Method | Fires for |
| ------ | --------- |
| `selection()` | A value changed among discrete options — a bottom-nav tab, a filter chip, a segment, a theme/accent/language pick, a pull-to-refresh start |
| `longPress()` | A long-press we own (not already routed through a platform `InkWell`/button), double-tap-to-like |
| `warning()` | A destructive action armed (not yet committed) |
| `success()` / `error()` | An action completed / failed — iOS-first (silent on old Android), always pair with a visible snackbar |

Every shared `InkWell` we own hands its platform tap/long-press feedback
over via `enableFeedback: false` and fires `AppHaptics` explicitly instead,
so a long-press never double-buzzes. **Haptics still fire under reduced
motion** — it's a *motion* setting, not a haptics one.

### Reduced motion

`context.reduceMotion` (`shared/extensions/context_x.dart`, backed by
`MediaQuery.disableAnimationsOf`) is read differently per engine:

| Path | How it degrades |
| ---- | ---------------- |
| Motor | `AppMotion.resolve(context, motion)` → `NoMotion()` — or a primitive short-circuits entirely and returns its child (`AppPressable`, `AppAnimatedNumber`) |
| flutter_animate | **The widget itself must short-circuit** (`if (context.reduceMotion) return child;`) — flutter_animate has **no OS reduced-motion awareness** of its own, so `AppReveal` owns this check. Skipping it means an ad-hoc `.animate()` call would silently animate under Reduce Motion. |
| Native | The `AppMotion.duration`/`fade`/`offset`/`curve` resolvers, consumed by `AppContentTransition`, the shell fade, `AnimatedSize` expands, etc. |

### The primitives

- **`AppPressable`** (+ `.ink`) — a spring press-scale on the child's own
  `WidgetState.pressed`, via a shared `WidgetStatesController` (never a
  wrapping `GestureDetector` — that would lose the gesture arena to
  whatever `InkWell`/button already owns the tap). Three intensities
  (`subtle`/`moderate`/`strong`) via scale target; retargets continuously on
  a re-press mid-release.
- **`AppReveal`** (+ `.list`) — a fade + small rise on mount, played once via
  flutter_animate. `.list` staggers a finite set of children
  (`AppMotion.stagger` interval). **Never inside a `ListView.builder` row** —
  a recycled element re-reveals on scroll-in.
- **`AppContentTransition`** — the native keyed two-child crossfade for a
  content-state swap (skeleton→data, loading→error). A true fade-**through**:
  the incoming child holds transparent until the outgoing is mostly gone, not
  a simultaneous cross-dissolve. `AppAsyncView` delegates to it, so every
  screen on the shared async pattern gets it for free. The *arriving*
  content's rise is `AppReveal`'s job, not a translate on this switcher.
- **`AppAnimatedNumber`** — counts (decelerating, no bounce) to a new value
  via Motor, retargeting from whatever it's currently showing. Settles
  instantly on its own first build unless `animateOnFirstBuild` is set.
  **Never inside a `ListView.builder` row** — same recycling hazard as
  `AppReveal`.
- **`AppDraggable`** — **deferred**, no consumer yet. When one appears, map
  it onto Motor's `MotionDraggable`, following the same
  Motor-owns-interruptible-drag reasoning as `AppPressable`.

---

See [10 · Widget Catalog](10-widget-catalog.md) for what each shared widget is,
and [11 · UI Conventions](11-ui-conventions.md) for how screens are composed
from them, including the full Do/Don't list.
