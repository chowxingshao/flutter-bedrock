# Component Stories Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every public widget in `lib/shared/widgets` has a story of named states in the native catalog, a test fails when one is missing, and `tool/generate.dart component` writes the widget, its registered story and a starter test.

**Architecture:** A small story model (`WidgetStory`, `StoryState`) in `lib/catalog/story.dart`; one story file per widget under `lib/catalog/stories/<family>/`; an anchored registry list the generator appends to. The existing catalog shell opens family pages listing stories, then story pages rendering every state. Tests read the registry: a smoke test pumps every state, opt-in states get Linux goldens, and a coverage test compares the registry with the widget classes found in source.

**Tech Stack:** Flutter 3.44.6, Dart 3.11, flutter_test, Riverpod 3 (`ProviderScope` only), the repo's generator (`tool/generate.dart`, `tool/generator/*`).

**Spec:** `docs/superpowers/specs/2026-12-07-component-stories-design.md` (read it; this plan argues from it).

## Global Constraints

- Android/iOS only. No new dependency; do not touch version pins or `tool/native_contract.json`.
- Feature-first boundaries: `lib/core` must not import `lib/catalog`. Run `dart run tool/check_architecture.dart`.
- Story and state labels are English literals; sample content inside widgets reuses existing ARB keys through `AppLocalizations.of(context)` (`catalogSample`, `itemsName`, `itemsDescription`, ...). Add no ARB keys. Family titles keep their `catalog*` keys.
- State names match `^[A-Za-z0-9 ]+$` and are unique within a story. Use exactly the state names this plan gives (goldens and later tasks refer to them).
- Use shared widgets and semantic tokens (`AppSpacing`, `context.appText`, `AppIcons`). A fixed demo size uses `SizedBox` with a `// token-ok: <reason>` comment on the line or the line above, as `catalog_examples.dart` does today. Run `dart run tool/check_design_tokens.dart`.
- Interactive states use a `StatefulBuilder` (pattern in Task 2). Enabled callbacks are `() {}`; disabled ones are `null`.
- Never delete or rename `// bedrock:anchor` markers.
- Generated code is committed and never hand-edited. Flutter builds on Windows rewrite `lib/l10n/generated/*.dart` with CRLF-only changes: run `git checkout -- lib/l10n/generated` before every commit.
- Every commit is a Conventional Commit and ends with the line `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` (second `-m`).
- Before each commit run: `dart format lib test tool`, `flutter analyze --fatal-infos --fatal-warnings`, and the tests named in the task. Goldens skip on Windows; that is expected.
- Do not push, open a pull request, or add labels. Task 11 asks the owner first.

---

## File map

| File | Responsibility | Task |
| --- | --- | --- |
| `lib/catalog/story.dart` | `WidgetStory`, `StoryState`, `storyTypeName`, `storyColumn` | 1 |
| `lib/catalog/stories/story_registry.dart` | `catalogStories` list + anchor | 1, then every migration task |
| `lib/catalog/catalog_registry.dart` | `CatalogSection` (unchanged) + `catalogSectionTitle` | 1 |
| `lib/catalog/catalog_showcases.dart` | `CatalogShowcase`, `catalogShowcases` (motion, API) | 1 |
| `lib/catalog/story_pages.dart` | `CatalogFamilyPage`, `StoryPage`, `StoryStatePreview`, `ShowcasePage` | 1, 7 |
| `lib/catalog/catalog_app.dart` | family tiles open `CatalogFamilyPage` | 1 |
| `lib/catalog/stories/<family>/<widget>_story.dart` | one story per widget | 2-6 |
| `lib/catalog/catalog_examples.dart` | legacy pages, deleted | 7 |
| `tool/generator/wiring.dart` | `storyRegistryFile`, `catalogStoriesAnchor`, `anchors` entry | 1 |
| `test/catalog/story_registry_test.dart` | registry invariants; orphan-golden guard | 1, 8 |
| `test/catalog/story_pages_test.dart` | family page, story page, showcase | 1 |
| `test/catalog/story_harness.dart` | `pumpStoryState`, `storyVariants` | 2 |
| `test/catalog/story_smoke_test.dart` | every state × 3 variants builds cleanly | 2 |
| `test/catalog/story_coverage.dart` | source scan + coverage rules (pure) | 7 |
| `test/catalog/story_coverage_test.dart` | unit tests + the real-tree guard | 7 |
| `test/catalog/story_exemptions.dart` | `storyExemptions` | 7 |
| `test/catalog/catalog_test.dart` | boot + walk family → story → state | 7 |
| `docs/rules/widgets.md` | new rule "Every shared widget has a story" | 7 |
| `test/goldens/stories/story_golden_names.dart` | `snakeCase`, `storyGoldenFile`, `storyGoldenSize` | 8 |
| `test/goldens/stories/story_states_golden_test.dart` | opt-in story goldens | 8 |
| `tool/generator/names.dart` | `catalogFamilies`, `componentPlaceholders(family)` | 9 |
| `tool/generate.dart` | `parseComponentArgs`, `generateComponent(family)`, usage | 9 |
| `tool/templates/component/lib/catalog/stories/__family__/__name___story.dart.tmpl` | story template | 9 |
| `tool/templates/component/test/shared/widgets/__name___test.dart.tmpl` | starter test template | 9 |
| `test/tool/generate_test.dart` | generator tests | 9 |
| docs, `CLAUDE.md`, `CHANGELOG.md` | workflow docs | 10 |

---

### Task 1: Story model, registry and the catalog shell

**Files:**
- Create: `lib/catalog/story.dart`, `lib/catalog/stories/story_registry.dart`, `lib/catalog/catalog_showcases.dart`, `lib/catalog/story_pages.dart`, `test/catalog/story_registry_test.dart`, `test/catalog/story_pages_test.dart`
- Modify: `lib/catalog/catalog_registry.dart`, `lib/catalog/catalog_app.dart:56-160`, `tool/generator/wiring.dart:1-30`

**Interfaces:**
- Produces:
  - `class WidgetStory { const WidgetStory({required Type type, required CatalogSection family, required List<StoryState> states, List<Type> covers = const [], String? note}); String get name; }`
  - `class StoryState { const StoryState(String name, WidgetBuilder builder, {bool golden = false}); }`
  - `String storyTypeName(Type type)`: class name without type arguments.
  - `Widget storyColumn(List<Widget> children)`: stretched column with `AppSpacing.sm` gaps.
  - `final List<WidgetStory> catalogStories` in `lib/catalog/stories/story_registry.dart`, anchor line `// bedrock:anchor catalog-stories`.
  - `String catalogSectionTitle(AppLocalizations l, CatalogSection section)`.
  - `class CatalogShowcase { const CatalogShowcase({required CatalogSection family, required String name, required WidgetBuilder builder}); }`, `final List<CatalogShowcase> catalogShowcases`.
  - `CatalogFamilyPage({required CatalogSection section, required String title, List<WidgetStory>? stories})`, `StoryPage({required WidgetStory story})`, `StoryStatePreview({required StoryState state})`, `ShowcasePage({required CatalogShowcase showcase})`.
  - `List<String> storyRegistryProblems(List<WidgetStory> stories)` (top level in `test/catalog/story_registry_test.dart`).
  - In `tool/generator/wiring.dart`: `const storyRegistryFile = 'lib/catalog/stories/story_registry.dart';`, `const catalogStoriesAnchor = '// bedrock:anchor catalog-stories';`, and `storyRegistryFile: [catalogStoriesAnchor]` in `anchors`.

- [ ] **Step 1: Write the failing registry test**

Create `test/catalog/story_registry_test.dart`:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/stories/story_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_test/flutter_test.dart';

final _stateName = RegExp(r'^[A-Za-z0-9 ]+$');

/// Everything wrong with [stories]: duplicate types, empty stories, and state
/// names that are duplicated or not file-safe.
List<String> storyRegistryProblems(List<WidgetStory> stories) {
  final problems = <String>[];
  final types = <String>{};
  for (final story in stories) {
    if (!types.add(story.name)) {
      problems.add('${story.name} has more than one story.');
    }
    if (story.states.isEmpty) problems.add('${story.name} has no states.');
    final names = <String>{};
    for (final state in story.states) {
      if (!_stateName.hasMatch(state.name)) {
        problems.add(
          '${story.name}: state "${state.name}" may use only letters, digits '
          'and spaces.',
        );
      }
      if (!names.add(state.name)) {
        problems.add('${story.name}: state "${state.name}" appears twice.');
      }
    }
  }
  return problems;
}

Widget _empty(BuildContext context) => const SizedBox();

