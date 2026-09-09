# 11 · UI Conventions

How screens are composed from the tokens ([09](09-theme-system.md)) and widgets
([10](10-widget-catalog.md)) — folder layout rules, screen composition, and the
house Do/Don't list.

---

## Screen composition & where widgets live

A screen's `build` should read like a **table of contents** — the scaffold plus
a few well-named children. Always split UI into widget **classes** (never
`Widget _buildX()` helper methods — classes give `const` + tighter rebuilds).
Then place each by tier:

| Tier | Where it goes | Example |
| ---- | ------------- | ------- |
| **Reusable concept** | `lib/shared/widgets/<component>/` as a public `App*` widget, themed from tokens | `AppAvatarGroup`, `AppChip` |
| **Feature-specific chunk** | `features/<feature>/presentation/widgets/<name>.dart` | `AuthScaffold` (`features/auth/presentation/widgets/auth_scaffold.dart`) |
| **Truly one-off + tiny** | a private `_Foo` class kept in the same file | `SettingsScreen`'s private `_ThemePickerBody`/`_FontPickerBody`/`_LanguagePickerBody` |

**Extract to its own file when _any_ is true:** reused by ≥2 screens; it's a
nameable reusable concept; or it's more than ~40–60 lines / makes the screen
hard to scan. Don't over-abstract a used-once widget into `shared/` — extract
on the **second** use or when the file gets unwieldy.

List rows are typically feature-specific `*_card.dart` widgets built on
`AppCard` (not `*_tile`), separated by `SizedBox(AppSpacing.sm)`. The
`_template` example screen keeps its rows as plain `ListTile`s to stay
minimal — once your feature has real card content, promote each row to its
own `*_card.dart` widget on `AppCard`, same as any other reusable chunk.

---

## `AppCard` = a surface `variant` + a composed `child`

Pick the surface treatment via `variant` (`outlined` default · `elevated` ·
`filled`) and build the card's content in `child`. There are no structured
header slots (`leading`/`title`/`subtitle`/`trailing`/`header`/`divided`) —
every card composes its own header inside `child`, reusing `AppCardLeading`
(an `AppIcon` in a coloured container) as the leading badge where needed. This
was a Figma-redesign migration; it's complete — the old slot-based API no
longer exists.

---

## Component-first colocation

Shared widgets are organised **one folder per component** — the widget, its
variant-resolution logic, and its theme live together instead of being split
across `widgets/` and `theme/`:

