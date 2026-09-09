# 10 · Widget Catalog

A navigable tour of [`lib/shared/widgets/`](../lib/shared/widgets/) — **shared
widgets = how widgets _behave and compose_** in this app, behind a smaller,
safer API than raw Material. Organised **one folder per component** (layout:
[11 · UI Conventions § Component-first colocation](11-ui-conventions.md#component-first-colocation)).

Before reaching for anything below, re-read
[09 § Raw vs wrapped](09-theme-system.md#raw-vs-wrapped--what-to-use) — most of
these exist because they add behaviour/composition/a safer API over a themed
Material built-in, not because the built-in couldn't be restyled.

---

## Layouts

Page-level chrome, in `lib/shared/widgets/layouts/`.

| Widget | Purpose |
| ------ | ------- |
| `AppScaffold` | **The standard page layout** — a `Scaffold` with consistent page padding + `SafeArea` and a default `AppAppBar` from `title`/`actions`. Feature screens use this, not a bare `Scaffold` (auth uses `AuthScaffold`). Defaults to a soft brand-gradient background (`context.appColors.brandGradient`); pass `backgroundColor` to opt into a solid fill instead. Primary create/add actions go in `actions:` — **no `FloatingActionButton`**. A `bottomSheet` widget renders as a sticky footer (form action buttons, etc.) that reserves its own layout space rather than overlapping the body. Shows a floating scroll-to-top button once the body scrolls past a threshold (`scrollToTop: false` to opt out). |
| `AppAppBar` | Standard top bar (`PreferredSizeWidget`) from a plain `title` + `actions`/`leading`/`subtitle`/`bottom`. Sets no colours/elevation/overlay — all from `AppAppBarTheme`. **Leading:** pass a custom `leading`; otherwise a back button shows automatically when the route can pop, and nothing otherwise (e.g. a top-level shell tab) — there's no drawer-menu button, since this template ships no drawer. |
| `AppBottomNavigationBar` | A thin, themeable wrapper over Flutter's built-in `NavigationBar`, built from `AppBottomNavItem{icon, label, badgeCount?}` + `currentIndex` + `onSelect`. Ships **no custom nav** — no raised centre action, no drawer — just enough to drive a `StatefulShellRoute` with a couple of tabs; swap it for something more bespoke if you need one. Tab switches fire `AppHaptics.selection()` via `ShellBranchContainer` (see [09 § Motion](09-theme-system.md#6-motion)). |

## Display & composition

| Widget | Purpose |
| ------ | ------- |
| `AppCard` | Themed card = a surface `variant` (`elevated`/`outlined`/`filled`) + a composed `child`. The base for every feature's own card widgets; separate rows with `SizedBox(height: AppSpacing.sm)`, not a `Divider`. |
| `AppCardLeading` | The leading badge for an `AppCard`/`AppCardTile` header: an `AppIcon` that always sits in a coloured container (default `primaryContainer`/`primary`), so every card's leading icon reads as a consistent badge. Colocated in `app_card/app_card.dart`, re-exported by `app_card_tile.dart`. |
| `AppCardTile` | The repeated card-list row: `leading` + title/subtitle/detail text column + `trailing`, in the notification type scale (`titleMedium`/`bodyMedium`+secondary/`bodySmall`+secondary). Wraps `AppCard`; its layout matches `AppCardTileSkeleton` exactly so the two stay in lockstep. |
| `AppChip` | Tinted status/type pill. `AppChip(label: 'Approved', tone: AppTone.success)` — fills from the tone's `container`/`onContainer` tokens; optional leading `icon`; `size` (`AppSize.small`/`medium`/`large`, default `small`) scales padding/label/icon. |
| `AppBadge` | Thin wrapper over Flutter's `Badge`: a status **dot** or a **number** pill. `AppBadge.count(unread)` renders `99+`/hides at 0. Overlay it via `AppIcon(badge:)`. |
| `AppAvatar` | A circular avatar showing initials, or a photo (`imageUrl`) once it loads. Three `size`s; fill resolves from an explicit `backgroundColor`, else a categorical `AppChartColor` tint, else an `AppTone`, else a stable per-name colour so a list reads as varied while each person keeps their own colour. Optional `bordered` ring, `onEdit` camera badge, `selected` tick badge. |
| `AppAvatarGroup` | An overlapping row of small `AppAvatar`s capped with a `+N` bubble — a "who's here" affordance (attendees, participants, …); optionally tappable. |
| `AppInfoTile` | Read-only icon + value/field-name row for an info card — a thin wrapper over `ListTile`; `title` is the *value*, `subtitle` the field name (inverted emphasis). |
| `AppInfoCard` | `AppCard` holding a list of children (typically `AppInfoTile`s or `AppSettingsRow`s) separated by hairline dividers, with an optional `label` heading above. |
| `AppSection` | A `titleSmall` heading over free-form body `child`, with an optional trailing `action`. `AppSection.text` is a convenience for plain prose. Used to group a detail screen's own content — for a group label *above rows in a list*, use `AppSectionLabel` instead. |
| `AppSectionLabel` | A lighter-weight `labelSmall` label stacked above a list row/section (e.g. a "New"/"Earlier" date header). Grouping logic stays with the caller. |
| `AppAuthorByline` | Author `AppAvatar` + name + timestamp row. Three `layout`s: `stacked` (name over time), `inline` (`Name · time`), `trailingMeta` (name (+ optional detail) with time trailing). |
| `AppMarkdown` | A small, safe Markdown-as-text subset renderer (no full CommonMark): `#`/`##`/`###` headings, `**bold**`/`*italic*`/`` `code` ``, lists, `[label](url)` links. |
| `AppFileCard` | A file/attachment tile classified by `AppFileKind` (icon + tone by extension) — filename + a `TYPE · size` subtitle. |
| `AppSettingsRow` | `lib/shared/widgets/settings/` — a row inside an `AppInfoCard`, three factories: `.info` (read-only icon + label/value), `.navigation` (icon? + label + value? + chevron), `.action` (a bare tone-coloured label, e.g. "Sign out"). |

## Icons

`lib/shared/widgets/app_icon/` — see [09](09-theme-system.md) for the token
layer this sits on.

| Widget | Purpose |
| ------ | ------- |
| `AppIcon` | The only approved way to render an icon: `AppIcon(AppIcons.home)` (a name from the semantic catalog, `app_icons.dart`) or `AppIcon(AppImages.empty)` (a bundled illustration, `app_images.dart`) — never a raw glyph or a literal asset path. Type icon params as `AppIconData` (a sealed glyph-or-image union), not `IconData`. Optional `badge:` overlays an `AppBadge`. Material `Icon`/`Icons` and any raw icon glyph outside the catalog are banned — enforced by `dart run tool/check_material_icons.dart` (run in CI/pre-commit); opt out a Flutter API that *requires* a Material `Icon` with `// ignore: material_icons`. |
| `AppIconWithContainer` | An `AppIcon` inside a decorated box (tinted/outlined chip or avatar tile). Composes: takes the whole configured `AppIcon` as one param plus container props (`background`, `shape`…); `size` (`AppSize.small`/`medium`/`large`, default `medium`) resolves the container box *and* the icon glyph together, unless the passed-in `AppIcon` already sets its own `size`. Lives in its own `app_icon_with_container/` folder (not `app_icon/`). |

## Forms

`lib/shared/widgets/forms/` (share one `InputDecorationTheme` via
`app_input_theme.dart`), plus a few siblings.

| Widget | Purpose |
| ------ | ------- |
| `AppTextField` / `AppTextArea` | Labelled field / multi-line input with validation. |
| `AppFieldLabel` | The external field label shown above an input; colour tracks state (`error`/`focused`/plain secondary), appends a red `*` when required. |
| `AppDropdownField<T>` | Labelled select — thin wrapper over `DropdownMenu`. |
| `AppDatePicker` / `AppTimePicker` / `AppDateTimePicker` | Labelled date / time / combined date-and-time fields opening the platform pickers. |
| `AppMediaPicker` | Image/video attachment picker via `image_picker` (see [04 · Networking](04-networking-and-api.md) for the multipart upload it feeds). Don't call `ImagePicker` directly in a screen. |
| `AppSwitch` | Thin wrapper over `Switch`, themed centrally. |
| `AppCheckbox` | Tap-anywhere checkbox row with optional subtitle. |
| `AppButton` | `tone` × `variant` (filled/tonal/outlined/text) × `size` (an alias of the shared `AppSize`: small/medium/large) × `shape` (rounded/pill), plus `isLoading`, `icon`, `fullWidth`, and optional `backgroundColor`/`foregroundColor` overrides. |
| `AppIconButton` | Circular icon-only button — same `variant`/`tone`/`size` as `AppButton` (no shape). Prefer over a raw `IconButton`. |

## Lists

`lib/shared/widgets/lists/` — no shared `ThemeData`, but a shared async
pattern.

| Widget | Purpose |
| ------ | ------- |
| `AppListView` | Thin `ListView` wrapper whose padding **defaults to `EdgeInsets.zero`** (screens already sit in `AppScaffold`'s padding). `.builder`/`.separated` variants; pass `padding`/`scrollDirection`/`physics` only to override. |
| `AppAsyncView<T>` | Renders an `AsyncValue` with consistent loading/error/empty/data states, via `AppContentTransition` (see [09 § Motion](09-theme-system.md#6-motion)). Pass a bespoke `loadingBuilder` (typically an `AppCardTileSkeleton`-based skeleton) per screen. |
| `AppRefreshableCenter` | Fills at least the viewport and vertically centres a single body (not a list); pull-to-refresh when `onRefresh` is given. Used by `AppAsyncView`'s empty state. |

This template ships **no cursor-pagination list widget** — a paginated list
depends entirely on your backend's own pages/cursor shape, which this
template doesn't assume (see [02 · Architecture](02-architecture.md)). Add
your own infinite-scroll wrapper (or a package) once you have a real backend
to page against; `AppAsyncView` + `AppListView.builder` cover a single-page
fetch-then-render list today. The canonical example of `AppAsyncView` is
[`example_screen.dart`](../lib/features/_template/presentation/screens/example_screen.dart).

## Feedback

`lib/shared/widgets/feedback/` — loading/skeleton/transition widgets.

| Widget | Purpose |
| ------ | ------- |
| `AppSkeletonizerScope` | App-wide `SkeletonizerConfig` (from the [`skeletonizer`](https://pub.dev/packages/skeletonizer) package, see [14 · Skeleton Loading](14-skeleton-loading.md)) — shimmer in the theme's `shimmer`/`surface` tokens, swapped to a static fill under OS reduce-motion. Wired once in `app.dart`; every `Skeletonizer` in the tree inherits it. |
| `AppListSkeleton` | The generic `AppAsyncView` loading fallback — `Skeletonizer.zone` + plain `Bone` blocks, for when there's no specific card to render. |
| `AppCardTileSkeleton` | The tile-card loading placeholder — renders a real `AppCardTile` with sample text under a `Skeletonizer`, so it can't drift from the real tile. Toggle the **same regions** `AppCardTile` shows (`hasLeading`, `leadingSize`, `hasSubtitle`, `hasDetail`, `hasTrailing`, `variant`, `backgroundColor`). Feed it to `AppAsyncView.loadingBuilder`. |

A bespoke card's skeleton (the real card's shape isn't a plain tile) renders
the **real** card widget with a hard-coded sample entity under `Skeletonizer`,
instead of a hand-drawn parallel copy. A media/chart sub-widget that can't
safely take sample data gets a `Skeleton.replace` annotation in the real
widget instead, to avoid a real network fetch while skeletonized.

| Widget | Purpose |
| ------ | ------- |
| `AppLoadingIndicator` | The house spinner. |
| `LoadingOverlay` (+ `LoadingController`) | Full-screen blocking overlay for an in-flight action, Riverpod-driven. Ramps in/out via Motor — see [09 § Motion](09-theme-system.md#6-motion). |
| `AppContentTransition` | Native keyed two-child fade-through for a content-state swap (skeleton→data, loading→error). `AppAsyncView` delegates to it. |

Snackbars are a `BuildContext` extension, not a widget:

```dart
context.showSuccessSnackBar('Saved');
context.showErrorSnackBar(error.message);
context.showInfoSnackBar('Syncing…');
```

## States

`lib/shared/widgets/states/` — share a plain layout (`AppStateView`), no
Flutter `ThemeData` of their own.

| Widget | Purpose |
| ------ | ------- |
| `AppEmptyState` | "Nothing here yet" placeholder (graphic/title/message/action) — used by `AppAsyncView`. |
| `AppErrorView` | Error placeholder with a retry action — used by `AppAsyncView`. |

## Overlays

`lib/shared/widgets/overlays/` — dialogs share a `DialogThemeData`; bottom
sheets are stock Flutter.

| Widget | Purpose |
| ------ | ------- |
| `showAppConfirmDialog` / `AppConfirmDialog` | Centred confirm/cancel dialog via `AppDialogLayout` (tone-tinted); resolves `true` only on confirm. |
| `showAppCustomDialog<T>` / `AppCustomDialog` | Centred custom-content dialog, same shell. |
| `AppDialogLayout` | The shared centred-dialog shell both helpers render through — scales in from `ModalRoute.animation` (`AppDialogMotion`, see [09 § Motion](09-theme-system.md#6-motion)). Both helpers set `useSafeArea: false` so `AppModalBlur`'s full-bleed backdrop blur reaches the screen edges — **never** call `showDialog` directly for one of these. |
| `AppModalBlur` | Full-bleed backdrop blur behind a dialog (`sigma` param), tinted from the theme. |
| `showImageViewer` | Full-screen pinch-zoom image viewer over a dark scrim; tap the barrier or ✕ to dismiss. |
| `showAppBottomSheet<T>` | **The standard way to open a bottom sheet** — wraps `showModalBottomSheet` with `isScrollControlled`/`useRootNavigator`/`useSafeArea`, an optional `title`, and standard content padding. Chrome (surface, rounded top, drag handle, elevation, scrim) still comes from `AppBottomSheetTheme` (`theme_data/`). `expandable: false` (default) is a content-sized sheet that lifts with the keyboard (short sheets: pickers, short filters); `expandable: true` is a `DraggableScrollableSheet` the user can drag up to near-full-height (long/list sheets). |

## Messaging, search, menu, segmented

| Widget | Purpose |
| ------ | ------- |
| `AppMessageComposer` | `lib/shared/widgets/messaging/` — a reusable message composer: an `AppTextField` with a leading emoji button and an optional attachment button (suffix), plus a send `AppButton`. Tapping the emoji button opens an inline panel below the field (never covering it); an optional GIF tab is feature-agnostic — the caller supplies its own `gifPanelBuilder`. Not wired into any screen in this template — a building block for a chat/comments/messaging feature you add. |
| `EmojiPickerPanel` | Emoji picker with search + category tabs, backing `AppMessageComposer`. |
| `AppSearchBar` | Debounced search field, a thin wrapper over Material's `SearchBar` — fires `onChanged` with the trimmed term after a pause in typing. `onFilterPressed` + `hasActiveFilters` add a built-in filter icon instead of hand-rolling a trailing `IconButton`; `clearOnDispose` clears search state a kept-alive provider would otherwise leave stuck filtered. |
| `AppFilterChip` / `AppFilterChipsBar` | A **descriptor** (`AppFilterChip`, not a widget — mirrors `AppChoice`/`AppChoiceChips`) rendered as a row of chips. Two kinds: a **mode** chip (`onRemoved: null` — always shown, e.g. a view switch that replaced a `TabBar`) and a **filter** chip (`onRemoved` set — shown only when non-default, ✕ clears just that one). Sits as a sibling immediately below the search bar (or app bar), at the list's horizontal padding. |
| `AppMenu` | Popup menu / M3 menu wrapper (`AppMenuItem`, with an optional destructive `tone: AppTone.error`). |
| `AppChoiceChips<T>` | Horizontal scrollable single-select `ChoiceChip` row (`AppChoice<T>`), themed by `AppChipTheme`. |
| `AppDoubleBackToExit` | Press-back-twice-to-exit wrapper (Android convention; a no-op on iOS) — flat by design, not part of a design-system component set. |

### Filter-sheet conventions

> **A chip-clearing callback must resend every other current value.** A
> controller's `applyFilters({...})` typically has several optional named
> params that overwrite unconditionally; a chip's `onRemoved` that only passes
> the one field it's clearing silently resets every sibling field to its
> default too. Route every chip removal through one local `_clear()` helper
> per feature that re-reads and re-sends every current value with exactly one
> replaced.
>
> **Guard a filter sheet's "other" controller.** When a filter sheet's
> dropdown switches between two bodies backed by different providers, only
> read or apply to the **currently selected** body's controller. Touching the
> other one unconditionally instantiates it and fires its network call even
> though nobody is viewing that body yet.

## Role-gated UI (RBAC)

`RoleGate` ([`lib/shared/widgets/role_gate.dart`](../lib/shared/widgets/role_gate.dart))
shows its child only when the current user's role passes a predicate —
`RoleGate.when(allow: (user) => ..., child: ...)` for an arbitrary predicate,
or the shorthand `RoleGate.role('admin', child: ...)`. `CurrentUser.roles` is
an open string set this template assumes nothing about — define your own role
values. This is a UX affordance, not a security boundary: your backend must
still enforce every policy server-side. See
[06 · Security & Auth](06-security-and-auth.md).

## Motion primitives

`AppPressable`, `AppReveal`, `AppAnimatedNumber` and `AppContentTransition`
also live under `lib/shared/widgets/` (`app_pressable/`, `app_reveal/`,
`app_animated_number/`, `feedback/`), but they're documented as a set in
[09 § Motion](09-theme-system.md#6-motion) rather than repeated here, since
they only make sense alongside the two-engine doctrine.

---

See [11 · UI Conventions](11-ui-conventions.md) for how to compose these into a
screen, and [09 · Theme System](09-theme-system.md) for the tokens they're
built from.