void main() {
  test('the registry is valid', () {
    final problems = storyRegistryProblems(catalogStories);
    expect(problems, isEmpty, reason: problems.join('\n'));
  });

  test('storyRegistryProblems finds every kind of problem', () {
    final problems = storyRegistryProblems([
      const WidgetStory(
        type: Text,
        family: CatalogSection.actions,
        states: [StoryState('A', _empty), StoryState('A', _empty)],
      ),
      const WidgetStory(
        type: Text,
        family: CatalogSection.actions,
        states: [StoryState('Bad-name', _empty)],
      ),
      const WidgetStory(type: Row, family: CatalogSection.actions, states: []),
    ]);
    expect(problems, [
      'Text: state "A" appears twice.',
      'Text has more than one story.',
      'Text: state "Bad-name" may use only letters, digits and spaces.',
      'Row has no states.',
    ]);
  });

  test('storyTypeName drops type arguments', () {
    expect(storyTypeName(Text), 'Text');
    expect(storyTypeName(List<int>), 'List');
  });
}
```

- [ ] **Step 2: Run it to verify it fails**

Run: `flutter test --no-pub test/catalog/story_registry_test.dart`
Expected: FAIL to compile: `story.dart` and `story_registry.dart` do not exist.

- [ ] **Step 3: Write the model and the registry**

Create `lib/catalog/story.dart`:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';

/// One shared widget's entry in the catalog: the named states it can take.
///
/// Register every story in `lib/catalog/stories/story_registry.dart`;
/// `test/catalog/story_coverage_test.dart` fails when a widget in
/// `lib/shared/widgets` has none (docs/component-catalog.md).
class WidgetStory {
  const WidgetStory({
    required this.type,
    required this.family,
    required this.states,
    this.covers = const [],
    this.note,
  });

  /// The shared widget this story documents, for example `AppButton`.
  final Type type;

  /// The catalog family the story is listed under.
  final CatalogSection family;

  /// At least one; names unique within the story.
  final List<StoryState> states;

  /// Closely related shared widgets this story also shows, such as
  /// `AppRangeSlider` on the `AppSlider` story.
  final List<Type> covers;

  /// Optional one-line developer note shown under the title.
  final String? note;

  /// The widget's class name, without type arguments.
  String get name => storyTypeName(type);
}

/// One named look of a story's widget.
class StoryState {
  const StoryState(this.name, this.builder, {this.golden = false});

  /// 'Default', 'Disabled', 'Loading', ... Letters, digits and spaces only:
  /// golden file names are built from it.
  final String name;

  /// Builds the state. Return a `StatefulBuilder` for interactive demos.
  final WidgetBuilder builder;

  /// Whether the state also gets a Linux golden (docs/testing.md).
  final bool golden;
}

/// [type]'s class name without type arguments:
/// `AppDropdownField<dynamic>` becomes `AppDropdownField`.
String storyTypeName(Type type) => type.toString().split('<').first;

/// Stacks [children] full-width with a small gap after each, the usual
/// layout for a state that shows several variants.
Widget storyColumn(List<Widget> children) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    for (final child in children)
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: child,
      ),
  ],
);
```

Create `lib/catalog/stories/story_registry.dart`:

```dart
import 'package:flutter_bedrock/catalog/story.dart';

/// Every story the catalog shows. `dart run tool/generate.dart component`
/// adds new entries above the anchor; never delete or rename it (CLAUDE.md).
final List<WidgetStory> catalogStories = [
  // bedrock:anchor catalog-stories
];
```

- [ ] **Step 4: Run the registry test**

Run: `flutter test --no-pub test/catalog/story_registry_test.dart`
Expected: PASS (3 tests).

- [ ] **Step 5: Protect the anchor**

In `tool/generator/wiring.dart`, below `migrationStepsAnchor`, add:

```dart
const storyRegistryFile = 'lib/catalog/stories/story_registry.dart';
const catalogStoriesAnchor = '// bedrock:anchor catalog-stories';
```

and add `storyRegistryFile: [catalogStoriesAnchor],` as the last entry of `anchors`.

Run: `flutter test --no-pub test/tool/generator_anchors_test.dart`
Expected: PASS, including `lib/catalog/stories/story_registry.dart contains "// bedrock:anchor catalog-stories" exactly once`.

- [ ] **Step 6: Write the failing page tests**

Create `test/catalog/story_pages_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/catalog/story_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/pump_app.dart';

final _stories = [
  WidgetStory(
    type: Text,
    family: CatalogSection.actions,
    note: 'A note',
    states: [
      StoryState('First', (_) => const Text('first body')),
      StoryState('Second', (_) => const Text('second body')),
    ],
  ),
  WidgetStory(
    type: Icon,
    family: CatalogSection.actions,
    states: [StoryState('Only', (_) => const Text('icon body'))],
  ),
  WidgetStory(
    type: Row,
    family: CatalogSection.inputs,
    states: [StoryState('Only', (_) => const Text('row body'))],
  ),
];

void main() {
  testWidgets('a family page lists its own stories by name', (tester) async {
    await pumpApp(
      tester,
      CatalogFamilyPage(
        section: CatalogSection.actions,
        title: 'Actions',
        stories: _stories,
      ),
    );
    expect(find.text('Icon'), findsOneWidget);
    expect(find.text('Text'), findsOneWidget);
    expect(find.text('Row'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Icon')).dy,
      lessThan(tester.getTopLeft(find.text('Text')).dy),
    );
  });

  testWidgets('a story page shows the note and every state', (tester) async {
    await pumpApp(
      tester,
      CatalogFamilyPage(
        section: CatalogSection.actions,
        title: 'Actions',
        stories: _stories,
      ),
    );
    await tester.tap(find.text('Text'));
    await tester.pumpAndSettle();
    expect(find.text('A note'), findsOneWidget);
    expect(find.text('First'), findsOneWidget);
    expect(find.text('first body'), findsOneWidget);
    expect(find.text('Second'), findsOneWidget);
    expect(find.text('second body'), findsOneWidget);
  });

  testWidgets('the motion family lists its showcase', (tester) async {
    await pumpApp(
      tester,
      const CatalogFamilyPage(
        section: CatalogSection.motion,
        title: 'Motion',
        stories: [],
      ),
    );
    expect(find.text('Motion engine'), findsOneWidget);
    await tester.tap(find.text('Motion engine'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('motion-sample')), findsOneWidget);
  });
}
```

- [ ] **Step 7: Run them to verify they fail**

Run: `flutter test --no-pub test/catalog/story_pages_test.dart`
Expected: FAIL to compile: `story_pages.dart` does not exist.

- [ ] **Step 8: Write the showcases, the section titles and the pages**

Add to `lib/catalog/catalog_registry.dart` (keep the enum unchanged; add the import at the top):

```dart
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';

/// The localized title of [section].
String catalogSectionTitle(AppLocalizations l, CatalogSection section) =>
    switch (section) {
      CatalogSection.actions => l.catalogActions,
      CatalogSection.inputs => l.catalogInputs,
      CatalogSection.selection => l.catalogSelection,
      CatalogSection.surfaces => l.catalogSurfaces,
      CatalogSection.navigation => l.catalogNavigation,
      CatalogSection.overlays => l.catalogOverlays,
      CatalogSection.feedback => l.catalogFeedback,
      CatalogSection.lists => l.catalogLists,
      CatalogSection.motion => l.catalogMotion,
      CatalogSection.api => l.catalogApi,
    };
```

Create `lib/catalog/catalog_showcases.dart`:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/api_scenario_example.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/motion_example.dart';

/// A catalog page that shows a flow rather than one widget's states.
class CatalogShowcase {
  const CatalogShowcase({
    required this.family,
    required this.name,
    required this.builder,
  });

  final CatalogSection family;
  final String name;
  final WidgetBuilder builder;
}

/// Listed on their family's page after its stories.
final List<CatalogShowcase> catalogShowcases = [
  CatalogShowcase(
    family: CatalogSection.motion,
    name: 'Motion engine',
    builder: (_) => const MotionExample(),
  ),
  CatalogShowcase(
    family: CatalogSection.api,
    name: 'API scenarios',
    builder: (_) => const ApiScenarioExample(),
  ),
];
```

Create `lib/catalog/story_pages.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_examples.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/catalog_showcases.dart';
import 'package:flutter_bedrock/catalog/stories/story_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_bedrock/shared/widgets/lists/app_list_view.dart';

void _open(BuildContext context, Widget page) => Navigator.push<void>(
  context,
  MaterialPageRoute(builder: (_) => page),
);

/// One family: its stories sorted by widget name, then its showcases.
class CatalogFamilyPage extends StatelessWidget {
  const CatalogFamilyPage({
    required this.section,
    required this.title,
    this.stories,
    super.key,
  });

  final CatalogSection section;
  final String title;

  /// Defaults to [catalogStories]; tests pass their own.
  final List<WidgetStory>? stories;

  @override
  Widget build(BuildContext context) {
    final family = [
      for (final story in stories ?? catalogStories)
        if (story.family == section) story,
    ]..sort((a, b) => a.name.compareTo(b.name));
    return AppScaffold(
      title: title,
      padding: EdgeInsets.zero,
      body: AppListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          for (final story in family)
            AppListTile(
              title: story.name,
              subtitle: story.note,
              onTap: () => _open(context, StoryPage(story: story)),
            ),
          for (final showcase in catalogShowcases)
            if (showcase.family == section)
              AppListTile(
                title: showcase.name,
                onTap: () => _open(context, ShowcasePage(showcase: showcase)),
              ),
          // Temporary: removed in Task 7, once every example is a story.
          AppListTile(
            title: 'Legacy examples',
            onTap: () => _open(
              context,
              CatalogExamples(section: section, title: title),
            ),
          ),
        ],
      ),
    );
  }
}

/// Every state of one story, top to bottom.
class StoryPage extends StatelessWidget {
  const StoryPage({required this.story, super.key});

  final WidgetStory story;

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: story.name,
    padding: EdgeInsets.zero,
    body: AppListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (story.note case final note?)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Text(note),
          ),
        for (final state in story.states) StoryStatePreview(state: state),
      ],
    ),
  );
}

/// One state: its name, then the state inside a card. The smoke test pumps
/// this same frame.
class StoryStatePreview extends StatelessWidget {
  const StoryStatePreview({required this.state, super.key});

  final StoryState state;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(state.name, style: context.appText.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        AppCard(child: Builder(builder: state.builder)),
      ],
    ),
  );
}