```
lib/shared/widgets/
├── app_badge/
│   ├── app_badge.dart        # PUBLIC entry: the widget + its enums (AppBadgeType)
│   └── app_badge_theme.dart  # AppBadgeTheme.build(...) — registered centrally
├── app_button/               # 3-file split
│   ├── app_button.dart       # AppButton (+ AppButtonVariant; size: shared AppSize)
│   ├── app_button_style.dart # variant·tone·size·shape → ButtonStyle (internal)
│   └── app_button_theme.dart # base Material button themes
├── app_icon_button/
│   ├── app_icon_button.dart       # AppIconButton (circular, icon-only)
│   └── app_icon_button_style.dart
├── app_icon/
│   ├── app_icon.dart         # AppIcon (+ AppIconData, AppIconShape)
│   ├── app_icon_data.dart    # sealed AppIconData: AppGlyphData | AppImageData
│   ├── app_icons.dart        # AppIcons — the semantic glyph catalog
│   ├── app_images.dart       # AppImages — bundled illustration assets
│   └── app_icon_theme.dart
├── app_icon_with_container/
│   ├── app_icon_with_container.dart       # AppIconWithContainer (size: shared AppSize)
│   └── app_icon_with_container_style.dart # size → (containerSize, iconSize) resolver (internal)
├── app_avatar/
│   ├── app_avatar.dart       # AppAvatar (sized initials when imageUrl is null/empty)
│   └── app_avatar_group.dart # AppAvatarGroup — nests AppAvatar
├── app_chip/
│   ├── app_chip.dart         # AppChip (re-exports the shared AppTone; size: AppSize small/medium/large)
│   ├── app_chip_style.dart   # size → ChipSizeSpec (padding/label/icon) resolver (internal)
│   └── app_chip_theme.dart   # the AppSize.small baseline; AppChip overrides medium/large per instance
├── app_choice_chips/
│   └── app_choice_chips.dart # AppChoiceChips<T> (+ AppChoice<T>) — ChoiceChip-based single-select
├── app_filter_chips/
│   └── app_filter_chips_bar.dart # AppFilterChipsBar — a scrollable multi-select filter row
├── app_card/
│   ├── app_card.dart         # AppCard (+ AppCardVariant) — backgroundColor only, no decorative overlay
│   └── app_card_theme.dart
├── app_card_tile/
│   ├── app_card_tile.dart    # AppCardTile — leading + title/subtitle/detail + trailing, wraps AppCard
│   └── app_card_tile_skeleton.dart  # AppCardTileSkeleton — matches AppCardTile's layout exactly
├── app_info_card/
│   ├── app_info_tile.dart    # AppInfoTile — a themed ListTile row (inverted title/subtitle emphasis)
│   └── app_info_card.dart    # AppInfoCard — AppCard of divided AppInfoTile/AppSettingsRow children
├── app_author_byline/
│   └── app_author_byline.dart # AppAuthorByline (+ AppBylineLayout: stacked/inline/trailingMeta)
├── app_section/
│   └── app_section.dart     # AppSection (+ AppSection.text) — a titleSmall heading over free-form body
├── app_section_label/
│   └── app_section_label.dart # AppSectionLabel — a labelSmall label above a list row/section
├── app_markdown/
│   └── app_markdown.dart     # AppMarkdown — small safe Markdown-as-text subset
├── app_file_card/
│   ├── app_file_card.dart       # AppFileCard (+ re-exports AppFileKind & helpers)
│   └── app_file_card_style.dart # AppFileKind classification + tone/colour lookup (internal)
├── app_banner/
│   └── app_banner_theme.dart # MaterialBannerThemeData — no AppBanner widget; themes Flutter's MaterialBanner directly
├── app_menu/
│   ├── app_menu.dart         # AppMenu (+ AppMenuItem, re-exports AppTone)
│   └── app_menu_theme.dart   # popupMenu/menu/menuBar/menuButton — dropdownMenu lives
│                              #   in forms/app_input_theme.dart instead (shares the field theme)
├── app_segmented_button/
│   └── app_segmented_button_theme.dart # SegmentedButtonThemeData for Material's stock SegmentedButton,
│                                        #   if you use one directly — the app's own single-select
│                                        #   control is AppChoiceChips instead
├── app_search/
│   ├── app_search_bar.dart          # AppSearchBar
│   ├── app_search_app_bar_bottom.dart # wraps AppSearchBar as an AppScaffold appBarBottom slot
│   └── app_search_theme.dart
├── app_pressable/
│   └── app_pressable.dart    # AppPressable (+ .ink, AppPressIntensity) — Motor press-scale, no ThemeData
├── app_reveal/
│   └── app_reveal.dart       # AppReveal (+ .list) — flutter_animate fade+rise, no ThemeData
├── app_animated_number/
│   └── app_animated_number.dart # AppAnimatedNumber — Motor counter, no ThemeData
├── forms/                    # a GROUP of inputs that share one Flutter theme
│   ├── app_input_theme.dart  # shared InputDecorationTheme builder — at the parent
│   ├── app_text_field.dart · app_text_area.dart · app_dropdown_field.dart ·
│   ├── app_checkbox.dart · app_switch.dart · app_field_label.dart ·
│   ├── app_date_picker.dart · app_time_picker.dart · app_date_time_picker.dart ·
│   └── app_media_picker.dart # AppMediaPicker — images/video (image_picker) + optional files (file_picker)
├── states/                   # a GROUP sharing one Flutter *layout* (no ThemeData)
│   ├── app_state_view.dart   # AppStateView — internal shared layout
│   ├── app_empty_state.dart  # AppEmptyState
│   └── app_error_view.dart   # AppErrorView
├── feedback/                 # a GROUP of loading/skeleton/transition widgets
│   ├── skeleton.dart            # AppListSkeleton
│   ├── app_skeletonizer_scope.dart # AppSkeletonizerScope — app-wide SkeletonizerConfig
│   ├── app_loading_indicator.dart
│   ├── loading_overlay.dart · loading_overlay.g.dart  # LoadingOverlay + LoadingController (Riverpod)
│   └── app_content_transition.dart  # AppContentTransition — fade-through AnimatedSwitcher wrapper; see 09 § Motion
├── lists/                    # a GROUP of list/async-state scaffolding (no shared ThemeData)
│   ├── app_list_view.dart          # AppListView — zero-padding-default ListView wrapper
│   ├── app_async_view.dart         # AppAsyncView — AsyncValue → loading/error/empty/data
│   └── app_refreshable_center.dart # AppRefreshableCenter
├── overlays/                  # a GROUP of dialogs/sheets sharing one Flutter *ThemeData* each
│   ├── app_dialog.dart              # AppDialogLayout — the shared centred-dialog shell;
│   │                                  #   scales in from ModalRoute.animation, see 09 § Motion
│   ├── app_dialog_theme.dart        # DialogThemeData
│   ├── app_dialog_motion.dart       # AppDialogMotion.style — the house dialog AnimationStyle
│   ├── app_confirm_dialog.dart      # showAppConfirmDialog + AppConfirmDialog
│   ├── app_custom_dialog.dart       # AppCustomDialog + showAppCustomDialog<T>
│   ├── app_modal_blur.dart          # AppModalBlur (sigma param) — full-bleed backdrop blur behind a dialog
│   ├── app_image_viewer.dart        # showImageViewer / showImageViewerFromProvider
│   └── app_bottom_sheet.dart        # showAppBottomSheet<T> — the standard sheet entry point
├── layouts/                   # a GROUP of top-level screen chrome, one subfolder per component
│   ├── app_app_bar/          # AppAppBar (+ AppBarAction) + AppAppBarTheme
│   ├── app_bottom_navigation_bar/  # AppBottomNavigationBar — thin wrapper over Flutter's NavigationBar
│   └── app_scaffold/         # AppScaffold — the standard feature-screen Scaffold wrapper
├── settings/
│   └── app_settings_row.dart    # AppSettingsRow (.info/.navigation/.action) — a row inside an AppInfoCard
├── messaging/                 # a GROUP of chat-style composer widgets (no shared ThemeData)
│   ├── app_message_composer.dart # AppMessageComposer — a themed text/emoji/GIF message input
│   ├── emoji_picker_panel.dart   # EmojiPickerPanel (+ search, category tabs)
│   └── emoji_data.dart           # emojiCategories — the emoji dataset, split out of the panel
└── app_double_back_to_exit.dart # AppDoubleBackToExit — flat by design, not part of the Figma system
```

