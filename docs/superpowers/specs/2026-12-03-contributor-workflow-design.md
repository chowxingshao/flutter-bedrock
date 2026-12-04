# Contributor workflow — design

Sub-project 4 of the [React gap roadmap](../2026-12-01-react-gap-roadmap.md). Approved with the owner on 2026-12-03.

## Goal

Make the repo's rules visible, enforced early and hard to rot:

1. A fresh clone gets git hooks from one documented command, with nothing beyond Flutter/Dart installed.
2. A rulebook (`docs/rules/*.md`) shows each rule with Incorrect/Correct examples and names the check that enforces it; a guard test fails when a named check or case no longer exists.
3. The missing guide pages exist: `contributing.md`, `security.md`, `forms.md`.
4. CI fails when handwritten-code line coverage drops below a floor.
5. Unused ARB keys fail a test.
6. The design-token guard also covers font sizes, icon sizes and animation durations.
7. A small golden suite protects a few shared widgets and stays stable across Windows, macOS and Linux.

## Decisions

| Question | Decision |
| --- | --- |
| Scope | All seven items above, in one PR. |
| Hook mechanism | Committed `.githooks/` scripts that call `dart run tool/hooks.dart <hook>`; `dart run tool/install_hooks.dart` sets `core.hooksPath`. No lefthook/husky (they need Go/npm). |
| pre-commit content | Staged-file `dart format` check, `dart analyze --fatal-infos --fatal-warnings`, the four guard scripts. No tests (CI runs them). Skipped when nothing code-related is staged. |
| commit-msg | Conventional Commits, hook only. CI does not check commit messages. |
| Rulebook guard | Checks references: every rule has Incorrect/Correct blocks and exactly one "Enforced by" or "Convention" line; named paths exist; named case strings appear in the named file; every page is indexed. Snippets are not executed. |
| Coverage | Handwritten code only (generated files excluded). Floor 75 %; measured 78.0 % on 2026-12-03. |
| Goldens | No new dependency. A folder-scoped tolerant comparator (≤ 0.5 % pixel diff), FlutterTest font, fixed size, DPR 1. |
| Token guard extension | Keyed on parameter names (`fontSize`, `iconSize`, `size` inside `AppIcon(`/`Icon(`, `duration`/`reverseDuration`/`transitionDuration`), so timeouts and debounce delays stay legal. |
| Delivery | Feature branch and PR (not a local merge), so Build iOS runs on sub-project 3's native changes for the first time. |

Out of scope: lefthook/husky, a pre-push test hook, CI commit-message linting, executing rulebook snippets, goldens for whole screens, changes to `test/screenshots/screenshot_util.dart`, the undecided `ci/free-runner-disk` and Dependabot branches, and items deferred by sub-projects 1-3.

## 1. Git hooks

### Files

- `.githooks/pre-commit` and `.githooks/commit-msg`: two-line POSIX `sh` scripts, committed with the executable bit (`git update-index --chmod=+x`):

  ```sh
  #!/bin/sh
  exec dart run tool/hooks.dart pre-commit "$@"
  ```

  Git for Windows runs them through its bundled `sh`.
- `tool/hooks.dart`: all hook logic, with pure functions exported for tests.
- `tool/install_hooks.dart`: runs `git config core.hooksPath .githooks`. Idempotent; `--uninstall` unsets it; exits non-zero with a clear message outside a git work tree.
- `tool/doctor.dart`: warns when `core.hooksPath` is not `.githooks`, naming the install command.
- `tool/setup_project.dart`: prints the install command in its closing summary (it does not run git itself).

### pre-commit

1. If `BEDROCK_SKIP_HOOKS=1`, exit 0.
2. List staged paths (`git diff --cached --name-only --diff-filter=ACMR`). If none is code-related, exit 0. Code-related means under `lib/`, `test/`, `tool/`, `packages/`, `android/`, `ios/`, `integration_test/`, or named `pubspec.yaml`, `analysis_options.yaml`, or ending `.arb`. A docs-only commit is therefore instant.
3. `dart format --output=none --set-exit-if-changed` on the staged `.dart` files, excluding generated files (`*.g.dart`, `*.freezed.dart`, `lib/l10n/generated/`, and `packages/bedrock_api` generated sources). Skip this step when no such file is staged.
4. `dart analyze --fatal-infos --fatal-warnings` (not `flutter analyze`, which can trigger a pub get).
5. `dart run tool/check_architecture.dart`, `tool/check_native_config.dart`, `tool/check_design_tokens.dart`, `tool/check_material_icons.dart`.
6. Stop at the first failure and print which step failed and the command that fixes or reproduces it.

