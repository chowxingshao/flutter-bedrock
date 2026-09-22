## What changed

<!-- One or two sentences, from a user's point of view. -->

## Why

<!-- The problem this solves. Link an issue if there is one. -->

## Golden rules

These mirror `CLAUDE.md`. CI enforces the ticked-box items, so an unticked one
is a failing check, not a formality.

- [ ] `CHANGELOG.md` has a dated entry for this change
- [ ] Every user-facing string is localized (`.arb` + `context.l10n.x`), and
      `flutter gen-l10n` has been run
- [ ] Icons go through `AppIcon` + `AppIcons`/`AppImages` (no raw
      `HugeIcons.*`, no Material `Icon`)
- [ ] `flutter analyze` is clean, and codegen was re-run after any
      `@freezed`/`@JsonSerializable`/`@riverpod`/Drift change
- [ ] Buttons are `AppButton`/`AppIconButton`; screens are `AppScaffold`; no
      `FloatingActionButton`
- [ ] Theme tokens only — no magic numbers, no hard-coded colors
- [ ] No cross-feature `data/`/`domain/` imports
- [ ] Loading states render the real widget under `Skeletonizer`, not a
      hand-drawn placeholder
- [ ] `docs/` updated if this changes architecture or conventions

## Native / build changes

- [ ] Not applicable
- [ ] `tool/native_contract.json` updated in this same commit, and
      `dart run tool/check_native_config.dart` passes

## How this was tested

<!-- Commands run, devices/simulators used, what you checked by hand. -->
