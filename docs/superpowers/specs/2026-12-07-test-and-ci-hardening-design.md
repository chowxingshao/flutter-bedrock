# Test and CI hardening — design

Sub-project 2 of the [production-readiness roadmap](../2026-12-07-production-readiness-roadmap.md). Approved with the owner on 2026-12-07.

## Goal

CI catches what today only a person catches: a broken integration flow, a visual regression on a whole screen, and a commit message that is not a Conventional Commit. Locally, a push runs the test suite first, and the Windows test run is green instead of carrying two known golden failures.

## Decisions

| Question | Decision |
| --- | --- |
| When the emulator job runs | Every pull request and every push to `main`. The repository is public (changed by the owner on 2026-12-07), so standard GitHub-hosted runners cost nothing. |
| Emulator | One pinned, recent API level: API 35, `google_apis`, x86_64, unless the implementation finds it does not boot reliably on `ubuntu-latest`; then the nearest level that does, recorded here as an amendment. (Rejected: a matrix with minSdk 24, slower and flakier; matching the local API 37, least proven on hosted runners.) |
| How CI gets an emulator | `reactivecircus/android-emulator-runner`, pinned by commit SHA like every other action in `ci.yml`. (Rejected: a hand-written `sdkmanager`/`avdmanager` script, which owns the flaky boot logic; Firebase Test Lab, which needs a secret and breaks the zero-secrets rule in `ci.yml`.) |
| Goldens across operating systems | Linux only. Every golden test is tagged `golden` and skips off Linux with a stated reason. Linux CI stays the reference. A manual `update-goldens` workflow regenerates them on Linux. No new dependency. (Rejected: `alchemist`, a new dependency with unverified Flutter 3.44.6 support; keeping today's behavior, which would make the local suite fail on every screen golden.) |
| Screen golden scope | 8 screens or states, light and dark, plus text scale 2.0, Malay and Chinese in light: 40 images. |
| Commit lint | A CI job checks every non-merge commit in a pull request with the hook's own checker, strictly: `fixup!`, `squash!` and `amend!` fail too, because merge commits carry them onto `main`. The local hook stays lenient. |
| Pre-push hook | Runs `flutter test --no-pub` (which includes `test/tool/`). Same bypasses as pre-commit. Docs-only pushes skip it. |
| Delivery | Branch `feat/test-ci-hardening`, pull request to `main` after the owner's go-ahead. |

Out of scope: running Build iOS on pushes to `main` (its `if:` exists only to save macOS minutes, which no longer cost anything; worth a separate look); linting the merge commit's own message; changing what the five integration flows test; macOS golden rendering (goldens skip there as well).

## 1. CI shape

### New job `integration`: "Integration flows (Android emulator)"

- Triggers: every `pull_request` and `push` to `main`, like the rest of `ci.yml`. `timeout-minutes: 45`.
- Setup, reused from the `android` job: `./.github/actions/free-disk-space`, JDK 17 (`setup-java`, Temurin, matching `native_contract.json`'s `jdkMajor`), `./.github/actions/setup-flutter` (its own `cache-key-suffix`), the Gradle cache, and the same `GRADLE_OPTS`.
- KVM: the udev rule that gives the runner user access to `/dev/kvm`, as the emulator-runner action documents.
- AVD cache: `actions/cache`, keyed on API level, target and architecture. On a cache miss, a first emulator-runner step boots once with `force-avd-creation: false` and saves a snapshot; the app has never been installed at that point.
- Run: `reactivecircus/android-emulator-runner` with `api-level: 35`, `target: google_apis`, `arch: x86_64`, `profile: pixel_6`, `disable-animations: true`, `-no-snapshot-save` on the test run, and a script that: (Amended during the pull request, 2026-12-07: without a profile the emulator booted a 320 × 640 screen, where the post-save SnackBar covered the row the first flow taps.)
  1. keeps the screen on (`adb shell svc power stayon true`), so a sleeping display cannot stall the run (a caution from earlier local runs);
  2. runs `flutter test integration_test/bedrock_test.dart --flavor dev -d emulator-5554`.
- Because the snapshot predates any install, every run starts with a fresh app and no leftover database (the other local caution); `pm clear` is not needed in CI.
- On failure: upload `adb logcat -d` output as the `integration-logcat` artifact (retention 7 days).

### New job `commits`: "Conventional commits"

- Triggers: `pull_request` only. `actions/checkout` with `fetch-depth: 0`, then `./.github/actions/setup-flutter` (needed for `dart run`).
- Runs `dart run tool/check_commits.dart "$BASE_SHA" "$HEAD_SHA"` with the pull request's base and head SHAs, passed through `env:` as the `changelog` job does.

### Goldens in `verify`

- No new job. Goldens already run in `verify`'s `Test` step on Linux, and the tagged tests keep running there.
- The `golden-failures` upload widens its path to `test/goldens/**/failures/` so screen golden diffs are uploaded too.

### New workflow `.github/workflows/update-goldens.yml`

- Triggers: `workflow_dispatch`, and `pull_request` `labeled` with the label `update-goldens`. (Amended during planning, 2026-12-07: GitHub offers `workflow_dispatch` only for workflows already on the default branch, so dispatch alone could not produce the first baseline on the feature branch; a `pull_request` event runs the workflow file from the pull request.) `permissions: contents: read`; `ubuntu-latest`; checks out the pull request head, or the dispatched ref.
- Runs `./.github/actions/setup-flutter`, the host-SQLite step from `verify`, then `flutter test --no-pub --update-goldens --tags golden`.
- Uploads every `test/goldens/**/goldens/*.png` as the `updated-goldens` artifact (retention 7 days). It never commits or pushes; the developer downloads, reviews and commits.

Unchanged: `android`, `ios`, `guards`, `generators`, `changelog`, and `release.yml`.

## 2. Golden harness and screen goldens

### Linux-only gate

- One definition in `test/goldens/golden_harness.dart`:
  `final String? goldenSkipReason = Platform.isLinux ? null : 'Goldens are compared on Linux CI only; see docs/testing.md';`
- Each golden test file wraps its tests in one `group(..., skip: goldenSkipReason)`. `group`'s `skip` accepts a reason string (`testWidgets`' takes only a bool), so off Linux every golden is reported as skipped with that reason, and `null` runs them.
- Every golden test file carries `@Tags(['golden'])`. A `dart_test.yaml` at the repository root declares the `golden` tag so the runner does not warn about an unknown tag.
- Effect on Windows: `flutter test` reports goldens as skipped, and the suite is green (today: 2 known `AppEmptyState` failures). `--update-goldens` off Linux also skips, so Windows-rendered images cannot be committed by accident.
- `TolerantGoldenComparator`, the 0.5 % tolerance and `test/goldens/flutter_test_config.dart` stay as they are; the config already applies to subfolders of `test/goldens/`.

### Screen harness

- New `pumpScreenGolden` in `test/goldens/golden_harness.dart`, built on `test/support/pump_router.dart`'s `pumpRouter`: the real `App`, router, shell, app bar and bottom navigation, with data from the in-memory mock backend. Empty and error states use a fake `ItemRepository` passed through `pumpRouter`'s `items` parameter.
- Fixed phone surface: 390 × 844 logical pixels, DPR 1, flutter_test's FlutterTest font.
- Parameters: brightness, locale (`en`, `ms`, `zh`) and text scale (1.0 or 2.0). It sets the stored theme and locale preferences the app reads, rather than wrapping the app in a second `MaterialApp`, so the image shows the app's own theming.
- A screen golden fails on any Flutter error during the pump, including `RenderFlex` overflow, so large-text overflow fails even when the pixel difference is under the tolerance.

### Screens

Files in `test/goldens/screens/`, images in `test/goldens/screens/goldens/`, named `<screen>_<variant>.png` (for example `items_list_dark.png`, `items_list_text2x.png`, `items_list_zh.png`).

| Screen / state | How it is reached |
| --- | --- |
| Login | Auth enabled, signed out, the login route. |
| Items list | The mock backend's seeded items. |
| Items empty | A fake repository returning no items. |
| Items load error | A fake repository returning a failure. |
| Item form (new) | The create route. |
| Item form, validation errors | The create route, then submit with empty fields. |
| Item detail | The detail route for a seeded item. |
| Settings | The settings route. |

Each row is captured in light, dark, text scale 2.0 (light), Malay (light) and Chinese (light): 40 images. The FlutterTest font draws every glyph as a box, so the locale variants catch length and overflow, not translation mistakes.

### Smoke test on every OS (added during planning, 2026-12-07)

`test/goldens/screens/screen_cases_test.dart` pumps the same 40 cases without comparing images and is not tagged `golden`, so it runs on Windows too. It checks each case reaches its screen and raises no framework error (overflow included). Without it, nothing would exercise the screen cases locally, since the goldens skip off Linux. The cases live in `test/goldens/screens/screen_cases.dart`, shared by both tests; golden test files are named `*_golden_test.dart`, and a guard test (`test/tool/golden_gate_test.dart`) fails when one lacks the tag or the skip.

### Cleanup

Delete `test/screenshots/screenshot_util.dart`. Nothing imports it, its comments describe another project (a looping dashboard Lottie, a `CLAUDE.md` note about apostrophes that does not exist here), and `pumpScreenGolden` replaces it.

### First baseline

The images must come from Linux. The first set comes from adding the `update-goldens` label to the pull request, reviewing the artifact, and committing it. That run is also the workflow's end-to-end test.

## 3. Hooks and the commit checker

### `pre-push`

- New shim `.githooks/pre-push`: `exec dart run tool/hooks.dart pre-push "$@"`, in the style of the existing two.
- `tool/hooks.dart` gains a `pre-push` command:
  - Reads git's stdin lines: `<local ref> <local sha> <remote ref> <remote sha>`.
  - A deletion (all-zero local SHA) contributes nothing.
  - For an existing remote branch the range is `<remote sha>..<local sha>`. For a new remote branch (all-zero remote SHA) the range starts at `git merge-base <local sha> origin/main`. If that cannot be resolved, the hook runs the tests instead of guessing.
  - When every changed path in every range fails `isCodePath` (the pre-commit definition), the hook exits 0 without running anything.
  - Otherwise it runs `flutter test --no-pub` with the child's stdout and stderr piped through. (Amended during implementation, 2026-12-07: inherited stdio made flutter.bat exit 255 on Windows after the hook had read stdin, so the hook closes the child's stdin and pipes its stdout and stderr through.) On failure it prints the reproduce command and the bypasses (`git push --no-verify`, `BEDROCK_SKIP_HOOKS=1`) and exits 1.