Documented limit: the format check reads the working-tree file, so a partially staged file is checked as it is on disk. Bypass: `git commit --no-verify` or `BEDROCK_SKIP_HOOKS=1`.

### commit-msg

Reads the message file, ignores `#` comment lines, and validates the first non-empty line:

- Accept `type(scope)!: summary`, where `type` is one of `feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert`, the scope (lowercase letters, digits, `-`, `_`, `/`, `.`) and `!` are optional, and the summary is non-empty.
- Accept git-generated messages: `Merge …`, `Revert "…"`, `fixup! …`, `squash! …`, `amend! …`.
- On rejection, print the expected format and an example.

### Tests (`test/tool/hooks_test.dart`)

- Commit-message validator: valid forms (with and without scope, with `!`), invalid forms (missing type, unknown type, empty summary, capitalised type), git-generated messages, comment-only lines skipped.
- Staged-path classifier: code vs docs-only; generated files are excluded from the format list.
- `install_hooks`: in a temporary `git init` directory, install sets `core.hooksPath` to `.githooks`, `--uninstall` removes it, and running outside a work tree fails.

## 2. Rulebook, guard and guide pages

### Rule pages (`docs/rules/`)

Each rule is a `##` heading, a one-line reason, then:

````md
Incorrect:

```dart
...
```

Correct:

```dart
...
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `a numeric SizedBox gap`)
````

or `**Convention:** checked in review.` instead of the "Enforced by" line. A page may have a short intro before its first rule.

| Page | Rules |
| --- | --- |
| `styling.md` | Spacing and radius from `AppSpacing`/`AppRadius`; semantic colours, no raw `Color`/`Colors.*`; font sizes from `AppTextStyles`/`textTheme`; icon sizes from `AppIconSize`; animation durations from `AppDuration`; `// token-ok: <reason>` as the only escape hatch. |
| `widgets.md` | Screens use `AppScaffold`; buttons are `AppButton`/`AppIconButton`; shared controls (`AppCard`, `AppListTile`, `AppTextField`, `AppFloatingActionButton`, loading indicators) instead of raw Material ones; loading states render the real widget under `Skeletonizer`; extend the shared widget instead of bypassing it. |
| `icons.md` | `AppIcon` with `AppIcons`/`AppImages`; no raw `HugeIcons.*`, no Material `Icon`/`Icons.*`. |
| `forms.md` | `AppTextField` and the shared form controls; validators return localized messages; `AppUnsavedChangesGuard(dirty:, busy:)` on editable forms; submit disabled while busy. |
| `architecture.md` | Feature-first imports (core never imports features/demo/catalog; no cross-feature `data/`/`domain/` imports); repositories return `Result`; network access only through `BaseApi`/generated clients; Riverpod for state, GetIt only at composition boundaries. |
| `localization.md` | Every user-facing string in all three ARBs; key parity across ARBs; no unused keys; run `flutter gen-l10n`. |

Rules name only checks that exist after this sub-project. A rule with no automated check is marked Convention, never given an aspirational "Enforced by".

### Guard (`test/tool/docs_rulebook_test.dart`)

Runs in the normal `flutter test`, so CI needs no new job. For every `docs/rules/*.md`:

- Split into rules at `## ` headings.
- Each rule contains `Incorrect:` followed by a fenced block and `Correct:` followed by a fenced block.
- Each rule has exactly one `**Enforced by:**` or `**Convention:**` line.
- In an "Enforced by" line, every backticked path resolves to an existing file relative to the repo root, and every `(case \`name\`)` string appears verbatim in the file it follows.
- `docs/README.md` links every rule page.
- `CLAUDE.md` mentions `docs/rules/`.

The guard's own parser gets unit tests with small inline markdown samples: a missing Correct block, two status lines, a missing path, and a missing case each fail.

### Changes to existing docs