There is no `app_drawer/` — this template's navigation is bottom-tab only (see
[10](10-widget-catalog.md)); a project that needs a drawer adds its own
`layouts/app_drawer/` following the same pattern.

### Rules

1. **Group by component**, flat files inside each folder (no inner `widget/` /
   `theme/` subfolders). Widgets that **share one Flutter `*ThemeData`** (the form
   inputs all read `InputDecorationTheme`) sit together under a **parent group**
   folder (`forms/`), with that shared theme builder living at the parent. A group
   can also share a plain **layout** instead of a `*ThemeData` — `states/` has no
   Flutter theme of its own; `AppEmptyState` and `AppErrorView` both compose the
   internal `AppStateView` (graphic/title/message/action).
2. **The `<component>.dart` file is the public entry** — it exports the widget and
   any enums/types callers need (variant, tone, size). A `_style.dart` (variant →
   concrete spec resolver) is added **only for complex, multi-variant** widgets
   (Button, Chip, IconButton, …); simple widgets stay a single file.
3. **The theme is defined in the folder but registered centrally** in
   `AppTheme.build`. Our themes are Material component themes
   (`BadgeThemeData`, `ChipThemeData`, …), not per-component `ThemeExtension`s —
   only `AppColors`/`AppTextStyles` are extensions.
