# Icon rules

Each rule shows an Incorrect and a Correct form. Enforced rules name their check; the rest are conventions reviewers watch for.

## Icons go through AppIcon

Every icon renders through `AppIcon` with a semantic `AppIcons.*` name, so the icon set changes in one file.

Incorrect:

```dart
const Icon(Icons.home);
```

Correct:

```dart
const AppIcon(AppIcons.home);
```

**Enforced by:** `tool/check_material_icons.dart` (case `Material's Icon(...) widget`) (case `Material's Icons.* glyphs`)

## No raw HugeIcons glyphs

`HugeIcons.*` constants are referenced only by `AppIcons` itself.

Incorrect:

```dart
AppIcon(AppGlyphData(HugeIcons.strokeRoundedHome01));
```

Correct:

```dart
const AppIcon(AppIcons.home);
```

**Enforced by:** `tool/check_material_icons.dart` (case `raw HugeIcons.* glyphs (use AppIcons.*)`)

## Illustrations through AppImages

Bundled images are named in `AppImages`, never as a literal asset path.

Incorrect:

```dart
Image.asset('assets/images/trash.png');
```

Correct:

```dart
const AppIcon(AppImages.empty, size: AppIconSize.xxl);
```

**Convention:** checked in review.