- `docs/ui-conventions.md`: the "Design tokens (enforced)" section becomes a link to `rules/styling.md`.
- `.github/pull_request_template.md`: each golden-rule item links its rule page; adds a "hooks installed" note pointing to `contributing.md`.
- `docs/README.md`: indexes the rule pages and the three new guides.
- `CLAUDE.md`: one line pointing to `docs/rules/` and `docs/contributing.md`.
- `docs/testing.md`: goldens, coverage floor.
- `docs/customization.md`: projects that delete the demo may lower the coverage `--min`.

### New guide pages

Written against what the repo actually does; nothing is invented.

- `docs/contributing.md`:
  - branch naming (`feat/`, `fix/`, `chore/`, `docs/`)
  - Conventional Commits
  - `dart run tool/install_hooks.dart`
  - what each hook runs, and how to bypass it
  - the local check list
  - the CHANGELOG rule (Kuala Lumpur time)
  - the PR flow, with a link to `ci-cd.md` for the job table
  - the regeneration commands (`flutter gen-l10n`, build_runner, goldens)
- `docs/security.md`:
  - configuration and secrets via `--dart-define`/env, never committed
  - redaction and the never-log-secrets rule (`Redactor`, `LoggingInterceptor`)
  - where tokens are stored; passwords are never persisted
  - production rejects mocks
  - return-path and deep-link validation (`safeReturnPath`, the route policy)
  - exact dependency pins and Dependabot
  - what the template does not include (certificate pinning, built-in 401 refresh)
  - how to report a vulnerability
- `docs/forms.md`: building a form from shared pieces:
  - the field controls
  - localized validation
  - submit and busy state
  - the dirty guard
  - mapping server errors to fields or a snackbar

  It uses `ItemFormScreen` as the worked example and links `rules/forms.md` for the rules.

## 3. Coverage, ARB keys, token guard, goldens

### Coverage floor

- `tool/check_coverage.dart [--min <percent>] [<lcov path>]` (defaults: no floor, `coverage/lcov.info`).
- Parses `SF:`/`DA:` records and excludes files matching `*.g.dart`, `*.freezed.dart`, `lib/l10n/generated/`.
- Prints `Coverage: 78.0% (3493/4481 lines, generated code excluded)`.
- Appends the same line to `$GITHUB_STEP_SUMMARY` when that variable is set.
- Exits 1 below `--min`; exits 1 with a clear message when the file is missing.
- `ci.yml`: the inline "Coverage summary" shell step becomes `dart run tool/check_coverage.dart --min 75`. It runs as a normal step after Test, so a failed test still fails first.
- Baseline measured 2026-12-03 on `main` at `2b92ad4` with the local SDK: 69.1 % of all lines, 78.0 % of handwritten lines.
- Tests (`test/tool/check_coverage_test.dart`): parsing, exclusions, percentage rounding, below/at/above the floor, missing file, empty file.

### Unused ARB keys

- New case in `test/l10n_test.dart`. For every key in `lib/l10n/app_en.arb` not starting with `@`, some `.dart` file under `lib/` outside `lib/l10n/generated/` must match `\.<key>\b`.
- A `_dynamicKeys` const set (with a comment per entry) allows keys reached indirectly; it is expected to stay empty.
- Keys unused today are deleted from all three ARBs, then `flutter gen-l10n` is run.
- The generator inserts keys together with code that uses them, so generated features stay clean. `verify_generators` on CI confirms this.

### Token guard extension (`tool/check_design_tokens.dart`)

Applies outside `lib/shared/theme`, with the existing scope rules (generated and l10n output skipped) and the existing `// token-ok: <reason>` escape hatch.

| Pattern | Message points to |
| --- | --- |
| `fontSize:` with a numeric literal | `AppTextStyles` / `Theme.of(context).textTheme` |
| `iconSize:` with a numeric literal; `size:` with a numeric literal inside an `AppIcon(` or `Icon(` call | `AppIconSize` (xs 14, sm 18, md 24, lg 32, xl 48, xxl 64) |
| `duration:`, `reverseDuration:` or `transitionDuration:` given a `Duration(...)` literal | `AppDuration` (micro 100, fast 150, normal 250, moderate 400, slow 600) |