- Parsing stdin, building ranges and deciding whether to run are pure functions with unit tests in `test/tool/`. Only the `git` and `flutter` calls do I/O.
- `tool/install_hooks.dart` keeps using `core.hooksPath`, so the new shim is active for everyone who has installed the hooks, after their next pull. Only its success message changes, to name pre-push.

### `tool/check_commits.dart`

- Usage: `dart run tool/check_commits.dart <base> <head>`.
- Lists the non-merge commits in `<base>..<head>` (`git log --no-merges`, NUL-separated SHA and full message) and checks each with `commitMessageProblem(message, strict: true)`.
- `commitMessageProblem` in `tool/hooks.dart` gains `{bool strict = false}`. Strict mode rejects `fixup! `, `squash! ` and `amend! ` headers; `Merge ` and `Revert "` stay accepted in both modes. The `commit-msg` hook keeps calling it without `strict`.
- Output: each offending short SHA and first line with the reason. When `GITHUB_STEP_SUMMARY` is set, the same list is appended there as Markdown. Exit 1 when anything fails, 0 otherwise, including a range with no non-merge commits. Exit 2 on bad arguments or a git error.
- Tests in `test/tool/`: accepted and rejected headers, strict versus lenient mode, a temporary git repository with a mixed range, and an empty range.

