# Component catalog

Run `flutter run --flavor dev -t lib/main_catalog.dart` on Android/iOS. The catalog uses the app's shared controls, themes and localization. It has an isolated Riverpod scope for UI navigation helpers and never boots GetIt, auth, Firebase or database services.

This is a demonstration of `lib/shared/widgets`, not a separate set of raw Flutter examples. Domain-specific components belong in features. The [inventory](component-inventory.md) lists exact mappings and deliberate mobile differences from React Bedrock.

## Families, stories and states

The catalog opens on ten family tiles: actions, inputs, selection, surfaces, navigation, overlays, feedback, lists, motion and API scenarios. Root controls change appearance, locale, radius, borders, density, text scale, RTL and reduced motion.

- A family tile opens a list with one tile per widget story, sorted by widget name.
- A story tile opens the story page: the widget name, an optional one-line note, then every state in order. Each state has a small heading and sits in an `AppCard`. You scroll; there is no state picker.
- A **showcase** is a page that shows a flow, not one widget. There are three: "Motion engine" and "Motion recipes" (family motion) and "API scenarios" (family API). They are listed after the stories of their family and defined in `lib/catalog/catalog_showcases.dart`.

## Adding a story

`dart run tool/generate.dart component <name>` writes the story for you ([generators](generators.md#component)). To add one by hand:

1. Create `lib/catalog/stories/<family>/<widget>_story.dart`. `<family>` is the `CatalogSection` name and the file is the widget's snake_case name plus `_story`. It exports one top-level `final <widget>Story = WidgetStory(...)`.
2. Fill in the model (`lib/catalog/story.dart`):
   - `WidgetStory`: `type` (the widget), `family` (a `CatalogSection`), `states` (at least one), `covers` (optional, see below) and `note` (optional).
   - `StoryState(name, builder, {golden})`: `builder` is a `WidgetBuilder`.
3. Register it in `lib/catalog/stories/story_registry.dart`: add the entry above the `// bedrock:anchor catalog-stories` line, and the import with the others. Never remove the anchor.

Rules for states:

- Names are letters, digits and spaces only, and unique within the story. Golden file names are built from them.
- Labels are English literals. Sample content inside a widget reuses existing ARB keys through `AppLocalizations.of(context)` (`catalogSample`, `itemsName`, ...). Do not add ARB keys for stories.
- A demo with state (a picker, a toggle) returns a `StatefulBuilder` from its builder. Enabled callbacks are `() {}`; disabled ones are `null`.
- `storyColumn` (in `story.dart`) stacks several variants full-width with a small gap.
- Use shared widgets and semantic tokens. A fixed demo size uses a `SizedBox` with a `// token-ok: <reason>` comment on the line or the line above, so `dart run tool/check_design_tokens.dart` passes.
- A helper such as `showAppSnackBar`, which has no widget class, becomes a named state in the closest story, and that story's `note` says so.

## `covers` and exemptions

Use `covers` when a closely related widget is already shown inside another widget's story. `AppRangeSlider` is listed on the `AppSlider` story, and `AppCardLeading` on the `AppCard` story. A widget is covered once, either by its own story or by one `covers` entry.

Use an exemption when a widget cannot be shown alone: it only changes behavior, needs app services the catalog does not boot, or is mounted once at the app root. Add it to `test/catalog/story_exemptions.dart`, a `Map<Type, String>` from the widget to the reason. The reason must not be empty. The keys are real types, so renaming a widget breaks compilation instead of leaving a stale entry. There are four today: `RoleGate`, `LoadingOverlay`, `AppDoubleBackToExit` and `AppUnsavedChangesGuard`. Every reason is reviewed in the pull request.

## Tests from stories

Every registered story is tested without you writing a test.

- **Smoke test** (`test/catalog/story_smoke_test.dart`, every OS). Each state is pumped on a 390 x 844 phone in light, in dark, and in light at text scale 2. It fails on any thrown exception, including a layout overflow.
- **Registry test** (`test/catalog/story_registry_test.dart`). Every story has at least one state, state names are valid and unique, and story types are unique.
- **Goldens.** A state with `golden: true` also gets a Linux golden in light and dark (`test/goldens/stories/`, [testing](testing.md#story-tests)). Five states opt in today. Use it for a look that is worth guarding pixel by pixel, not for every state.
- **Orphan guard** (in the registry test, every OS). Every PNG in `test/goldens/stories/goldens/` must match a `golden: true` state and mode. Renaming a state or turning `golden` off fails until you delete the stale PNG.

## The guard

`test/catalog/story_coverage_test.dart` scans `lib/shared/widgets` for public widget classes and fails when one has no story, no `covers` entry and no exemption. It also fails on an empty reason, a widget that is both exempt and covered, a widget covered twice, and a story whose type is not a shared widget (feature compositions belong in features). The message names the class and the fix. It runs with `flutter test`, so CI and the pre-push hook enforce it. The rule is in [docs/rules/widgets.md](rules/widgets.md#every-shared-widget-has-a-story).