- Allowed: token references, timeouts and delays under other parameter names (`idleTimeout`, `debounce`, `baseDelay`, `offlineGrace`, ...), and doc comments.
- The current tree is already clean under all three (checked 2026-12-03), so no code changes are expected.
- `test/tool/design_tokens_test.dart` gains flag and allow cases for each; `rules/styling.md` names those cases.

### Goldens (`test/goldens/`)

- `test/goldens/flutter_test_config.dart`:
  - installs a `LocalFileComparator` subclass that passes when the pixel difference is ≤ 0.5 %
  - beyond that tolerance it fails and writes the usual failure images
  - it is scoped to `test/goldens/`, so no other test changes behaviour
- `test/goldens/golden_harness.dart`:
  - `pumpGolden(tester, widget, {Brightness brightness, Size size})`
  - wraps the widget in `MaterialApp` with `AppTheme.forBrightness`, English localizations and a neutral background
  - uses a fixed surface size, DPR 1 and text scale 1
  - uses the default FlutterTest font, which is identical on every OS
- `test/goldens/shared_widgets_golden_test.dart`, light and dark for each:
  - `AppButton` variants
  - `AppCard`
  - `AppListTile`
  - `AppTextField` with an error message
  - `AppEmptyState`
- Images are stored under `test/goldens/goldens/`.
- Regenerate on any OS with `flutter test --no-pub --update-goldens test/goldens`.
- `ci.yml`: an `actions/upload-artifact` step (`if: failure()`) uploads `test/goldens/failures/`, using the same action version already pinned in the workflow.
- Risk: the first CI run is the proof that 0.5 % covers the local Windows Flutter 3.41 vs CI Linux 3.44.6 difference. If it does not, regenerate from the CI failure artifact; do not silently raise the tolerance.

## 4. Delivery and verification

### Branch and order

Branch `feat/contributor-workflow`. Each step lands green before the next:

1. Token guard extension (test cases first).
2. Unused ARB key test, plus deletion of the unused keys.
3. `check_coverage` and the `ci.yml` swap.
4. Hooks: `tool/hooks.dart`, `.githooks/`, `install_hooks`, doctor and setup hints.
5. Goldens and the CI artifact step.
6. Rule pages and the rulebook guard.
7. Guide pages, `ui-conventions.md` trim, PR template links, `docs/README.md`, `CLAUDE.md`, `testing.md`, `customization.md`.
8. `CHANGELOG.md` entry (Kuala Lumpur time) and the roadmap Status log and carry-forward.

The rule pages come after steps 1-5 because they name the cases those steps create.

### Local verification

- Respect the local toolchain hazard (Flutter 3.41 locally, 3.44.6 on CI):
  - `flutter test --no-pub` only
  - `dart analyze --fatal-infos --fatal-warnings`
  - never `flutter analyze` or `flutter pub get`
  - restore `pubspec.lock` if it changes
- Run the four guards and `check_coverage` against a local lcov.
- Install the hooks in this repo and exercise them for real: a bad commit message is rejected, a mis-formatted staged file is rejected, a docs-only commit skips the checks.
- Do not run `tool/verify_generators.dart` locally. No templates change; CI's generators job covers it.

### CI verification

- Open a PR, which runs Guards, Analyze & test (now with goldens and the coverage gate), Generators, Build Android, **Build iOS** and the Changelog check.
- Build iOS is the first build of sub-project 3's native changes:
  - the `Info.plist` deep-link keys
  - `connectivity_plus` 7.3.1 via Swift packages
  - the pbxproj diff
- If Build iOS fails, diagnose it in this PR. A fix to sub-project 3's native work lands as its own commit with its own CHANGELOG line.
- Report honestly what could not be checked locally: iOS, and the goldens' Linux pass until CI runs.

### Done when

- `dart run tool/install_hooks.dart` on a fresh clone installs working pre-commit and commit-msg hooks, as documented in `contributing.md`.
- The rulebook guard runs in CI and passes; every "Enforced by" names a real check and case.
- CI fails below 75 % handwritten-code coverage, on an unused ARB key, on a magic font size, icon size or animation duration, and on a golden regression beyond 0.5 %.
- `contributing.md`, `security.md` and `forms.md` exist and are indexed.
- The PR is green, including Build iOS.
