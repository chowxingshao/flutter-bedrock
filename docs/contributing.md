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
| `pre-commit` | Only when code is staged (`lib/`, `test/`, `tool/`, `packages/`, `android/`, `ios/`, `integration_test/`, `test_driver/`, `assets/`, `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `l10n.yaml`, `dart_test.yaml`, `build.yaml`, `*.arb`; a commit that only deletes such files counts). Runs `dart format --set-exit-if-changed` on the staged Dart files, then `dart analyze --fatal-infos --fatal-warnings`, then `check_architecture`, `check_native_config`, `check_design_tokens`, `check_material_icons`. Docs-only commits skip it. |
| `commit-msg` | Rejects a first line that is not a Conventional Commit. Git's own `Merge …`, `Revert "…"`, `fixup!`, `squash!` and `amend!` messages pass. |
| `pre-push` | Only when the pushed commits change code (same paths as `pre-commit`, renames counted as a delete plus an add; a branch deletion or a docs-only push skips it). Runs `flutter test --no-pub` on the working tree as it is, so uncommitted edits affect the result. A new branch is compared from its merge-base with `origin/main`; if that cannot be found, the tests run. |

The hooks live in `.githooks/` and run `tool/hooks.dart`; `install_hooks` points `core.hooksPath` at them, so updates (such as the new `pre-push`) arrive with `git pull`. Skip them once with `git commit --no-verify` or `git push --no-verify`, or set `BEDROCK_SKIP_HOOKS=1`. CI re-runs every check, so skipping a hook never lets a violation merge. CI's `commits` job checks every commit in a pull request and is stricter than the hook: `fixup!`, `squash!` and `amend!` commits fail too, because pull requests merge with a merge commit and every commit lands on `main`. Squash them before review (`git rebase -i --autosquash <base>`). The format check reads the file on disk, so a partially staged file is checked as it is in the working tree.

## Before you open a pull request

- Follow the [rulebook](README.md#rules); each rule names the check that enforces it.
- Run what CI runs: see [Running every CI check locally](ci-cd.md#running-every-ci-check-locally).
- Add a `CHANGELOG.md` entry dated in Kuala Lumpur time (`## YYYY-MM-DD HH:MM — Title`). CI fails a pull request that does not touch `CHANGELOG.md`.
- After changing ARB files run `flutter gen-l10n`. After changing `@freezed`/`@JsonSerializable`/`@riverpod`/Drift sources run `dart run build_runner build --delete-conflicting-outputs`. Commit the generated output.
- After changing `tool/generate.dart` or `tool/templates/`, run `dart run tool/verify_generators.dart`.
- After an intended visual change, regenerate the goldens on Linux: add the `update-goldens` label to the pull request and commit the images from its artifact ([testing](testing.md#goldens)).
- Do not push, publish or release without the maintainer's go-ahead.

## Pull requests

Open the pull request against `main` and fill in `.github/pull_request_template.md`. The jobs it runs are described in [CI/CD](ci-cd.md).