/// A showcase on its own page.
class ShowcasePage extends StatelessWidget {
  const ShowcasePage({required this.showcase, super.key});

  final CatalogShowcase showcase;

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: showcase.name,
    padding: EdgeInsets.zero,
    body: AppListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [Builder(builder: showcase.builder)],
    ),
  );
}
```

If `AppListTile.subtitle` is not nullable, pass `subtitle` only when `story.note` is non-null. If `context.appText` lives in another extension file, import that one.

In `lib/catalog/catalog_app.dart`, delete the `titles` list and make each family tile open the family page:

```dart
for (final section in CatalogSection.values)
  AppListTile(
    title: catalogSectionTitle(l, section),
    onTap: () => Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => CatalogFamilyPage(
          section: section,
          title: catalogSectionTitle(l, section),
        ),
      ),
    ),
  ),
```

Replace the `catalog_examples.dart` import there with `story_pages.dart`.

- [ ] **Step 9: Run the catalog tests**

Run: `flutter test --no-pub test/catalog`
Expected: PASS. `catalog_test.dart`'s first test still taps "Actions"; it now lands on the family page. If it fails because it expects a `FilledButton` on that page, change it to tap "Legacy examples" after "Actions" (it is rewritten in Task 7).

- [ ] **Step 10: Checks and commit**

Run: `dart format lib test tool`, `flutter analyze --fatal-infos --fatal-warnings`, `dart run tool/check_architecture.dart`, `dart run tool/check_design_tokens.dart`, `flutter test --no-pub test/catalog test/tool/generator_anchors_test.dart`.

```bash
git checkout -- lib/l10n/generated 2>/dev/null || true
git add lib/catalog test/catalog tool/generator/wiring.dart
git commit -m "feat: add the catalog story model, registry and story pages" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Smoke harness and the actions family

**Files:**
- Create: `test/catalog/story_harness.dart`, `test/catalog/story_smoke_test.dart`, `lib/catalog/stories/actions/app_button_story.dart`, `lib/catalog/stories/actions/app_icon_button_story.dart`, `lib/catalog/stories/actions/app_floating_action_button_story.dart`
- Modify: `lib/catalog/stories/story_registry.dart`

**Interfaces:**
- Consumes: `WidgetStory`, `StoryState`, `storyColumn`, `StoryStatePreview`, `catalogStories` (Task 1).
- Produces:
  - `Future<void> pumpStoryState(WidgetTester tester, StoryState state, {Brightness brightness = Brightness.light, double textScale = 1})`
  - `const List<(Brightness, double)> storyVariants = [(Brightness.light, 1), (Brightness.dark, 1), (Brightness.light, 2)]`
  - Stories `appButtonStory`, `appIconButtonStory`, `appFloatingActionButtonStory`. `AppIconButton` has a state named exactly `Variants` (Task 8 makes it golden).

- [ ] **Step 1: Write the harness and the smoke test**

Create `test/catalog/story_harness.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/catalog/story_pages.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// The three looks every story state must build in: light, dark, and light
/// at text scale 2.
const List<(Brightness, double)> storyVariants = [
  (Brightness.light, 1),
  (Brightness.dark, 1),
  (Brightness.light, 2),
];

/// Pumps [state] in the story page's frame on a 390x844 phone. Pumps fixed
/// durations: spinners and skeletons never settle.
Future<void> pumpStoryState(
  WidgetTester tester,
  StoryState state, {
  Brightness brightness = Brightness.light,
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.forBrightness(brightness),
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [StoryStatePreview(state: state)],
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}
```

Create `test/catalog/story_smoke_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/stories/story_registry.dart';
import 'package:flutter_test/flutter_test.dart';

import 'story_harness.dart';

void main() {
  test('the catalog has stories', () {
    expect(catalogStories, isNotEmpty);
  });

  for (final story in catalogStories) {
    group(story.name, () {
      for (final state in story.states) {
        testWidgets(state.name, (tester) async {
          for (final (brightness, scale) in storyVariants) {
            await pumpStoryState(
              tester,
              state,
              brightness: brightness,
              textScale: scale,
            );
            expect(
              tester.takeException(),
              isNull,
              reason: '${story.name} / ${state.name} '
                  '(${brightness.name}, text x$scale)',
            );
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(const Duration(seconds: 1));
          }
        });
      }
    });
  }
}
```

- [ ] **Step 2: Run it to verify it fails**

Run: `flutter test --no-pub test/catalog/story_smoke_test.dart`
Expected: FAIL: `the catalog has stories` (the registry is empty).

- [ ] **Step 3: Write the three action stories**

Create `lib/catalog/stories/actions/app_button_story.dart`. This is the reference shape for every story file:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/story.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';

final appButtonStory = WidgetStory(
  type: AppButton,
  family: CatalogSection.actions,
  states: [
    StoryState(
      'Variants',
      (context) => storyColumn([
        for (final variant in AppButtonVariant.values)
          AppButton(label: variant.name, variant: variant, onPressed: () {}),
      ]),
    ),
    StoryState(
      'Sizes',
      (context) => storyColumn([
        for (final size in AppSize.values)
          AppButton(label: size.name, size: size, onPressed: () {}),
      ]),
    ),
    StoryState(
      'Disabled',
      (context) => storyColumn([
        for (final variant in AppButtonVariant.values)
          AppButton(label: variant.name, variant: variant, onPressed: null),
      ]),
    ),
    StoryState(
      'Loading',
      (context) => AppButton(
        label: AppLocalizations.of(context).catalogLoading,
        isLoading: true,
        onPressed: () {},
      ),
    ),
  ],
);
```

Import `AppSize` from wherever `catalog_examples.dart` gets it.

Create `lib/catalog/stories/actions/app_icon_button_story.dart` (`appIconButtonStory`, family `actions`). Read `lib/shared/widgets/app_icon_button/app_icon_button.dart` for the API. States, each a `Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [...])`:
- `Variants`: one `AppIconButton(icon: AppIcons.add, variant: v, onPressed: () {})` per `AppButtonVariant`.
- `Tones`: one per `AppTone`, `variant: AppButtonVariant.tonal`, icon `AppIcons.info`.
- `Sizes`: one per `AppSize`.
- `Disabled`: one per `AppButtonVariant` with `onPressed: null`.

Create `lib/catalog/stories/actions/app_floating_action_button_story.dart` (`appFloatingActionButtonStory`, family `actions`). This is today's `catalog_examples.dart:126-130`. States:
- `Default`: `onPressed: () {}`, `tooltip: l.catalogSample`, child `AppIcon(AppIcons.add)`.
- `Disabled`: the same with `onPressed: null`.

Wrap each in `Align(alignment: AlignmentDirectional.centerStart, child: ...)` so the button keeps its size.

Register all three in `lib/catalog/stories/story_registry.dart`, imports first and entries above the anchor:

```dart
final List<WidgetStory> catalogStories = [
  appButtonStory,
  appFloatingActionButtonStory,
  appIconButtonStory,
  // bedrock:anchor catalog-stories
];
```

**Interactive state pattern.** Later tasks use this; nothing here needs it:

```dart
StoryState('Interactive', (context) {
  var checked = true;
  return StatefulBuilder(
    builder: (context, setState) => AppCheckbox(
      label: AppLocalizations.of(context).catalogSample,
      value: checked,
      onChanged: (value) => setState(() => checked = value),
    ),
  );
}),
```

- [ ] **Step 4: Run the smoke test**

Run: `flutter test --no-pub test/catalog`
Expected: PASS. The smoke test has 1 + 10 tests: AppButton 4, AppIconButton 4, AppFloatingActionButton 2. If a state overflows at text scale 2, fix the state's layout (a `Wrap` instead of a `Row`) rather than the widget, unless the widget itself overflows. In that case stop and report it.

- [ ] **Step 5: Checks and commit**

Run: `dart format lib test tool`, `flutter analyze --fatal-infos --fatal-warnings`, `dart run tool/check_design_tokens.dart`, `flutter test --no-pub test/catalog`.

```bash
git checkout -- lib/l10n/generated 2>/dev/null || true
git add lib/catalog test/catalog
git commit -m "feat: add the story smoke test and the actions stories" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Tasks 3-6: Migrate the remaining families

Each of these tasks follows the same steps, with that task's table:

1. Read the widget's file for its API, and the cited `catalog_examples.dart` lines for today's demo.
2. Write one story file per row, at `lib/catalog/stories/<family>/<snake_widget>_story.dart`. Each exports `final <camelWidget>Story = WidgetStory(...)` in the Task 2 shape. Use exactly the listed state names, the listed `covers` and `note`, and the Task 2 interactive pattern where a state says "interactive".
3. Register every new story in `story_registry.dart`: import it, and put the entries above the anchor, sorted by variable name.
4. Run `flutter test --no-pub test/catalog`. Expected: PASS, and the smoke test lists every new state.
5. Run `dart format lib test tool`, `flutter analyze --fatal-infos --fatal-warnings`, `dart run tool/check_design_tokens.dart` and `dart run tool/check_architecture.dart`, then commit with the message given.

Keep the legacy `catalog_examples.dart` untouched until Task 7. `l` stands for `AppLocalizations.of(context)` and "sample" for `l.catalogSample`.

### Task 3: Inputs and selection

**Files:** create the files in the tables under `lib/catalog/stories/inputs/` and `lib/catalog/stories/selection/`; modify `lib/catalog/stories/story_registry.dart`.

