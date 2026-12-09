# Localization rules

Each rule shows an Incorrect and a Correct form. Enforced rules name their check; the rest are conventions reviewers watch for. Background: [localization](../localization.md).

## Every string in every ARB

A key added to `app_en.arb` is added to `app_ms.arb` and `app_zh.arb` too; `flutter gen-l10n` silently falls back to English otherwise.

Incorrect:

```json
// app_en.arb has "itemsArchive", app_ms.arb does not
```

Correct:

```json
// app_en.arb, app_ms.arb and app_zh.arb all define "itemsArchive"
```

**Enforced by:** `test/l10n_test.dart` (case `every ARB file has the same message keys as app_en.arb`)

## No unused keys

A key nothing reads is deleted from every ARB, so translators never maintain dead strings.

Incorrect:

```json
"otpTitle": "Verify your phone"
```

Correct:

```json
// removed from app_en.arb, app_ms.arb and app_zh.arb, then flutter gen-l10n
```

**Enforced by:** `test/l10n_test.dart` (case `every app_en.arb key is used in lib/`)

## No hard-coded user-facing text

Widgets read text from `context.l10n`.

Incorrect:

```dart
const Text('Save');
```

Correct:

```dart
Text(context.l10n.itemsSave);
```

**Convention:** checked in review.


## The debug drawer is English-only

The dev/staging debug drawer in `lib/debug/` uses English literals, not ARB keys, and is exempt from the rules above. It is for developers, is compiled out of prod, and never reaches users, like the component catalog's English story labels. Everything else, including the Settings screen, stays localized.

Incorrect:

```dart
// in lib/app/screens/settings_screen.dart
const Text('Clear app data');
```

Correct:

```dart
// in lib/debug/panels/actions_panel.dart
const Text('Clear app data');
```

**Convention:** checked in review.
