# Widget rules

Each rule shows an Incorrect and a Correct form. Enforced rules name their check; the rest are conventions reviewers watch for. The shared library is `lib/shared/widgets`; the [component inventory](../component-inventory.md) lists it.

## Shared controls over raw Material

When a shared control exists, screens and the catalog use it, so behaviour, theming and accessibility stay in one place. If it lacks something, extend the shared widget instead of bypassing it.

Incorrect:

```dart
ListTile(title: Text(item.name));
Card(child: content);
```

Correct:

```dart
AppListTile(title: item.name);
AppCard(child: content);
```

**Enforced by:** `test/tool/shared_widget_usage_test.dart` (case `'ListTile': 'AppListTile'`) (case `'Card': 'AppCard'`)

## Shared loading and action widgets

Progress and the primary floating action also go through the shared library.

Incorrect:

```dart
const CircularProgressIndicator();
FloatingActionButton(onPressed: add, child: icon);
```

Correct:

```dart
const AppLoadingIndicator();
AppFloatingActionButton(
  onPressed: add,
  tooltip: l.itemsNew,
  child: const AppIcon(AppIcons.add),
);
```

**Enforced by:** `test/tool/shared_widget_usage_test.dart` (case `'CircularProgressIndicator': 'AppLoadingIndicator / AppProgressIndicator'`) (case `'FloatingActionButton': 'AppFloatingActionButton'`)

## Screens are AppScaffold

`AppScaffold` provides the app bar, back behaviour, safe areas and the offline banner.

Incorrect:

```dart
return Scaffold(appBar: AppBar(title: Text(title)), body: body);
```

Correct:

```dart
return AppScaffold(title: title, body: body);
```

**Convention:** checked in review.

## Buttons are AppButton or AppIconButton

Shared buttons carry the size, tone, loading and touch-target rules.

Incorrect:

```dart
ElevatedButton(onPressed: save, child: Text(l.itemsSave));
```

Correct:

```dart
AppButton(label: l.itemsSave, isLoading: saving, onPressed: save);
```

**Convention:** checked in review.

## Loading states render the real widget

Skeletons wrap the real widget in `Skeletonizer`, so the placeholder can never drift from the layout (see [skeleton loading](../skeleton-loading.md)).

Incorrect:

```dart
if (loading) return Container(height: 72, color: grey);
```

Correct:

```dart
return Skeletonizer(enabled: loading, child: AppListTile(title: item.name));
```

**Convention:** checked in review.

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
