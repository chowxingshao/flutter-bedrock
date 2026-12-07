# Component stories and catalog generation — design

Sub-project 8 of the [production-readiness roadmap](../2026-12-07-production-readiness-roadmap.md). Approved with the owner on 2026-12-07.

## Goal

Every public widget in `lib/shared/widgets` has a story: a list of named states (Default, Disabled, Loading, Error, ...) that the native catalog shows on the phone. A test fails when a widget has none. Generating a component also writes its story and a starter test, as React Bedrock's `pnpm gen component` writes a component, a test and a `.stories.tsx`. The hand-written 455-line `catalog_examples.dart` is replaced by per-widget story files.

## Decisions

| Question | Decision |
| --- | --- |
| Where are stories browsed? | On the phone, in the existing catalog (`flutter run --flavor dev -t lib/main_catalog.dart`). Android/iOS only, no desktop or web target. Widgetbook (roadmap option A) is out: its docs recommend a separate `widgetbook/` project, and its UI targets wide screens. |
| Approach | Roadmap option C (hybrid): keep and extend the native catalog, no new dependency, plus generator stubs. |
| What a story holds | Named states only. No knobs panel; the model leaves room to add knobs later without rewriting stories. |
| Existing catalog | Migrate every example to per-widget stories. The API-scenario and motion demos stay as showcase pages. `catalog_examples.dart` is deleted. |
| Registration | An anchored registry list (`lib/catalog/stories/story_registry.dart`), filled by the generator through `tool/generator/wiring.dart`, like routes and database tables. |
| Guard | Strict: every public shared widget has a story, a `covers` entry, or an exemption with a written reason. The gap closes to zero in this sub-project. |
| Tests from stories | Every state is smoke-tested on every OS (light, dark, 2x text). A state can opt into a Linux golden. Existing shared-widget goldens stay as they are. |
| Strings | Story and state labels are English literals (developer-facing; the component name is its class name). Sample content reuses existing ARB keys. The generator adds no ARB keys. Family titles keep their `catalog*` keys. |
| Generator output | Widget, story and starter widget test. |

## 1. Story model and catalog shell

### Model

`lib/catalog/story.dart`. It imports Flutter and `catalog_registry.dart` only: no features, no core services, no GetIt.

```dart
class WidgetStory {
  const WidgetStory({
    required this.type,
    required this.family,
    required this.states,
    this.covers = const [],
    this.note,
  });

  /// The shared widget this story documents, e.g. AppButton.
  final Type type;

  /// The catalog family it is listed under.
  final CatalogSection family;

  /// At least one; names unique within the story.
  final List<StoryState> states;

  /// Closely related shared widgets this story also shows (AppRangeSlider on
  /// the AppSlider story, AppCardLeading on the AppCard story).
  final List<Type> covers;

  /// Optional one-line developer note shown under the title.
  final String? note;
}

class StoryState {
  const StoryState(this.name, this.builder, {this.golden = false});

  /// 'Default', 'Disabled', 'Loading', 'Error', ... Letters, digits and
  /// spaces only (golden file names are built from it).
  final String name;

  /// May return a StatefulBuilder for interactive demos (pickers, toggles).
  final WidgetBuilder builder;

  /// Opt into a Linux golden (section 3).
  final bool golden;
}
```

### Files

- One story per widget: `lib/catalog/stories/<family>/<widget>_story.dart`, exporting one top-level `final <widget>Story = WidgetStory(...)`. `<family>` is the `CatalogSection` name.
- `lib/catalog/stories/story_registry.dart`: `final List<WidgetStory> catalogStories = [...]`, with one anchor, `// bedrock:anchor catalog-stories`, as the last line inside the list (new entries go above it). Imports are added with the generator's existing `addImport`, which inserts and re-sorts the import block, as the feature generator does for the router (amended during planning, 2026-12-07; the design had a second, imports-only anchor).
- `CatalogSection` stays in `lib/catalog/catalog_registry.dart`.

### Catalog shell

- `CatalogApp` and its root controls (theme mode, locale, radius, borders, density, text scale, RTL, reduced motion) stay unchanged. So do the ten family tiles.
- A family tile opens a list of that family's stories, one tile per widget, sorted by type name. Families `motion` and `api` also list their showcase page as a tile.
- A story tile opens a story page: the widget's name, the optional note, then every state in order, each under a small heading and inside an `AppCard`. You scroll through the states; there is no state picker.
- Showcases: `motion_example.dart` and `api_scenario_example.dart` stay as they are, reached from their family's list.
- The catalog keeps its isolated Riverpod scope and never boots GetIt, auth, Firebase or database services.

