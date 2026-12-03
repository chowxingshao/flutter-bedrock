# Forms

How to build a form from the shared pieces. The rules are in [form rules](rules/forms.md). The worked example is `ItemFormScreen` (`lib/features/items/presentation/screens/item_form_screen.dart`).

## Fields

Wrap the fields in a `Form` with a `GlobalKey<FormState>`. Use the controls in `lib/shared/widgets/forms`: `AppTextField`, `AppTextArea`, `AppDropdownField`, `AppCheckbox`, `AppSwitch`, the date and time pickers. Keep each field's value in a `TextEditingController` (or state for non-text fields) and dispose the controllers.

## Validation

Give each field a `validator` that returns a localized message (`context.l10n`) or `null`. On submit, call `_form.currentState!.validate()` and stop when it returns false.

## Saving

1. Set a `_saving` flag. Pass `enabled: !_saving` to the fields and `isLoading: _saving` to the `AppButton`, and ignore a second submit while saving.
2. Call the repository. It returns `Result`, so `switch` on `Success` / `Failure`.
3. On `Success`, invalidate the providers that list or show the record (`ref.invalidate(itemsListProvider)`), then leave with `context.popOrGoHome(true)`.
4. On `Failure`, clear `_saving`. When the error is a `ValidationException`, mark the rejected fields (`errorText:` on each field, cleared in its `onChanged`). Otherwise show a localized message for the error code inline.

## Unsaved changes

Record the initial values, compare them with the current ones in an `_isDirty` getter, and wrap the screen:

    AppUnsavedChangesGuard(dirty: _isDirty, busy: _saving, onDiscard: () => context.popOrGoHome(), child: ...)

Leaving with edits asks first. `context.go()` that replaces the whole stack is not intercepted ([state and navigation](state-and-navigation.md)).

## Testing

Cover invalid input, a server validation failure, the dirty-leave prompt and the saving state. `test/features/items/` has examples (`item_form_test.dart`, `item_form_dirty_test.dart`).