4. **Shared, cross-cutting types don't go in a component folder** — the tone enum
   `AppTone` lives in `theme/enums/app_tone.dart` (shared enums each get their own
   file under `theme/enums/`) and is re-exported by the components that use it.
   Promote an enum to shared only on its **second** real consumer.
5. **Compose by nesting the widget, not flattening its fields.** When one `App*`
   widget renders another, it takes that widget as a **param typed as the widget
   itself** — never that widget's fields copied onto its own constructor. `AppIcon`
   takes `badge: AppBadge?`; `AppIconWithContainer` takes `icon: AppIcon`;
   `AppAvatarGroup` nests `AppAvatar`. One source of truth for the nested
   widget's API — it can grow without churning every widget that composes it.
   (This is *not* for plain decoration like a padding or a `Color` — only when a
   real sibling `App*` widget already exists.)
6. **Deprecate forward during a migration — never break callers mid-flight.**
   When a redesign replaces a public field, don't delete it outright: mark it
   `@Deprecated('use X instead')`, keep it wired, and route new code to the new
   API (suppress the same-package warning in that one file with
   `// ignore_for_file: deprecated_member_use_from_same_package`). A later,
   separate pass deletes it once every caller has migrated.

---

## Dialog & bottom-sheet chrome (call-site rules)

- **Dialogs** — use `showAppConfirmDialog` / `showAppCustomDialog<T>`, never a
  raw `showDialog`. They already set `useSafeArea: false` so `AppModalBlur`'s
  blur reaches the screen edges; the backdrop is blurred **and** tinted
  (`AppColors.barrier`). Both render through the shared `AppDialogLayout`: an
  icon badge overhanging the top edge, a corner close button, a centred
  title/message, then the action area.
- **Bottom sheets** — use `showAppBottomSheet<T>`, the standard entry point.
  It already wires `isScrollControlled`, `useRootNavigator`, `useSafeArea`,
  standard content padding, and an optional `title` — never pass
  `showDragHandle`/`backgroundColor`/`shape` at the call site; chrome (surface,
  rounded top, drag handle, elevation, scrim) comes entirely from
  `AppBottomSheetTheme`. Pick the shape via `expandable`: `false` (default) for
  a content-sized sheet that lifts above the keyboard (short pickers/filters);
  `true` for a `DraggableScrollableSheet` the user can drag between `minSize`
  and `maxSize` (long/list content), whose scroll controller `builder` binds
  to. The scrim is tinted the same as dialogs but **not** blurred — blur is
  dialogs-only.

---

## Do / don't

- ✅ Read colours/text/sizing from `context.appColors`, `context.appText`
  (M3 names), `context.colors`, `AppSpacing`/`AppRadius`/`AppIconSize`.
- ✅ Use raw Material widgets — the theme styles them.
- ✅ Use `AppTone` for any semantic-coloured component; resolve via
  `tone.resolve(colors)`.
- ✅ Add a shared widget only when it adds behavior/composition/a safer API, and
  give it its own `app_<name>/` folder with its theme colocated.
- ✅ Wrap feature screens in `AppScaffold` (a bespoke flow like auth uses its own
  scaffold, e.g. `AuthScaffold` — see 10 for when that's appropriate).
- ✅ Compose screens from widget **classes**, not `_buildX()` helper methods.
- ❌ Don't hard-code colours, font sizes, radii, sizes, or spacing — even in a
  theme builder (pull from `resources/`).
- ❌ Don't set a theme-owned property on a widget — put it in the component theme.
- ❌ Don't use a text style outside the M3 scale in new code.
- ❌ Don't wrap a Material widget 1:1 just to rename it, or add a font/colour
  outside the token files.
- ❌ Don't copy a shared enum (e.g. tone) into a component — reuse `AppTone`.
- ❌ Don't add a `FloatingActionButton` — primary actions go in the app bar.
- ❌ Don't call raw `showDialog` for a confirm/custom dialog, or pass
  `showDragHandle`/`backgroundColor`/`shape` to `showAppBottomSheet`.