## 2. Coverage guard

`test/catalog/story_coverage_test.dart`. It runs wherever `flutter test` runs: `Analyze & test` in CI, the pre-push hook, local runs. There is no new tool or CI job.

### Which classes are shared widgets

- The test scans `lib/shared/widgets/**/*.dart` (not `*.g.dart`) for public classes that extend `StatelessWidget`, `StatefulWidget`, `ConsumerWidget`, `ConsumerStatefulWidget`, `InheritedWidget`, `InheritedNotifier` or `InheritedModel`. It also counts any public class that extends a shared widget it has already found, transitively.
- Generic parameters are ignored: `AppDropdownField<T>` is `AppDropdownField`, and a registered `Type` is compared by its name with any `<...>` removed.
- A base is classifiable when it is a widget base, a known non-widget base (`ThemeExtension`, `DataTableSource`, `ChangeNotifier`), a class declared in `lib/shared/widgets` (for example `AppIconData`), or a generated private base (`_$...`). If a public class with a name starting with `App` extends any other base, the test fails and names it. The fix is to add the base to the right list deliberately; the test never guesses.

### Covered

A widget is covered by exactly one of:

1. a story whose `type` it is,
2. a story whose `covers` lists it,
3. an entry in `test/catalog/story_exemptions.dart`:

```dart
/// Shared widgets with no story, each with the reason. Keys are real types,
/// so renaming a widget breaks compilation instead of leaving a stale entry.
const Map<Type, String> storyExemptions = {
  RoleGate: 'Reads the signed-in session; shown on the Items screen.',
};
```

### Failures

The test fails, naming the class and the fix, when:

1. a shared widget is not covered;
2. an exemption reason is empty;
3. an exempt widget also has a story or a `covers` entry;
4. a widget is covered twice (two stories, or a story plus `covers`);
5. a story's `type` or `covers` entry is not a shared widget ("feature compositions belong in features").

### Baseline