**Interfaces:** Consumes Task 1 and Task 2. Produces the stories below. `AppFieldLabel` has a state named exactly `States` (golden in Task 8).

Inputs (family `inputs`; source `catalog_examples.dart:132-207`):

| Widget | States |
| --- | --- |
| AppTextField | `Default` (label `l.itemsName`, isRequired); `Password` (obscureText, `l.loginPassword`); `Number` (TextInputType.number, label sample); `Error` (label `l.itemsName`, errorText `l.itemsNameInvalid`); `Disabled` (enabled false, `l.itemsName`) |
| AppTextArea | `Default` (label `l.itemsDescription`); `Disabled` |
| AppFieldLabel | `States`: a `storyColumn` of four labels with text `l.itemsName`: plain, `isRequired: true`, `focused: true`, `hasError: true` |
| AppSearchBar | `Default` (hintText `l.itemsSearch`, onChanged no-op) |
| AppAutocomplete | `Default` (as lines 152-159; the `'Alpha', 'Beta', 'Gamma'` options stay literal sample data); `Disabled` |
| AppDropdownField | `Default` (as lines 160-166); `Disabled` |
| AppDatePicker | note: `'Also shows showAppDateRangePicker, which has no widget of its own.'`. `Empty` (interactive, value starts null); `Disabled`; `Range picker` (interactive: an `AppButton` labeled `l.catalogRange` opening `showAppDateRangePicker` as lines 185-200, storing the picked range in the builder's state, with `if (!context.mounted) return;` before `setState`) |
| AppTimePicker | `Empty` (interactive); `Disabled` |
| AppDateTimePicker | `Empty` (interactive); `Disabled` |
| AppCalendar | `Default` (interactive, starting at `DateTime(2026, 1, 15)`, firstDate `DateTime(2000)`, lastDate `DateTime(2100)`) |

Selection (family `selection`; source `catalog_examples.dart:208-268`):

| Widget | States |
| --- | --- |
| AppCheckbox | `Checked` (interactive, starts true); `Unchecked` (interactive, starts false); `Disabled` (onChanged null) |
| AppSwitch | `On` (interactive); `Off` (interactive); `Disabled` |
| AppRadioGroup | `Default` (interactive, options `l.itemsActive` / `l.itemsArchived`); `Disabled` |
| AppSlider, covers `[AppRangeSlider]` | `Slider` (interactive, 0.5); `Range slider` (interactive `AppRangeSlider`, 0.2-0.8); `Disabled` (a `storyColumn` of both with `onChanged: null`) |
| AppSegmentedButton | `Default` (interactive, as lines 236-245); `Disabled` |
| AppChoiceChips | `Default` (interactive, as lines 246-253) |
| AppChip | `Tones` (a `Wrap` of `AppChip(label: tone.name, tone: tone)` per `AppTone`) |
| AppFilterChip | `Selected` (interactive, starts true); `Disabled` |

Commit: `feat: add the inputs and selection stories`

### Task 4: Surfaces and navigation

**Files:** create the files in the tables under `lib/catalog/stories/surfaces/` and `lib/catalog/stories/navigation/`; modify `story_registry.dart`.

**Interfaces:** Consumes Tasks 1-2. Produces the stories below. `AppIconWithContainer` has a state named exactly `Shapes` and `AppAppBar` one named exactly `With subtitle` (goldens in Task 8).

Surfaces (family `surfaces`; source `catalog_examples.dart:269-283`):

| Widget | States |
| --- | --- |
| AppCard, covers `[AppCardLeading]` | `Variants` (per `AppCardVariant`, child `AppListTile(title: sample, subtitle: l.itemsDescription)`); `With leading` (a card using `AppCardLeading` as `app_card.dart` documents it); `Tappable` (`onTap: () {}`) |
| AppDivider | `Default` |
| AppAvatar | `Default` (name sample) |
| AppBadge | `Count` (`AppBadge.count(3, child: const AppIcon(AppIcons.chat))`) |
| AppExpansionTile | `Collapsed` (title sample, children `[AppListTile(title: l.itemsDescription)]`) |
| AppIcon | `Default` (a `Wrap` of `AppIcon` for `AppIcons.home`, `settings`, `info`, `add`, `chat`) |
| AppIconWithContainer | `Shapes` (a `Wrap`, one per `AppIconShape` value, icon `const AppIcon(AppIcons.home)`); `Sizes` (one per `AppSize`) |

Navigation (family `navigation`; source `catalog_examples.dart:284-319`). Destinations are `AppNavigationDestination(icon: const AppIcon(AppIcons.home), label: l.itemsTitle)` and the same with `AppIcons.settings` / `l.settingsTitle`:

| Widget | States |
| --- | --- |
| AppNavigationBar | `Default` (interactive selected index) |
| AppNavigationRail | `Default` (interactive, in `SizedBox(height: 180)` with a token-ok comment) |
| AppNavigationDrawer | `Default` (interactive, `SizedBox(height: 240)`) |
| AppTabs | `Default` (`SizedBox(height: 160)`, tabs as lines 303-308) |
| AppAppBar | All states pass `automaticallyImplyLeading: false`. `Title` (title sample); `With subtitle` (title sample, subtitle `l.itemsDescription`); `With actions` (title sample plus one action using the type `app_app_bar.dart` declares, icon `AppIcons.settings`) |
| AppBottomNavigationBar | `Default` (interactive, two `AppBottomNavItem`s: home/`l.itemsTitle`, settings/`l.settingsTitle`); `With badge` (the first item has `badgeCount: 3`) |
| AppScaffold, covers `[AppSearchAppBarBottom]` | `Default` (`SizedBox(height: 320)`, `AppScaffold(title: sample, body: Text(l.itemsDescription))`); `With search` (the same plus `appBarBottom: AppSearchAppBarBottom(child: AppSearchBar(hintText: l.itemsSearch, onChanged: (_) {}))`) |

Commit: `feat: add the surfaces and navigation stories`

### Task 5: Overlays and feedback

**Files:** create the files in the tables under `lib/catalog/stories/overlays/` and `lib/catalog/stories/feedback/`; modify `story_registry.dart`.

**Interfaces:** Consumes Tasks 1-2. Produces the stories below. `AppConfirmDialog` has a state named exactly `Destructive` (golden in Task 8).

Overlays (family `overlays`; source `catalog_examples.dart:320-357`). A dialog shown in place renders inside the card. If it needs bounded height, wrap it in a `SizedBox` with a token-ok comment.

| Widget | States |
| --- | --- |
| AppCustomDialog, covers `[AppDialogLayout]` | note: `'Also opens showAppBottomSheet, which has no widget of its own.'`. `Inline` (`AppCustomDialog(title: sample, content: Text(l.itemsDescription), confirmLabel: l.itemsCancel, onConfirm: () {})`); `Opened` (an `AppButton` labeled `l.catalogDialog` doing lines 322-333); `Bottom sheet` (an `AppButton` labeled `l.catalogSheet` doing lines 334-341) |
| AppConfirmDialog | note: `'Usually opened with showAppConfirmDialog.'`. `Default` (title sample, message `l.itemsDescription`); `Destructive` (the same with `destructive: true`); `Opened` (an `AppButton` labeled `l.catalogDialog` calling `showAppConfirmDialog` with the same text) |
| AppMenu | `Default` (as lines 342-352, `onPressed: () {}`) |
| AppTooltip | `Default` (as lines 353-356) |
| AppModalBlur | `Default`: a `SizedBox(height: 160)` holding a `Stack(fit: StackFit.expand)`. Behind: a `Wrap` of `AppChip(label: tone.name, tone: tone)` for every `AppTone`. In front: `AppModalBlur(child: Center(child: Text(sample)))` |

Feedback (family `feedback`; source `catalog_examples.dart:358-393`):

| Widget | States |
| --- | --- |
| AppProgressIndicator | `Indeterminate`; `Value` (`value: 0.5`) |
| AppLoadingIndicator | `Default` |
| AppBanner | note: `'Also shows showAppSnackBar, which has no widget of its own.'`. `Default` (as lines 367-376); `Snack bar` (an `AppButton` labeled `l.catalogSnackbar` calling `showAppSnackBar(context, message: sample)`) |
| AppEmptyState, covers `[AppStateView]` | `Default` (title `l.itemsEmpty`) |
| AppErrorView | `Default` (message `l.itemsError`) |
| AppBuildErrorView | `Full` (`SizedBox(height: 260)`); `Compact` (`SizedBox(height: 56)`), as lines 379-382 |
| AppOfflineBanner, covers `[OnlineStatusScope]` | `Offline` (`OnlineStatusScope(isOnline: false, child: AppOfflineBanner())`) |
| AppSavedDataBanner | `Refresh failed` (as lines 384-388) |
| AppListSkeleton, covers `[AppSkeletonizerScope]` | `Default` (`AppSkeletonizerScope(child: AppListSkeleton(itemCount: 3))`); `Skeleton tile` (`AppSkeletonizerScope(child: Skeletonizer(child: AppListTile(title: sample, subtitle: l.itemsDescription)))`, as lines 389-392 with the skeleton on) |

Commit: `feat: add the overlays and feedback stories`

### Task 6: Lists and motion

**Files:** create the files in the tables under `lib/catalog/stories/lists/` and `lib/catalog/stories/motion/`; modify `story_registry.dart`.

**Interfaces:** Consumes Tasks 1-2. Produces the stories below.

Lists (family `lists`; source `catalog_examples.dart:394-417` and `440-455`):

| Widget | States |
| --- | --- |
| AppListTile | `Default` (title sample, subtitle `l.itemsDescription`); `With avatar` (three tiles as lines 396-401); `Tappable` (`onTap: () {}`) |
| AppTable | `Default` (as lines 402-412) |
| AppPaginatedTable | `Default`: a private `StatefulWidget` in the story file. It owns a `DataTableSource` copied from `_CatalogRows` (lines 440-455; label = sample), disposes it in `dispose`, and builds `AppPaginatedTable(columns: [DataColumn(label: Text(l.itemsName))], source: _rows)` |
| AppListView | `Default` (`SizedBox(height: 200)`, `AppListView(children: [...])` of four `AppListTile`s titled `'$sample 1'`..`'$sample 4'`); `Separated` (the same through `AppListView.separated` if it exists; otherwise only `Default`) |
| AppAsyncView | Every state is in a `SizedBox(height: 240)` and uses `AppAsyncView<String>`. `Loading` (`value: const AsyncLoading()`); `Error` (`value: AsyncError(const NetworkException('offline'), StackTrace.empty)`, `onRetry: () {}`); `Empty` (`value: const AsyncData('')`, `isEmpty: (v) => v.isEmpty`, `emptyBuilder: (context) => AppEmptyState(title: l.itemsEmpty)`); `Data` (`value: AsyncData(sample)`, `data: (v) => Text(v)`) |
| AppRefreshableCenter | `Default` (`SizedBox(height: 200)`, `AppRefreshableCenter(onRefresh: () async {}, child: AppEmptyState(title: l.itemsEmpty))`) |

Motion (family `motion`):

| Widget | States |
| --- | --- |
| AppPressable | `Ink` (`AppPressable.ink(onTap: () {}, child: Padding(padding: const EdgeInsets.all(AppSpacing.md), child: Text(sample)))`); `Disabled` (the same with `enabled: false`) |
| AppReveal | `Single` (`AppReveal(child: Text(sample))`); `Staggered` (the list constructor `app_reveal.dart` documents, with three `Text` children `'$sample 1'`..`'$sample 3'`) |
| AppContentTransition | `Toggle` (interactive: an `AppButton` labeled `l.catalogLoading` flips a bool; below it, `AppContentTransition(child: loading ? const AppListSkeleton(itemCount: 1) : AppListTile(title: sample))`, inside `AppSkeletonizerScope`) |

Commit: `feat: add the lists and motion stories`

---

### Task 7: The coverage guard, exemptions and retiring the legacy catalog

**Files:**
- Create: `test/catalog/story_coverage.dart`, `test/catalog/story_coverage_test.dart`, `test/catalog/story_exemptions.dart`
- Modify: `lib/catalog/story_pages.dart` (remove the legacy tile and its import), `test/catalog/catalog_test.dart`, `docs/rules/widgets.md`
- Delete: `lib/catalog/catalog_examples.dart`

**Interfaces:**
- Consumes: `catalogStories`, `storyTypeName` (Task 1); every story from Tasks 2-6.
- Produces:
  - `const Set<String> widgetBases`, `const Set<String> nonWidgetBases`
  - `class SharedWidgetScan { const SharedWidgetScan(this.widgets, this.problems); final Set<String> widgets; final List<String> problems; }`
  - `SharedWidgetScan scanSharedWidgets(Map<String, String> sources)` (path → source)
  - `List<String> storyCoverageProblems({required Set<String> sharedWidgets, required List<({String type, List<String> covers})> stories, required Map<String, String> exemptions})`
  - `final Map<Type, String> storyExemptions`

- [ ] **Step 1: Write the failing unit tests**

Create `test/catalog/story_coverage_test.dart` with only the unit tests for now:

```dart
import 'package:flutter_test/flutter_test.dart';

import 'story_coverage.dart';

void main() {
  group('scanSharedWidgets', () {
    test('finds public widgets, generics, multi-line and inherited ones', () {
      final scan = scanSharedWidgets({
        'a.dart': '''
class AppPlain extends StatelessWidget {}
class AppGeneric<T extends Object> extends StatelessWidget {}
class AppMultiLine
    extends StatefulWidget {}
class AppChild extends AppPlain {}
class _Private extends StatelessWidget {}
class AppTheme {}
class AppData extends AppTheme {}
class LoadingController extends _\$LoadingController {}
class AppStyle extends ThemeExtension<AppStyle> {}
/// class AppInDoc extends StatelessWidget {}
''',
      });
      expect(scan.widgets, {
        'AppPlain',
        'AppGeneric',
        'AppMultiLine',
        'AppChild',
      });
      expect(scan.problems, isEmpty);
    });

    test('an App class with an unknown base is a problem', () {
      final scan = scanSharedWidgets({
        'b.dart': 'class AppFancy extends AnimatedWidget {}\n',
      });
      expect(scan.widgets, isEmpty);
      expect(scan.problems.single, contains('AppFancy extends AnimatedWidget'));
    });
  });

  group('storyCoverageProblems', () {
    List<String> problems({
      Set<String> widgets = const {'AppA', 'AppB', 'AppC'},
      List<({String type, List<String> covers})> stories = const [],
      Map<String, String> exemptions = const {},
    }) => storyCoverageProblems(
      sharedWidgets: widgets,
      stories: stories,
      exemptions: exemptions,
    );

    test('a story, a covers entry and an exemption each cover', () {
      expect(
        problems(
          stories: const [(type: 'AppA', covers: ['AppB'])],
          exemptions: const {'AppC': 'Needs a session.'},
        ),
        isEmpty,
      );
    });

    test('reports every kind of problem', () {
      expect(
        problems(
          stories: const [
            (type: 'AppA', covers: ['AppA']),
            (type: 'AppC', covers: []),
            (type: 'FeatureCard', covers: []),
          ],
          exemptions: const {'AppC': 'Needs a session.', 'AppB': ' '},
        ),
        [
          'AppA is covered more than once.',
          'FeatureCard has a story but is not a widget in lib/shared/widgets; '
              'feature compositions belong in their feature.',
          'AppC is exempt but also has a story; delete the exemption.',
          'AppB is exempt without a reason.',
        ],
      );
    });

    test('an uncovered widget names the fix', () {
      expect(problems(widgets: const {'AppD'}), [
        'AppD has no story. Add lib/catalog/stories/<family>/app_d_story.dart '
            'and register it, list it in a related story\'s covers, or exempt '
            'it in test/catalog/story_exemptions.dart with a reason.',
      ]);
    });
  });
}
```

- [ ] **Step 2: Run them to verify they fail**

Run: `flutter test --no-pub test/catalog/story_coverage_test.dart`
Expected: FAIL to compile: `story_coverage.dart` does not exist.

- [ ] **Step 3: Write the scanner and the rules**

Create `test/catalog/story_coverage.dart`:

```dart
/// Bases that make a class a widget. Extend the set when a shared widget
/// extends another Flutter widget class.
const Set<String> widgetBases = {
  'StatelessWidget',
  'StatefulWidget',
  'ConsumerWidget',
  'ConsumerStatefulWidget',
  'InheritedWidget',
  'InheritedNotifier',
  'InheritedModel',
};

/// Bases known not to be widgets.
const Set<String> nonWidgetBases = {
  'ThemeExtension',
  'DataTableSource',
  'ChangeNotifier',
};

final _declaration = RegExp(
  r'^(?:(?:abstract|base|final|sealed|interface|mixin)\s+)*class\s+'
  r'([A-Za-z_]\w*)\s*(?:<(?:[^<>]|<[^<>]*>)*>)?\s*'
  r'(?:extends\s+([A-Za-z_$][\w$]*))?',
  multiLine: true,
);

class SharedWidgetScan {
  const SharedWidgetScan(this.widgets, this.problems);

  /// Public widget class names.
  final Set<String> widgets;

  /// Public `App*` classes whose base cannot be classified.
  final List<String> problems;
}

/// Finds the public widget classes in [sources] (path → Dart source).
SharedWidgetScan scanSharedWidgets(Map<String, String> sources) {
  final bases = <String, String?>{};
  final paths = <String, String>{};
  for (final MapEntry(key: path, value: source) in sources.entries) {
    for (final match in _declaration.allMatches(source)) {
      bases[match.group(1)!] = match.group(2);
      paths[match.group(1)!] = path;
    }
  }
  final widgets = <String>{};
  var grew = true;
  while (grew) {
    grew = false;
    for (final MapEntry(key: name, value: base) in bases.entries) {
      if (base == null || widgets.contains(name)) continue;
      if (widgetBases.contains(base) || widgets.contains(base)) {
        widgets.add(name);
        grew = true;
      }
    }
  }
  final problems = <String>[
    for (final MapEntry(key: name, value: base) in bases.entries)
      if (name.startsWith('App') &&
          base != null &&
          !widgets.contains(name) &&
          !nonWidgetBases.contains(base) &&
          !bases.containsKey(base) &&
          !base.startsWith('_'))
        '${paths[name]}: $name extends $base, which the story guard cannot '
            'classify. Add $base to widgetBases or nonWidgetBases in '
            'test/catalog/story_coverage.dart.',
  ];
  return SharedWidgetScan(
    {for (final name in widgets) if (!name.startsWith('_')) name},
    problems,
  );
}

String _snake(String pascal) => pascal
    .replaceAllMapped(RegExp('(?<=[a-z0-9])([A-Z])'), (m) => '_${m[1]}')
    .toLowerCase();

/// What is wrong with how [stories] and [exemptions] cover [sharedWidgets].
/// Names are class names without type arguments.
List<String> storyCoverageProblems({
  required Set<String> sharedWidgets,
  required List<({String type, List<String> covers})> stories,
  required Map<String, String> exemptions,
}) {
  final problems = <String>[];
  final counted = <String, int>{};
  for (final story in stories) {
    for (final type in [story.type, ...story.covers]) {
      counted[type] = (counted[type] ?? 0) + 1;
    }
  }
  for (final MapEntry(key: type, value: count) in counted.entries) {
    if (count > 1) problems.add('$type is covered more than once.');
    if (!sharedWidgets.contains(type)) {
      problems.add(
        '$type has a story but is not a widget in lib/shared/widgets; '
        'feature compositions belong in their feature.',
      );
    }
  }
  for (final MapEntry(key: type, value: reason) in exemptions.entries) {
    if (reason.trim().isEmpty) {
      problems.add('$type is exempt without a reason.');
    }
    if (counted.containsKey(type)) {
      problems.add('$type is exempt but also has a story; delete the exemption.');
    }
  }
  for (final widget in sharedWidgets.toList()..sort()) {
    if (counted.containsKey(widget) || exemptions.containsKey(widget)) continue;
    problems.add(
      '$widget has no story. Add lib/catalog/stories/<family>/'
      '${_snake(widget)}_story.dart and register it, list it in a related '
      "story's covers, or exempt it in test/catalog/story_exemptions.dart "
      'with a reason.',
    );
  }
  return problems;
}
```

- [ ] **Step 4: Run the unit tests**

Run: `flutter test --no-pub test/catalog/story_coverage_test.dart`
Expected: PASS (5 tests). Problems come in a fixed order: per covered type (in story order), then per exemption (in map order), then uncovered widgets (sorted). Do not sort them otherwise.

- [ ] **Step 5: Add the exemptions and the real-tree guard**

Create `test/catalog/story_exemptions.dart`:

```dart
import 'package:flutter_bedrock/shared/widgets/app_double_back_to_exit.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/loading_overlay.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_unsaved_changes_guard.dart';
import 'package:flutter_bedrock/shared/widgets/role_gate.dart';

/// Shared widgets with no story, each with the reason. Keys are real types,
/// so renaming a widget breaks compilation instead of leaving a stale entry.
final Map<Type, String> storyExemptions = {
  AppDoubleBackToExit:
      'Behavior only (Android back on a root route); nothing to show alone.',
  AppUnsavedChangesGuard:
      'Behavior only (asks before leaving a dirty form); the Items form uses it.',
  LoadingOverlay:
      'Driven by the app-wide LoadingController; mounted once at the app root.',
  RoleGate:
      'Reads the signed-in session; the catalog runs without auth services.',
};
```

Append to `main()` in `test/catalog/story_coverage_test.dart`, with the imports `dart:io`, `package:flutter_bedrock/catalog/stories/story_registry.dart`, `package:flutter_bedrock/catalog/story.dart` and `story_exemptions.dart`:

```dart
  test('every shared widget has a story', () {
    final sources = {
      for (final file in Directory('lib/shared/widgets')
          .listSync(recursive: true)
          .whereType<File>()
          .where(
            (f) => f.path.endsWith('.dart') && !f.path.endsWith('.g.dart'),
          ))
        file.path.replaceAll(r'\', '/'): file.readAsStringSync(),
    };
    final scan = scanSharedWidgets(sources);
    expect(scan.problems, isEmpty, reason: scan.problems.join('\n'));
    final problems = storyCoverageProblems(
      sharedWidgets: scan.widgets,
      stories: [
        for (final story in catalogStories)
          (type: story.name, covers: story.covers.map(storyTypeName).toList()),
      ],
      exemptions: {
        for (final MapEntry(key: type, value: reason)
            in storyExemptions.entries)
          storyTypeName(type): reason,
      },
    );
    expect(problems, isEmpty, reason: problems.join('\n'));
    expect(scan.widgets, hasLength(greaterThanOrEqualTo(69)));
  });
```

- [ ] **Step 6: Run the guard**

Run: `flutter test --no-pub test/catalog/story_coverage_test.dart`
Expected: PASS. If it lists an uncovered widget, add the story the Tasks 3-6 tables call for. Do not add an exemption beyond the four above without stopping to report it.

- [ ] **Step 7: Retire the legacy catalog**

- Delete `lib/catalog/catalog_examples.dart`.
- In `lib/catalog/story_pages.dart`, delete the "Legacy examples" tile and the `catalog_examples.dart` import.
- Rewrite `test/catalog/catalog_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_app.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('catalog runs without initializing app services', (tester) async {
    await tester.pumpWidget(const CatalogApp());
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('AppButton'));
    await tester.pumpAndSettle();
    expect(find.text('Variants'), findsOneWidget);
    expect(find.byType(FilledButton), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
```

Search for any other reference: `git grep -n "catalog_examples\|CatalogExamples"`. Fix code references. Doc references are Task 10's.

- [ ] **Step 8: Add the rule**

Append to `docs/rules/widgets.md`:

````markdown
## Every shared widget has a story

Each public widget in `lib/shared/widgets` has a story in the catalog (`lib/catalog/stories/`), is listed in a related story's `covers`, or is exempt with a reason. `dart run tool/generate.dart component` writes and registers the story for you.

Incorrect:

```dart
// lib/shared/widgets/app_status_pill/app_status_pill.dart, with no story.
class AppStatusPill extends StatelessWidget { ... }
```

Correct:

```dart
// lib/catalog/stories/surfaces/app_status_pill_story.dart, registered in
// lib/catalog/stories/story_registry.dart.
final appStatusPillStory = WidgetStory(
  type: AppStatusPill,
  family: CatalogSection.surfaces,
  states: [StoryState('Default', (context) => const AppStatusPill())],
);
```

**Enforced by:** `test/catalog/story_coverage_test.dart` (case `every shared widget has a story`)
````

Run: `dart run tool/check_rulebook.dart` and `flutter test --no-pub test/tool/docs_rulebook_test.dart`
Expected: PASS.

- [ ] **Step 9: Full checks and commit**

Run: `dart format lib test tool`, `flutter analyze --fatal-infos --fatal-warnings`, `dart run tool/check_architecture.dart`, `dart run tool/check_design_tokens.dart`, `dart run tool/find_unused_dart.dart`, `flutter test --no-pub`.
Expected: all green, goldens skipped.

```bash
git checkout -- lib/l10n/generated 2>/dev/null || true
git add -A lib/catalog test/catalog docs/rules/widgets.md
git commit -m "feat: require a story for every shared widget and retire the legacy catalog" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: Opt-in story goldens and the orphan guard

**Files:**
- Create: `test/goldens/stories/story_golden_names.dart`, `test/goldens/stories/story_states_golden_test.dart`
- Modify: `test/catalog/story_registry_test.dart`; five story files (set `golden: true`)

**Interfaces:**
- Consumes: `catalogStories`, `WidgetStory`, `StoryState` (Task 1); `pumpGolden`, `goldenSkipReason` (`test/goldens/golden_harness.dart`).
- Produces: `String snakeCase(String text)`, `String storyGoldenFile(WidgetStory story, StoryState state, Brightness brightness)`, `const Size storyGoldenSize = Size(390, 420)`.

- [ ] **Step 1: Write the names helper and the failing orphan test**

Create `test/goldens/stories/story_golden_names.dart`:

```dart
import 'package:flutter/painting.dart';
import 'package:flutter_bedrock/catalog/story.dart';

/// The surface every story golden is pumped on.
const Size storyGoldenSize = Size(390, 420);

/// `AppIconButton` → `app_icon_button`; `With subtitle` → `with_subtitle`.
String snakeCase(String text) => text
    .trim()
    .replaceAllMapped(RegExp('(?<=[a-z0-9])([A-Z])'), (m) => '_${m[1]}')
    .replaceAll(' ', '_')
    .toLowerCase();

/// The golden file name of [state] in [brightness], relative to
/// `test/goldens/stories/goldens/`.
String storyGoldenFile(
  WidgetStory story,
  StoryState state,
  Brightness brightness,
) => '${snakeCase(story.name)}_${snakeCase(state.name)}_${brightness.name}.png';
```

Add to `test/catalog/story_registry_test.dart` (imports `dart:io`, `package:flutter/painting.dart` show `Brightness`, `../goldens/stories/story_golden_names.dart`):

```dart
  test('snakeCase and storyGoldenFile', () {
    expect(snakeCase('AppIconButton'), 'app_icon_button');
    expect(snakeCase('With subtitle'), 'with_subtitle');
    expect(
      storyGoldenFile(
        WidgetStory(
          type: Text,
          family: CatalogSection.actions,
          states: const [StoryState('With icon', _empty)],
        ),
        const StoryState('With icon', _empty),
        Brightness.dark,
      ),
      'text_with_icon_dark.png',
    );
  });

  test('every story golden belongs to a golden state', () {
    final expected = {
      for (final story in catalogStories)
        for (final state in story.states)
          if (state.golden)
            for (final brightness in Brightness.values)
              storyGoldenFile(story, state, brightness),
    };
    final dir = Directory('test/goldens/stories/goldens');
    final actual = {
      if (dir.existsSync())
        for (final file in dir.listSync().whereType<File>())
          if (file.path.endsWith('.png')) file.uri.pathSegments.last,
    };
    final stale = actual.difference(expected);
    expect(
      stale,
      isEmpty,
      reason: 'Delete these from test/goldens/stories/goldens/ (no golden '
          'state uses them): ${stale.join(', ')}',
    );
  });

  test('a few states opt into goldens', () {
    expect(
      catalogStories.expand((s) => s.states).where((s) => s.golden),
      hasLength(5),
    );
  });
```

- [ ] **Step 2: Run to verify the opt-in count fails**

Run: `flutter test --no-pub test/catalog/story_registry_test.dart`
Expected: FAIL only on `a few states opt into goldens` (0, not 5).

- [ ] **Step 3: Opt in five states and write the golden test**

Add `golden: true` to exactly these states: AppIconButton `Variants`, AppIconWithContainer `Shapes`, AppFieldLabel `States`, AppConfirmDialog `Destructive`, AppAppBar `With subtitle`.

Create `test/goldens/stories/story_states_golden_test.dart`:

```dart
@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/stories/story_registry.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden_harness.dart';
import 'story_golden_names.dart';

void main() {
  group('story state goldens', skip: goldenSkipReason, () {
    for (final story in catalogStories) {
      for (final state in story.states.where((s) => s.golden)) {
        for (final brightness in Brightness.values) {
          testWidgets('${story.name} ${state.name} (${brightness.name})', (
            tester,
          ) async {
            await pumpGolden(
              tester,
              Builder(builder: state.builder),
              brightness: brightness,
              size: storyGoldenSize,
            );
            await expectLater(
              find.byType(MaterialApp),
              matchesGoldenFile(
                'goldens/${storyGoldenFile(story, state, brightness)}',
              ),
            );
          });
        }
      }
    }
  });
}
```

- [ ] **Step 4: Run guards and goldens**

Run: `flutter test --no-pub test/catalog test/tool/golden_gate_test.dart test/goldens`
Expected on Windows: PASS. The 10 story goldens are reported skipped, and the guard passes. The PNGs come from Linux CI in Task 11. Until then, Linux `verify` fails on 10 missing story goldens, which is expected.

- [ ] **Step 5: Checks and commit**

Run: `dart format lib test tool`, `flutter analyze --fatal-infos --fatal-warnings`.

```bash
git checkout -- lib/l10n/generated 2>/dev/null || true
git add lib/catalog test/catalog test/goldens/stories
git commit -m "test: add opt-in story goldens and guard against stale ones" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 9: The component generator writes the story and a test

**Files:**
- Create: `tool/templates/component/lib/catalog/stories/__family__/__name___story.dart.tmpl`, `tool/templates/component/test/shared/widgets/__name___test.dart.tmpl`
- Modify: `tool/generator/names.dart:125-132`, `tool/generate.dart` (usage line 13, `generateComponent` 343-362, `main` 382), `test/tool/generate_test.dart` (`fakeProject` 14-28, the component test 359-374)
- Test: `test/tool/generate_test.dart`, `test/tool/generator_helpers_test.dart`

**Interfaces:**
- Consumes: `storyRegistryFile`, `catalogStoriesAnchor`, `insertAtAnchor`, `addImport` (`tool/generator/wiring.dart`); `CatalogSection` (Task 1).
- Produces:
  - `const List<String> catalogFamilies` in `tool/generator/names.dart`, the `CatalogSection` names in declaration order.
  - `Map<String, String> componentPlaceholders({required String package, required String name, String family = 'surfaces'})` with keys `package`, `name`, `Name`, `nameCamel`, `family`. An unknown family throws `FormatException` listing `catalogFamilies`.
  - `({String name, String family}) parseComponentArgs(List<String> args)`: accepts `[name]` or `[name, '--family', family]`, else throws `FormatException(usage)`.
  - `GenerationPlan generateComponent(Directory root, String name, {String family = 'surfaces', Directory? templates})`.

- [ ] **Step 1: Write the failing generator tests**

In `test/tool/generate_test.dart`, add `storyRegistryFile` to the list `fakeProject` copies. Replace the test `component wraps AppCard and edits nothing` with:

```dart
  test('component writes the widget, a registered story and a test', () {
    final plan = generateComponent(
      fakeProject(),
      'bedrock_probe_pill',
      templates: templates,
    );
    expect(plan.created.keys, {
      'lib/shared/widgets/bedrock_probe_pill/bedrock_probe_pill.dart',
      'lib/catalog/stories/surfaces/bedrock_probe_pill_story.dart',
      'test/shared/widgets/bedrock_probe_pill_test.dart',
    });
    expect(
      plan.created['lib/catalog/stories/surfaces/bedrock_probe_pill_story.dart'],
      allOf(
        contains('final bedrockProbePillStory = WidgetStory('),
        contains('type: BedrockProbePill,'),
        contains('family: CatalogSection.surfaces,'),
        contains("'Default',"),
      ),
    );
    expect(
      plan.created['test/shared/widgets/bedrock_probe_pill_test.dart'],
      contains("import '../../support/pump_app.dart';"),
    );
    final registry = plan.modified[storyRegistryFile]!;
    expect(
      registry,
      contains(
        "import 'package:my_app/catalog/stories/surfaces/"
        "bedrock_probe_pill_story.dart';",
      ),
    );
    expect(
      registry.indexOf('bedrockProbePillStory,'),
      lessThan(registry.indexOf(catalogStoriesAnchor)),
    );
    expect(plan.modified.keys, [storyRegistryFile]);
  });

  test('component --family puts the story in that family', () {
    final plan = generateComponent(
      fakeProject(),
      'bedrock_probe_pill',
      family: 'feedback',
      templates: templates,
    );
    expect(
      plan.created['lib/catalog/stories/feedback/bedrock_probe_pill_story.dart'],
      contains('family: CatalogSection.feedback,'),
    );
  });

  test('component refuses an unknown family', () {
    expect(
      () => generateComponent(
        fakeProject(),
        'bedrock_probe_pill',
        family: 'buttons',
        templates: templates,
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('actions, inputs, selection'),
        ),
      ),
    );
  });

  test('component without the anchor writes nothing', () {
    final root = fakeProject();
    editFile(
      root,
      storyRegistryFile,
      (s) => s.replaceAll(catalogStoriesAnchor, ''),
    );
    expectRefusal(
      root,
      () => generateComponent(root, 'bedrock_probe_pill', templates: templates),
    );
  });

  group('parseComponentArgs', () {
    test('name only defaults to surfaces', () {
      expect(parseComponentArgs(['status_pill']), (
        name: 'status_pill',
        family: 'surfaces',
      ));
    });
    test('--family', () {
      expect(parseComponentArgs(['status_pill', '--family', 'lists']), (
        name: 'status_pill',
        family: 'lists',
      ));
    });
    test('anything else is the usage', () {
      expect(
        () => parseComponentArgs(['status_pill', '--cached']),
        throwsFormatException,
      );
    });
  });
```

`expectRefusal` expects `GeneratorException`; `insertAtAnchor` throws one for a missing anchor. Add a test to `test/tool/generator_helpers_test.dart`:

```dart
  test('catalogFamilies matches CatalogSection', () {
    expect(catalogFamilies, [for (final s in CatalogSection.values) s.name]);
  });
```

importing `package:flutter_bedrock/catalog/catalog_registry.dart` and `../../tool/generator/names.dart` (match that file's existing import style).

- [ ] **Step 2: Run them to verify they fail**

Run: `flutter test --no-pub test/tool/generate_test.dart test/tool/generator_helpers_test.dart`
Expected: FAIL to compile: no `family` parameter, no `parseComponentArgs`, no `catalogFamilies`.

- [ ] **Step 3: Implement**

In `tool/generator/names.dart`:

```dart
/// The catalog families, as `CatalogSection` names in declaration order
/// (`test/tool/generator_helpers_test.dart` keeps them in step).
const List<String> catalogFamilies = [
  'actions',
  'inputs',
  'selection',
  'surfaces',
  'navigation',
  'overlays',
  'feedback',
  'lists',
  'motion',
  'api',
];

Map<String, String> componentPlaceholders({
  required String package,
  required String name,
  String family = 'surfaces',
}) {
  validateName(name);
  _rejectClash(name);
  if (!catalogFamilies.contains(family)) {
    throw FormatException(
      'Unknown family "$family". Use one of: ${catalogFamilies.join(', ')}.',
    );
  }
  return {
    'package': package,
    'name': name,
    'Name': pascalCase(name),
    'nameCamel': camelCase(name),
    'family': family,
  };
}
```

In `tool/generate.dart`:
- The usage's component part becomes `component <name> [--family <family>]`.
- Add `parseComponentArgs`:

```dart
/// `component <name> [--family <family>]`.
({String name, String family}) parseComponentArgs(List<String> args) =>
    switch (args) {
      [final name] => (name: name, family: 'surfaces'),
      [final name, '--family', final family] => (name: name, family: family),
      _ => throw const FormatException(usage),
    };
```

- Replace `generateComponent`:

```dart
/// A shared widget wrapping AppCard, its catalog story (registered in
/// [storyRegistryFile]) and a starter widget test.
GenerationPlan generateComponent(
  Directory root,
  String name, {
  String family = 'surfaces',
  Directory? templates,
}) {
  final values = componentPlaceholders(
    package: packageName(root),
    name: name,
    family: family,
  );
  final created = renderTemplates(
    Directory('${_templateRoot(root, templates).path}/component'),
    values,
  );
  checkCreateTargets(root, created.keys);
  final registry = addImport(
    insertAtAnchor(
      _read(root, storyRegistryFile),
      anchor: catalogStoriesAnchor,
      file: storyRegistryFile,
      snippet: '${values['nameCamel']}Story,',
    ),
    "import 'package:${values['package']}/catalog/stories/$family/"
    "${name}_story.dart';",
  );
  return GenerationPlan(
    created: created,
    modified: {storyRegistryFile: registry},
    nextSteps: [
      'Give ${values['Name']} its real API; pass localized content from features.',
      'Fill in its story states in lib/catalog/stories/$family/${name}_story.dart '
          '(docs/component-catalog.md).',
      'Replace the starter test in test/shared/widgets/${name}_test.dart with '
          'behavior tests.',
    ],
  );
}
```

- In `main`: `['component', ...final rest] => () { final parsed = parseComponentArgs(rest); return generateComponent(root, parsed.name, family: parsed.family); }(),`. The existing `FormatException` handler prints the message and exits 64, so an unknown family exits 64 too.

Create `tool/templates/component/lib/catalog/stories/__family__/__name___story.dart.tmpl`:

```dart
import 'package:flutter/material.dart';
import 'package:{{package}}/catalog/catalog_registry.dart';
import 'package:{{package}}/catalog/story.dart';
import 'package:{{package}}/l10n/generated/app_localizations.dart';
import 'package:{{package}}/shared/widgets/{{name}}/{{name}}.dart';

/// Catalog story for [{{Name}}]: one named state per look it can take.
final {{nameCamel}}Story = WidgetStory(
  type: {{Name}},
  family: CatalogSection.{{family}},
  states: [
    StoryState(
      'Default',
      (context) =>
          {{Name}}(child: Text(AppLocalizations.of(context).catalogSample)),
    ),
    // Add one state per look, for example:
    // StoryState('Disabled', (context) => ...),
    // StoryState('Loading', (context) => ...),
    // StoryState('Error', (context) => ...),
    // Pass golden: true to give a state a Linux golden (docs/testing.md).
  ],
);
```

Create `tool/templates/component/test/shared/widgets/__name___test.dart.tmpl`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:{{package}}/shared/widgets/{{name}}/{{name}}.dart';

import '../../support/pump_app.dart';

void main() {
  testWidgets('{{Name}} shows its child', (tester) async {
    await pumpApp(
      tester,
      const Scaffold(body: {{Name}}(child: Text('content'))),
    );
    expect(find.byType({{Name}}), findsOneWidget);
    expect(find.text('content'), findsOneWidget);
  });
}
```

- [ ] **Step 4: Run the generator tests**

Run: `flutter test --no-pub test/tool/generate_test.dart test/tool/generator_helpers_test.dart test/tool/generator_wiring_test.dart test/tool/generator_anchors_test.dart`
Expected: PASS. The two `component ... --cached/--local prints the usage and exits 64` tests still pass.

- [ ] **Step 5: Verify generated code end to end**

Run (takes several minutes): `dart run tool/verify_generators.dart`
Expected: `Generators verified: generated code passes every check.` The copy's `flutter test` now includes `status_pill`'s starter test, its smoke-tested `Default` state, and the coverage guard counting `StatusPill`. If it fails, rerun with `--keep` and read the failing step's output.

- [ ] **Step 6: Checks and commit**

Run: `dart format lib test tool`, `flutter analyze --fatal-infos --fatal-warnings`.

```bash
git checkout -- lib/l10n/generated 2>/dev/null || true
git add tool test/tool
git commit -m "feat: generate a registered story and a starter test with each component" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 10: Docs, CLAUDE.md and the changelog

**Files:**
- Modify: `docs/component-catalog.md`, `docs/generators.md` (section "Component"), `docs/testing.md`, `docs/component-inventory.md`, `CLAUDE.md`, `CHANGELOG.md`, plus any doc that `git grep -n "catalog_examples\|CatalogExamples\|add it to the catalog" -- docs README.md` finds, except `docs/superpowers/**` (dated records stay as they are).

**Interfaces:** Consumes everything above; produces docs only.

- [ ] **Step 1: Rewrite `docs/component-catalog.md`**

Keep the first paragraph (how to run it, the isolated scope). Then cover these sections in plain, short sentences:
- **Families, stories and states:** the family tile → story list → story page flow, and showcases (Motion engine, API scenarios).
- **Adding a story:** file location and naming, the `WidgetStory`/`StoryState` fields, registering in `story_registry.dart` above the anchor, the `StatefulBuilder` pattern, `storyColumn`, literal labels and ARB-key content, and fixed sizes with `token-ok`.
- **`covers` and exemptions:** when to use each, and `test/catalog/story_exemptions.dart`.
- **Tests from stories:** the smoke test (light, dark, 2× text), `golden: true`, and the orphan guard.
- **The guard:** `test/catalog/story_coverage_test.dart` and the rule in `docs/rules/widgets.md`.

Keep the link to the inventory.

- [ ] **Step 2: The other docs**

- `docs/generators.md`, "Component": the three created files, the `--family` option with the valid names and the default, the registry edit, the `catalog-stories` anchor, and the new next steps. Drop "edits no other file".
- `docs/testing.md`: a short section on the story smoke test and story goldens. They are regenerated with the `update-goldens` label like the others and live in `test/goldens/stories/goldens/`.
- `docs/component-inventory.md`: one sentence under the intro saying every component listed has a story in the catalog (`docs/component-catalog.md`).
- `CLAUDE.md`: change the anchor line to: `Never delete or rename the \`// bedrock:anchor\` markers in lib/app/router, lib/app/database/app_database.dart and lib/catalog/stories/story_registry.dart; the generator inserts code above them (docs/generators.md).` Add after the shared-controls line: `Every public widget in lib/shared/widgets needs a catalog story (docs/component-catalog.md); test/catalog/story_coverage_test.dart enforces it.`

- [ ] **Step 3: CHANGELOG**

Get the Kuala Lumpur time with this command (PowerShell): `[System.TimeZoneInfo]::ConvertTimeBySystemTimeZoneId([DateTime]::UtcNow, 'Singapore Standard Time').ToString('yyyy-MM-dd HH:mm')`. Add the entry above `## 2026-12-07 08:55 — Test and CI hardening`:

```markdown
## <YYYY-MM-DD HH:MM> — Component stories

- Added: every shared widget has a catalog story, a list of named states (`lib/catalog/stories/`), shown on the phone as family → story → states. The hand-written `lib/catalog/catalog_examples.dart` is replaced by 58 stories; the motion and API demos stay as showcases.
- Added: `test/catalog/story_coverage_test.dart` fails when a public widget in `lib/shared/widgets` has no story, no `covers` entry and no reasoned exemption.
- Added: every story state is smoke-tested on every OS in light, dark and 2x text; a state can opt into a Linux golden (`golden: true`), and stale story goldens fail a test.
- Changed: `dart run tool/generate.dart component <name> [--family <family>]` also writes the story, registers it above the new `// bedrock:anchor catalog-stories`, and writes a starter widget test.
```

- [ ] **Step 4: Checks and commit**

Run: `dart run tool/check_rulebook.dart`, `flutter test --no-pub test/tool/docs_rulebook_test.dart`, `dart run tool/extract_changelog.dart` (it must parse the new entry; see its usage in `docs/contributing.md`).

```bash
git add docs CLAUDE.md CHANGELOG.md
git commit -m "docs: document component stories, the coverage guard and the generator" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 11: Verification, pull request and golden baseline

**Files:** none, unless verification finds something.

- [ ] **Step 1: Full local verification**

Run, from a clean tree:
- `dart format --output=none --set-exit-if-changed lib test tool`
- `flutter analyze --fatal-infos --fatal-warnings`
- `dart run tool/check_architecture.dart`, `dart run tool/check_design_tokens.dart`, `dart run tool/check_rulebook.dart`, `dart run tool/find_unused_dart.dart`
- `flutter test --no-pub`: all pass, goldens skipped, 0 failures
- `dart run tool/verify_generators.dart`
- `dart run tool/check_commits.dart origin/main HEAD`

- [ ] **Step 2: Catalog on the emulator**

`flutter run --flavor dev -t lib/main_catalog.dart -d emulator-5554`. Open every family, a few story pages, both showcases, then switch dark, `zh`, 2× text and RTL from the root and reopen two stories. Report anything broken (layout, untranslated sample content), with a screenshot from `adb exec-out screencap -p`.

- [ ] **Step 3: Ask the owner**

Report the results and ask to push `feat/component-stories`, open the PR, and add the `update-goldens` label. Stop until the owner answers.

- [ ] **Step 4: Push, PR, baseline** (only after a yes)

- `git push -u origin feat/component-stories`, then `gh pr create --base main` with a body summarizing the spec and ending with the Claude Code attribution line. Expect `verify` and `generators` to fail on the 10 missing story goldens until the baseline lands.
- Add the `update-goldens` label. Download the `updated-goldens` artifact and unpack it over `test/goldens/`. Check `git status`: exactly 10 new PNGs under `test/goldens/stories/goldens/` and no other golden changed.
- Commit with `test: add the Linux baseline for story goldens` and push.
- Check every CI job is green.

- [ ] **Step 5: After the merge (owner's call)**

On `main`, update `docs/superpowers/2026-12-07-production-readiness-roadmap.md`:
- the Status log row for sub-project 8 (Done, PR number, spec and plan links, date),
- the header status line (next: sub-project 3),
- a carry-forward entry for sub-project 8. It tells sub-projects 3-7 that any new shared widget needs a story (generate it, or write one) or the coverage test fails. It also notes that `show*` launchers live as states in the closest story, and that story goldens are opt-in.

Then delete the SDD workspace for this plan.
