# Contributing

## Set up once

1. `dart run tool/doctor.dart`: checks that this machine has the pinned Flutter (`.flutter-version`), Dart, JDK and generated files.
2. `dart run tool/install_hooks.dart`: installs the git hooks (below). `--uninstall` removes them.

The hooks assume the pinned toolchain. On an older local Flutter, `dart analyze --fatal-infos` can report infos that CI does not, and `dart format` can disagree with CI. Upgrade to the version in `.flutter-version`.

## Branches and commits

- Branch from `main`: `feat/<name>`, `fix/<name>`, `chore/<name>`, `docs/<name>`.
- Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/): `type(optional-scope)!: summary`, where type is one of `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`, `revert`. Example: `fix(items): keep the search query after a refresh`.

## Git hooks

| Hook | Runs |
| --- | --- |
| `pre-commit` | Only when code is staged (`lib/`, `test/`, `tool/`, `packages/`, `android/`, `ios/`, `integration_test/`, `test_driver/`, `pubspec.yaml`, `analysis_options.yaml`, `l10n.yaml`, `*.arb`; a commit that only deletes such files counts). Runs `dart format --set-exit-if-changed` on the staged Dart files, then `dart analyze --fatal-infos --fatal-warnings`, then `check_architecture`, `check_native_config`, `check_design_tokens`, `check_material_icons`. Docs-only commits skip it. |
| `commit-msg` | Rejects a first line that is not a Conventional Commit. Git's own `Merge …`, `Revert "…"`, `fixup!`, `squash!` and `amend!` messages pass. |

The hooks live in `.githooks/` and run `tool/hooks.dart`; `install_hooks` points `core.hooksPath` at them, so updates arrive with `git pull`. Skip both hooks once with `git commit --no-verify`, or set `BEDROCK_SKIP_HOOKS=1` (this also skips both). CI re-runs the pre-commit checks, so skipping them never lets a violation merge. Commit-message format is checked only by the `commit-msg` hook; CI does not check it. The format check reads the file on disk, so a partially staged file is checked as it is in the working tree.

## Before you open a pull request

- Follow the [rulebook](README.md#rules); each rule names the check that enforces it.
- Run what CI runs: see [Running every CI check locally](ci-cd.md#running-every-ci-check-locally).
- Add a `CHANGELOG.md` entry dated in Kuala Lumpur time (`## YYYY-MM-DD — Title`). CI fails a pull request that does not touch `CHANGELOG.md`.
- After changing ARB files run `flutter gen-l10n`. After changing `@freezed`/`@JsonSerializable`/`@riverpod`/Drift sources run `dart run build_runner build --delete-conflicting-outputs`. Commit the generated output.
- After changing `tool/generate.dart` or `tool/templates/`, run `dart run tool/verify_generators.dart`.
- After an intended visual change to a shared widget, regenerate the goldens: `flutter test --no-pub --update-goldens test/goldens` ([testing](testing.md)).
- Do not push, publish or release without the maintainer's go-ahead.

## Pull requests

Open the pull request against `main` and fill in `.github/pull_request_template.md`. The jobs it runs are described in [CI/CD](ci-cd.md).
