## What changed

<!-- One or two sentences, from a user's point of view. -->

## Why

<!-- The problem this solves. Link an issue if there is one. -->

## Golden rules

These mirror `CLAUDE.md`. Items marked **(CI)** fail a CI check when broken;
the rest are checked in review.

- [ ] **(CI)** `CHANGELOG.md` has a dated entry for this change
- [ ] Every user-facing string is localized (`.arb` + `context.l10n.x`), and
      `flutter gen-l10n` has been run (**CI** checks key parity across ARBs)
- [ ] **(CI)** Icons go through `AppIcon` + `AppIcons`/`AppImages` (no raw
      `HugeIcons.*`, no Material `Icon`)
- [ ] **(CI)** `flutter analyze` is clean, and codegen was re-run after any
      `@freezed`/`@JsonSerializable`/`@riverpod`/Drift change
- [ ] **(CI)** Shared controls are used where one exists (`AppCard`,
      `AppListTile`, `AppTextField`, `AppFloatingActionButton`, ...); see
      `test/tool/shared_widget_usage_test.dart`
- [ ] Buttons are `AppButton`/`AppIconButton`; screens are `AppScaffold`
- [ ] **(CI)** Theme tokens only: `dart run tool/check_design_tokens.dart` is
      clean (no raw spacing, radius or colours)
- [ ] **(CI)** No cross-feature `data/`/`domain/` imports
- [ ] Loading states render the real widget under `Skeletonizer`, not a
      hand-drawn placeholder
- [ ] `docs/` updated if this changes architecture or conventions

## Native / build changes

- [ ] Not applicable
- [ ] `tool/native_contract.json` updated in this same commit, and
      `dart run tool/check_native_config.dart` passes

## How this was tested

<!-- Commands run, devices/simulators used, what you checked by hand. -->