## 4. Docs

- `docs/testing.md`: goldens are Linux-only (the skip, the `golden` tag, why); a screen-golden section (harness, the 40-image matrix, adding a screen); regenerating through the `update-goldens` workflow, with the existing route kept for a single platform-only diff (commit the `*_testImage.png` files from `golden-failures`); "Native smoke tests" notes that CI now runs the flows.
- `docs/contributing.md`: a `pre-push` row in the hooks table; "Commit-message format is checked only by the commit-msg hook; CI does not check it" becomes a statement that CI's `commits` job checks every commit and also rejects `fixup!`/`squash!`/`amend!`, so squash them before review; the goldens bullet points to the workflow.
- `docs/ci-cd.md`: the `integration` and `commits` jobs, the `update-goldens` workflow, and "Running every CI check locally" (the emulator command and `check_commits`).
- `CHANGELOG.md`: an entry dated in Kuala Lumpur time.
- The rulebook (`docs/rules/`) has no commit or golden rule and does not change.
- The roadmap, on finishing: the Status log row, and carry-forward notes, including for sub-project 8 the golden harness and tag it should reuse if stories drive goldens.

## 5. Verification

Locally (Windows):
- `dart format`, `flutter analyze --fatal-infos --fatal-warnings`, `check_architecture`, `check_native_config`, `check_design_tokens`, `check_material_icons`.
- `flutter test --no-pub`: green, with every golden reported as skipped.
- The pre-push hook runs for real when the feature branch is pushed, and is skipped for a docs-only push.

On the pull request:
- `integration` is green on the pinned API level.
- A throwaway commit that breaks one flow (a wrong expected string) turns `integration` red; it is dropped from the branch before merge. A deliberately non-conventional throwaway commit turns `commits` red, and is dropped the same way.
- The screen goldens come from the `update-goldens` run and pass in `verify` on the next push.

Reported as not verifiable here: the CI emulator image cannot be run locally; macOS golden rendering stays unchecked.

## Done when

- CI runs the five integration flows on an Android emulator on every pull request and push to `main`, and a broken flow fails it (shown on the pull request).
- The 40 screen goldens and the existing shared-widget goldens run on Linux CI; `flutter test` on Windows is green with them skipped.
- A non-conventional or `fixup!` commit fails the pull request's `commits` job.
- `pre-push` runs `flutter test`, is installed by `tool/install_hooks.dart`, and skips docs-only pushes.
- The docs and `CHANGELOG.md` describe all of the above.
