# Form rules

Each rule shows an Incorrect and a Correct form. Enforced rules name their check; the rest are conventions reviewers watch for. The how-to is [forms](../forms.md).

## Shared form fields

Inputs use `AppTextField`, `AppTextArea`, `AppDropdownField` and the other controls in `lib/shared/widgets/forms`, which keep labels, validation display and shape consistent.

Incorrect:

```dart
TextFormField(controller: _name, decoration: InputDecoration(labelText: l.itemsName));
```

Correct:

```dart
AppTextField(controller: _name, label: l.itemsName);
```

**Enforced by:** `test/tool/shared_widget_usage_test.dart` (case `'TextFormField': 'AppTextField'`) (case `'TextField': 'AppTextField / AppSearchBar'`)

## Validators return localized messages

Validation messages are ARB strings, never English literals.

Incorrect:

```dart
validator: (value) => value == null || value.isEmpty ? 'Required' : null,
```

Correct:

```dart
validator: (value) => value == null || value.trim().isEmpty ? l.itemsNameInvalid : null,
```

**Convention:** checked in review.

## Guard unsaved edits

Editable forms wrap their screen in `AppUnsavedChangesGuard`, so leaving with unsaved edits asks first.

Incorrect:

```dart
return AppScaffold(title: l.itemsEdit, body: form);
```

Correct:

```dart
return AppUnsavedChangesGuard(
  dirty: _isDirty,
  busy: _saving,
  child: AppScaffold(title: l.itemsEdit, body: form),
);
```

**Convention:** checked in review.

## Disable input while saving

While a save is in flight the fields are disabled and the submit button shows its loading state, so a double tap cannot submit twice.

Incorrect:

```dart
AppButton(label: l.itemsSave, onPressed: _save);
```

Correct:

```dart
AppTextField(controller: _name, label: l.itemsName, enabled: !_saving);
AppButton(label: l.itemsSave, isLoading: _saving, onPressed: _save);
```

**Convention:** checked in review.