Measured during planning with the scan above (generic and multi-line declarations included): 69 widget classes, of which 22 are named nowhere in `lib/catalog` (the roadmap's 21 plus `AppAsyncView`). At the end of this sub-project none are uncovered: 58 get their own story, 7 are covered by a related story (`AppRangeSlider`, `AppCardLeading`, `AppSearchAppBarBottom`, `AppDialogLayout`, `AppStateView`, `OnlineStatusScope`, `AppSkeletonizerScope`), and 4 are exempt (`RoleGate`, `LoadingOverlay`, `AppDoubleBackToExit`, `AppUnsavedChangesGuard`). Every reason is reviewed in the PR.

The launch helpers `showAppSnackBar`, `showAppBottomSheet`, `showAppDateRangePicker` and `showAppConfirmDialog` have no widget class of their own. They keep a demo as a named state in the closest story (AppBanner, AppCustomDialog, AppDatePicker and AppConfirmDialog), and that story's note says so.

### Rulebook

A new rule, "Every shared widget has a story", in `docs/rules/widgets.md` (the existing widget rule page, already linked from `docs/README.md`), with Incorrect/Correct code, pointing at this test, so `test/tool/docs_rulebook_test.dart` stays green.

## 3. Tests driven by stories

### Smoke test

`test/catalog/story_smoke_test.dart`, on every OS. For each registered story and state, one `testWidgets` pumps the state inside the story page's card frame, on a 390x844 phone at DPR 1, three times: light at text scale 1, dark at text scale 1, and light at text scale 2. It pumps fixed durations, not `pumpAndSettle` (loading indicators and skeletons never settle), and asserts `tester.takeException()` is null; a layout overflow throws in tests. Budget: about 150 states, roughly 20-30 s added to the suite.

### Registry test

`test/catalog/story_registry_test.dart`: every story has at least one state; state names are unique within a story and match `^[A-Za-z0-9 ]+$`; story types are unique.

### Opt-in goldens

- `test/goldens/stories/story_states_golden_test.dart`: tagged `golden`, wrapped in a group with `skip: goldenSkipReason`. The name ends in `_golden_test.dart`, so `golden_gate_test` covers it.
- For each state with `golden: true`, it pumps the state with the existing `pumpGolden`, in light and dark, and matches `stories/goldens/<widget>_<state>_<mode>.png`. `<widget>` is the type name in snake_case; `<state>` is the state name in snake_case. Example: `app_icon_button_disabled_dark.png`.
- To start, 4-6 states opt in, from widgets that have no golden yet. That proves the path without duplicating `shared_widgets_golden_test.dart`, which is unchanged.
- The baseline comes from Linux CI with the `update-goldens` label, as in sub-project 2.

### Orphan guard

A plain test on every OS (in `story_registry_test.dart`): every PNG under `test/goldens/stories/goldens/` matches a `golden: true` state and mode. Renaming a state or turning `golden` off fails until the stale PNG is deleted. A missing PNG already fails on Linux CI.

### Catalog test

`test/catalog/catalog_test.dart` keeps "the catalog runs without initializing app services" and walks from a family tile to a story page to a rendered state. Its per-section narrow-phone scroll tests are replaced by the smoke test.

## 4. Generator, migration and docs

### Generator

`dart run tool/generate.dart component <name> [--family <section>]`

- `--family` takes a `CatalogSection` name; default `surfaces` (the template wraps `AppCard`). An unknown family is an error that lists the valid names.
- Creates:
  1. `lib/shared/widgets/<name>/<name>.dart` (unchanged template).
  2. `lib/catalog/stories/<family>/<name>_story.dart`: a `WidgetStory` with a working `Default` state that shows `AppLocalizations.of(context).catalogSample`, commented `Disabled` / `Loading` / `Error` placeholders, and a one-line comment about `golden: true`.
  3. `test/shared/widgets/<name>_test.dart`: pumps the widget with `pumpApp` and finds it.
- Modifies `lib/catalog/stories/story_registry.dart`: the entry through `insertAtAnchor`, the import through `addImport`. The anchor joins `anchors` in `tool/generator/wiring.dart`, so `test/tool/generator_anchors_test.dart` protects it.
- The next-step text drops "add it to the catalog by hand" and says to fill in the story's states.
- `tool/verify_generators.dart` needs no new step: it already runs `flutter test` in its copy, so the generated `status_pill` is smoke-tested, counted by the coverage guard, and checked by its starter test.

### Migration

Family by family, one commit each. Each family's examples move from `catalog_examples.dart` into story files, keeping today's behavior (interactive demos become `StatefulBuilder` states). The 22 uncovered widgets each get a story, a `covers` entry or a reasoned exemption. After the last family, `catalog_examples.dart` is deleted.

### Docs

- `docs/component-catalog.md`: rewritten. Running it, families, stories and states, adding a story, the golden opt-in, `covers`, exemptions, showcases.
- `docs/generators.md`, "Component": the three files, `--family`, the anchors.
- `docs/testing.md`: the smoke test, story goldens, the orphan guard.
- `docs/rules/widgets.md`: the new coverage rule.
- `CLAUDE.md`: the anchor rule also names `lib/catalog/stories/story_registry.dart`.
- `docs/component-inventory.md`: one line pointing to stories.
- `CHANGELOG.md`: an entry with Kuala Lumpur date and time.

## Out of scope

Knobs; Widgetbook or any new dependency; desktop or web targets; stories for feature compositions; device frames; changes to the existing shared-widget or screen goldens.

## Verification

- `flutter test --no-pub`: green on Windows (goldens skipped); the coverage, registry, smoke and catalog tests pass.
- `flutter analyze --fatal-infos --fatal-warnings`; `dart format --output=none --set-exit-if-changed lib test tool`.
- `dart run tool/check_architecture.dart`, `dart run tool/check_design_tokens.dart`, `dart run tool/check_rulebook.dart`.
- `dart run tool/verify_generators.dart`: green.
- The catalog run by hand on the Pixel_9 emulator: family, story page, states, with the root controls (dark, zh, 2x text, RTL).
- On the PR: every CI job green, story goldens baselined with the `update-goldens` label.

## Done when

- `component <name>` writes the widget, a registered story and a passing test; `verify_generators` is green.
- Every public shared widget has a story, a `covers` entry, or an exemption with a reason, and the coverage test enforces it in CI.
- Every story state passes the smoke test in light, dark and 2x text.
- The opt-in story goldens are baselined on Linux, and the orphan guard passes.
- The catalog shows families, stories and states on the phone; `catalog_examples.dart` is gone.
- The docs, the rulebook and `CLAUDE.md` are updated.
