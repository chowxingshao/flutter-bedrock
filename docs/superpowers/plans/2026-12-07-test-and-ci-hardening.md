# Test and CI hardening Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** CI runs the five integration flows on an Android emulator, compares 40 whole-screen goldens on Linux, and rejects non-conventional commits; a pre-push hook runs the test suite; the Windows suite is green with goldens skipped.

**Architecture:** Two new `ci.yml` jobs (`integration`, `commits`) and one new workflow (`update-goldens.yml`). Goldens become Linux-only through one shared skip reason in `test/goldens/golden_harness.dart`. A screen harness reuses `pumpRouter` (real `App` + router + mock backend). `tool/hooks.dart` gains strict commit checking and a `pre-push` command; `tool/check_commits.dart` reuses it in CI.

**Tech Stack:** Flutter 3.44.6 (`.flutter-version`), `flutter_test` goldens, GitHub Actions, `reactivecircus/android-emulator-runner` v2.38.0, Dart CLI tools under `tool/`.

**Spec:** `docs/superpowers/specs/2026-12-07-test-and-ci-hardening-design.md`

## Global Constraints

- Work on branch `feat/test-ci-hardening` in `C:\Users\user\Desktop\JackyProject\Flutter Template\flutter-bedrock`. Do not push, open a PR, add a label or merge without the owner's explicit go-ahead (CLAUDE.md). Task 8 is the only task that touches GitHub, and it starts by asking.
- Every action in a workflow is pinned by full commit SHA with a `# vN` comment, like the existing ones. Reuse these exact pins: `actions/checkout@fbc6f3992d24b796d5a048ff273f7fcc4a7b6c09 # v5`, `actions/setup-java@b6effb05e454b25005698d916606bdc6ffcbf961 # v5`, `actions/cache@0057852bfaa89a56745cba8c7296529d2fc39830 # v4`, `actions/upload-artifact@330a01c490aca151604b8cf639adc76d48f6c5d4 # v5`. New: `reactivecircus/android-emulator-runner@a421e43855164a8197daf9d8d40fe71c6996bb0d # v2.38.0`.
- Every CI job stays green with zero repository secrets (the rule at the top of `ci.yml`).
- No new pub dependency.
- Emulator: API 35, `google_apis`, `x86_64`. If it does not boot reliably on `ubuntu-latest`, use the nearest level that does and record it as a spec amendment.
- Integration command: `flutter test integration_test/bedrock_test.dart --flavor dev -d emulator-5554`.
- Golden skip reason, verbatim: `Goldens are compared on Linux CI only; see docs/testing.md`.
- Screen golden surface: 390 × 844 logical px, DPR 1, FlutterTest font. Variants: `light`, `dark`, `text2x` (light, text scale 2.0), `ms` (light), `zh` (light). 8 screens × 5 = 40 images in `test/goldens/screens/goldens/`, named `<screen>_<variant>.png`.
- Do not raise `goldenTolerance` (0.005) or change `TolerantGoldenComparator`.
- Commit messages: Conventional Commits, ending with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. The local hooks run on commit; never use `--no-verify`.
- Formatting: `dart format` on every changed Dart file before committing. `flutter analyze --fatal-infos --fatal-warnings` must stay clean.
- Windows shell: Git Bash. On Windows, Flutter test runs may rewrite `lib/l10n/generated/*.dart` with CRLF-only changes; restore with `git checkout -- lib/l10n/generated` before committing.
- Expected local baseline before this work: `flutter test --no-pub` = all pass except the two `AppEmptyState` goldens. After Task 1 it must be fully green.

## File map

| File | Change | Responsibility |
| --- | --- | --- |
| `dart_test.yaml` | Create | Declares the `golden` tag. |
| `test/goldens/golden_harness.dart` | Modify | `goldenSkipReason`; new `pumpScreenGolden`. |
| `test/goldens/shared_widgets_golden_test.dart` | Modify | Tagged, wrapped in a skipping group. |
| `test/tool/golden_gate_test.dart` | Create | Guard: every golden test is tagged and skips off Linux. |
| `test/screenshots/screenshot_util.dart` | Delete | Dead code. |
| `.gitignore` | Modify | Ignore failure images under every `test/goldens/**/failures/`. |
| `test/support/pump_router.dart` | Modify | `preferences` parameter. |
| `test/goldens/screens/screen_cases.dart` | Create | The 8 screen cases and 5 variants. |
| `test/goldens/screens/screens_golden_test.dart` | Create | 40 golden comparisons. |
| `test/goldens/screens/screen_cases_test.dart` | Create | Same 40 pumps without image comparison; runs on every OS. |
| `.github/workflows/update-goldens.yml` | Create | Regenerates goldens on Linux, uploads them. |
| `.github/workflows/ci.yml` | Modify | Golden-failures path; `commits` job; `integration` job. |
| `tool/hooks.dart` | Modify | `commitHeader`, strict mode, `pre-push`. |
| `tool/check_commits.dart` | Create | CI commit checker. |
| `test/tool/hooks_test.dart` | Modify | Strict mode, pre-push, three shims. |
| `test/tool/check_commits_test.dart` | Create | Checker tests. |
| `.githooks/pre-push` | Create (mode 100755) | Shim. |
| `tool/install_hooks.dart` | Modify | Success message names pre-push. |
| `docs/testing.md`, `docs/contributing.md`, `docs/ci-cd.md`, `CHANGELOG.md` | Modify | Docs. |
| `docs/superpowers/specs/2026-12-07-test-and-ci-hardening-design.md` | Modify | Amendments (Task 3, Task 8). |

---

### Task 1: Linux-only golden gate

**Files:**
- Create: `dart_test.yaml`, `test/tool/golden_gate_test.dart`
- Modify: `test/goldens/golden_harness.dart`, `test/goldens/shared_widgets_golden_test.dart`, `.gitignore:77`
- Delete: `test/screenshots/screenshot_util.dart`

**Interfaces:**
- Produces: `final String? goldenSkipReason` in `test/goldens/golden_harness.dart` (null on Linux). Rule enforced by the guard: every `test/**/*_golden_test.dart` contains `@Tags(['golden'])` and `skip: goldenSkipReason`; no other test file except `golden_harness.dart` calls `matchesGoldenFile(`.

- [ ] **Step 1: Write the failing guard test**

Create `test/tool/golden_gate_test.dart`:

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Goldens are compared on Linux CI only (docs/testing.md). This guard keeps
// every golden test tagged and skipping elsewhere, so a Windows or macOS run
// never fails on OS text rendering and never writes non-Linux images.
void main() {
  final dartFiles = Directory('test')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList();

  String slash(File file) => file.path.replaceAll(r'\', '/');

  test('every golden test is tagged and skips off Linux', () {
    final goldenTests = dartFiles
        .where((file) => slash(file).endsWith('_golden_test.dart'))
        .toList();
    expect(goldenTests, isNotEmpty);
    for (final file in goldenTests) {
      final source = file.readAsStringSync();
      expect(source, contains("@Tags(['golden'])"), reason: slash(file));
      expect(source, contains('skip: goldenSkipReason'), reason: slash(file));
    }
  });

  test('only golden tests compare images', () {
    for (final file in dartFiles) {
      final path = slash(file);
      if (path.endsWith('_golden_test.dart') ||
          path.endsWith('test/goldens/golden_harness.dart') ||
          path.endsWith('test/tool/golden_gate_test.dart')) {
        continue;
      }
      expect(
        file.readAsStringSync(),
        isNot(contains('matchesGoldenFile(')),
        reason: '$path compares images but is not a *_golden_test.dart file',
      );
    }
  });

  test('the golden tag is declared', () {
    expect(File('dart_test.yaml').readAsStringSync(), contains('golden:'));
  });
}
```

- [ ] **Step 2: Run it and watch it fail**

Run: `flutter test --no-pub test/tool/golden_gate_test.dart`
Expected: FAIL. The first test fails on `test/goldens/shared_widgets_golden_test.dart` (no tag). The second fails on `test/screenshots/screenshot_util.dart`. The third fails because `dart_test.yaml` does not exist.

- [ ] **Step 3: Add the skip reason to the harness**

In `test/goldens/golden_harness.dart`, add `import 'dart:io' show Platform;` as the first import, and add after the imports:

```dart
/// Why golden tests skip on this machine, or null to run them. Goldens are
/// compared on Linux CI only: wrapped text renders differently on Windows
/// (docs/testing.md). Pass it as `skip:` to the group around every golden
/// test; `group` accepts a reason string, `testWidgets` only a bool.
final String? goldenSkipReason = Platform.isLinux
    ? null
    : 'Goldens are compared on Linux CI only; see docs/testing.md';
```

- [ ] **Step 4: Tag and wrap the shared-widget goldens**

In `test/goldens/shared_widgets_golden_test.dart`:
1. Insert at the very top, before the imports:

```dart
@Tags(['golden'])
library;

```

2. Wrap the whole body of `main` in a group:

```dart
void main() {
  group('shared widget goldens', () {
    for (final brightness in Brightness.values) {
      // ... the existing loop body, unchanged ...
    }
  }, skip: goldenSkipReason);
}
```

- [ ] **Step 5: Declare the tag**

Create `dart_test.yaml`:

```yaml
# Test runner configuration (package:test, read by flutter test).
tags:
  # Pixel goldens. Compared on Linux CI only; elsewhere they skip
  # (goldenSkipReason in test/goldens/golden_harness.dart).
  # Run only them with: flutter test --tags golden
  golden: {}
```

- [ ] **Step 6: Delete the dead screenshot helper**

Run: `git rm test/screenshots/screenshot_util.dart`
(Nothing imports it: `grep -rn screenshot_util lib test tool` must print nothing.)

- [ ] **Step 7: Ignore failure images in subfolders**

In `.gitignore`, replace the line `test/goldens/failures/` with `test/goldens/**/failures/`.

- [ ] **Step 8: Run the guard and the goldens**

Run: `flutter test --no-pub test/tool/golden_gate_test.dart test/goldens`
Expected on Windows: guard PASS (3 tests); every golden reported as skipped (`~10` skipped), 0 failures.

- [ ] **Step 9: Run the full suite**

Run: `flutter test --no-pub`
Expected: all pass, goldens skipped, **0 failures** (previously 2 `AppEmptyState` failures). Then `flutter analyze --fatal-infos --fatal-warnings`: No issues found. Then `dart run tool/find_unused_dart.dart` runs without error.

- [ ] **Step 10: Commit**

```bash
git checkout -- lib/l10n/generated 2>/dev/null || true
git add dart_test.yaml .gitignore test/goldens/golden_harness.dart test/goldens/shared_widgets_golden_test.dart test/tool/golden_gate_test.dart
git commit -m "test: compare goldens on Linux only and guard the golden tag" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Screen golden harness and the 40 screen goldens

**Files:**
- Modify: `test/support/pump_router.dart`, `test/goldens/golden_harness.dart`
- Create: `test/goldens/screens/screen_cases.dart`, `test/goldens/screens/screens_golden_test.dart`, `test/goldens/screens/screen_cases_test.dart`

**Interfaces:**
- Consumes: `goldenSkipReason` (Task 1); `pumpRouter(WidgetTester, String location, {ItemRepository? items, bool authEnabled, SessionManager? session})` from `test/support/pump_router.dart`.
- Produces:
  - `pumpRouter(..., {Map<String, Object> preferences = const {}})`: seeds `SharedPreferences` before the store is created.
  - `Future<void> pumpScreenGolden(WidgetTester tester, String location, {Brightness brightness = Brightness.light, String localeCode = 'en', double textScale = 1, bool authEnabled = false, ItemRepository? items})` in `test/goldens/golden_harness.dart`.
  - `enum ScreenVariant { light, dark, text2x, ms, zh }` with `brightness`, `localeCode`, `textScale`; `class ScreenCase`; `final List<ScreenCase> screenCases`; `Future<void> pumpCase(WidgetTester, ScreenCase, ScreenVariant)`; all in `test/goldens/screens/screen_cases.dart`.

- [ ] **Step 1: Write the failing smoke test**

Create `test/goldens/screens/screen_cases_test.dart`:

```dart
import 'package:flutter_test/flutter_test.dart';

import 'screen_cases.dart';

// Pumps every screen golden case without comparing images, so the cases are
// checked on every OS (screens_golden_test.dart compares on Linux only). A
// layout overflow or any other framework error fails the test.
void main() {
  for (final screen in screenCases) {
    for (final variant in ScreenVariant.values) {
      testWidgets('${screen.name} ${variant.name} renders cleanly', (
        tester,
      ) async {
        await pumpCase(tester, screen, variant);
        expect(tester.takeException(), isNull);
        expect(screen.marker(), findsWidgets);
      });
    }
  }
}
```

- [ ] **Step 2: Run it and watch it fail**

Run: `flutter test --no-pub test/goldens/screens/screen_cases_test.dart`
Expected: FAIL to compile: `screen_cases.dart` does not exist.

- [ ] **Step 3: Let `pumpRouter` seed preferences**

In `test/support/pump_router.dart`:
1. Add the parameter `Map<String, Object> preferences = const {},` after `SessionManager? session,`.
2. Replace `SharedPreferences.setMockInitialValues({});` with `SharedPreferences.setMockInitialValues(preferences);`.
3. Add to the doc comment: `[preferences] seeds the stored preferences the app reads at startup (theme mode, locale).`

- [ ] **Step 4: Add `pumpScreenGolden` to the harness**

In `test/goldens/golden_harness.dart` add imports:

```dart
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/shared/theme/theme_mode_controller.dart';

import '../support/pump_router.dart';
```

and the function:

```dart
/// Pumps the real app at [location] for a screen golden: the [App], router,
/// shell and mock backend from [pumpRouter], on a 390x844 phone at DPR 1 with
/// the FlutterTest font. Theme and locale go through the stored preferences
/// the app reads, so the image shows the app's own theming. [items] replaces
/// the Items repository (empty and error states). Match the result with
/// `find.byType(App)`.
Future<void> pumpScreenGolden(
  WidgetTester tester,
  String location, {
  Brightness brightness = Brightness.light,
  String localeCode = 'en',
  double textScale = 1,
  bool authEnabled = false,
  ItemRepository? items,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await pumpRouter(
    tester,
    location,
    items: items,
    authEnabled: authEnabled,
    preferences: {
      ThemeModeController.preferenceKey: brightness == Brightness.dark
          ? ThemeMode.dark.name
          : ThemeMode.light.name,
      PrefKeys.localeCode: localeCode,
    },
  );
}
```

(`PrefKeys` lives in `lib/core/storage/key_value_store.dart`; the stored theme value is `ThemeMode.name`, as `ThemeModeController` writes it.)

- [ ] **Step 5: Write the screen cases**

Create `test/goldens/screens/screen_cases.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/app/screens/settings_screen.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/state/paged_list.dart';
import 'package:flutter_bedrock/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_detail_screen.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_form_screen.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_error_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden_harness.dart';

/// How one screen is captured. Locale and text-scale variants are light only.
enum ScreenVariant {
  light(Brightness.light, 'en', 1),
  dark(Brightness.dark, 'en', 1),
  text2x(Brightness.light, 'en', 2),
  ms(Brightness.light, 'ms', 1),
  zh(Brightness.light, 'zh', 1);

  const ScreenVariant(this.brightness, this.localeCode, this.textScale);

  final Brightness brightness;
  final String localeCode;
  final double textScale;
}

/// One screen or state under golden test.
class ScreenCase {
  const ScreenCase({
    required this.name,
    required this.location,
    required this.marker,
    this.authEnabled = false,
    this.items,
    this.then,
  });

  /// File name stem: `goldens/<name>_<variant>.png`.
  final String name;
  final String location;

  /// Proves the intended screen is showing.
  final Finder Function() marker;
  final bool authEnabled;

  /// Replaces the Items repository; null keeps the mock backend's items.
  final ItemRepository Function()? items;

  /// Runs after the pump, before the capture (for example a submit).
  final Future<void> Function(WidgetTester tester)? then;
}

/// Pumps [screen] in [variant], then runs its [ScreenCase.then].
Future<void> pumpCase(
  WidgetTester tester,
  ScreenCase screen,
  ScreenVariant variant,
) async {
  await pumpScreenGolden(
    tester,
    screen.location,
    brightness: variant.brightness,
    localeCode: variant.localeCode,
    textScale: variant.textScale,
    authEnabled: screen.authEnabled,
    items: screen.items?.call(),
  );
  await screen.then?.call(tester);
}

/// A repository whose list always returns [result]. Other calls are not used
/// by the list screen.
class _ListResult implements ItemRepository {
  _ListResult(this.result);

  final Result<PageSlice<Item>> result;

  @override
  FutureResult<PageSlice<Item>> list(
    ItemQuery query, {
    required int page,
    required int pageSize,
  }) async => result;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _submitEmptyForm(WidgetTester tester) async {
  final save = find
      .descendant(
        of: find.byType(ItemFormScreen),
        matching: find.byType(AppButton),
      )
      .last;
  await tester.ensureVisible(save);
  await tester.tap(save);
  await tester.pumpAndSettle();
}

final screenCases = <ScreenCase>[
  ScreenCase(
    name: 'login',
    location: Routes.login,
    authEnabled: true,
    marker: () => find.byType(LoginScreen),
  ),
  ScreenCase(
    name: 'items_list',
    location: Routes.home,
    marker: () => find.text('Desk lamp'),
  ),
  ScreenCase(
    name: 'items_empty',
    location: Routes.home,
    items: () => _ListResult(
      const Success(PageSlice<Item>(items: [], total: 0)),
    ),
    marker: () => find.byType(AppEmptyState),
  ),
  ScreenCase(
    name: 'items_error',
    location: Routes.home,
    items: () => _ListResult(
      const Failure(NetworkException('Network unreachable')),
    ),
    marker: () => find.byType(AppErrorView),
  ),
  ScreenCase(
    name: 'item_form_new',
    location: Routes.itemNew,
    marker: () => find.byType(ItemFormScreen),
  ),
  ScreenCase(
    name: 'item_form_invalid',
    location: Routes.itemNew,
    marker: () => find.byType(ItemFormScreen),
    then: _submitEmptyForm,
  ),
  ScreenCase(
    name: 'item_detail',
    location: Routes.itemPath('1'),
    marker: () => find.byType(ItemDetailScreen),
  ),
  ScreenCase(
    name: 'settings',
    location: Routes.settings,
    marker: () => find.byType(SettingsScreen),
  ),
];
```

If an import path above does not exist, find the class with `grep -rn "class <Name>" lib` and fix the import; do not change the class used. If `ItemDetailScreen` is not the widget shown at `/items/1`, use the widget the router builds for `Routes.item` (see `lib/app/router/routes.dart`).

- [ ] **Step 6: Run the smoke test**

Run: `flutter test --no-pub test/goldens/screens/screen_cases_test.dart`
Expected: 40 tests PASS.

If a case fails:
- `items_error` marker not found: the list may show its error through `AppStateView`; set the marker to the widget the screen actually builds for a failed load (read `lib/features/items/presentation/screens/items_screen.dart`).
- A RenderFlex overflow at `text2x`: that is a real large-text bug the goldens exist to catch. Stop and report it as a finding (BLOCKED with the overflow message and screen). Do not change the surface size or text scale to hide it.
- `item_form_invalid`: confirm the name field's validator message is on screen after the tap (`find.textContaining` on the English required-name message, light variant only, debugging only).

- [ ] **Step 7: Write the golden test**

Create `test/goldens/screens/screens_golden_test.dart`:

```dart
@Tags(['golden'])
library;

import 'package:flutter_bedrock/app/app.dart';
import 'package:flutter_test/flutter_test.dart';

import '../golden_harness.dart';
import 'screen_cases.dart';

void main() {
  group('screen goldens', () {
    for (final screen in screenCases) {
      for (final variant in ScreenVariant.values) {
        testWidgets('${screen.name} ${variant.name}', (tester) async {
          await pumpCase(tester, screen, variant);
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byType(App),
            matchesGoldenFile('goldens/${screen.name}_${variant.name}.png'),
          );
        });
      }
    }
  }, skip: goldenSkipReason);
}
```

- [ ] **Step 8: Run guard, goldens and the suite**

Run: `flutter test --no-pub test/tool/golden_gate_test.dart test/goldens`
Expected on Windows: guard PASS; 40 smoke tests PASS; all golden tests skipped.
Run: `flutter test --no-pub`, then `flutter analyze --fatal-infos --fatal-warnings`, then `dart run tool/check_architecture.dart`.
Expected: green, no issues.
Note: the 40 PNGs do not exist yet. They come from Linux in Task 8; on Linux CI the golden tests fail until then. That is expected.

- [ ] **Step 9: Commit**

```bash
git checkout -- lib/l10n/generated 2>/dev/null || true
git add test/support/pump_router.dart test/goldens/golden_harness.dart test/goldens/screens
git commit -m "test: add whole-screen goldens for eight screens in five variants" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: The `update-goldens` workflow and the failure-artifact path

**Files:**
- Create: `.github/workflows/update-goldens.yml`
- Modify: `.github/workflows/ci.yml` (the `Upload golden failures` step in `verify`), `docs/superpowers/specs/2026-12-07-test-and-ci-hardening-design.md`

**Interfaces:**
- Consumes: the `golden` tag (Task 1).
- Produces: artifact `updated-goldens`, whose root mirrors `test/goldens/` (`goldens/*.png`, `screens/goldens/*.png`). Trigger: `workflow_dispatch`, or adding the label `update-goldens` to a pull request.

Why the label trigger (spec amendment): GitHub only offers `workflow_dispatch` for workflows that already exist on the default branch, so a dispatch-only workflow cannot produce the first baseline on this feature branch. `pull_request` events use the workflow file from the PR, so a label works before merge.

- [ ] **Step 1: Write the workflow**

Create `.github/workflows/update-goldens.yml`:

```yaml
# Regenerates the pixel goldens on Linux, the reference platform
# (docs/testing.md). Goldens skip on Windows and macOS, so this is how a
# change to them is produced from any machine.
#
# Run it from the Actions tab (workflow_dispatch, any branch once this file is
# on main) or by adding the `update-goldens` label to a pull request. It never
# commits: download the `updated-goldens` artifact, unpack it into
# test/goldens/, review the images, and commit them yourself.
name: Update goldens

on:
  workflow_dispatch:
  pull_request:
    types: [labeled]

permissions:
  contents: read

jobs:
  update:
    name: Regenerate goldens
    if: github.event_name == 'workflow_dispatch' || github.event.label.name == 'update-goldens'
    runs-on: ubuntu-latest
    timeout-minutes: 20
    steps:
      # On a pull request, check out the branch head, not the merge commit,
      # so the images match the code that is committed.
      - uses: actions/checkout@fbc6f3992d24b796d5a048ff273f7fcc4a7b6c09 # v5
        with:
          ref: ${{ github.event.pull_request.head.sha || github.ref }}
      - uses: ./.github/actions/setup-flutter

      - name: Ensure host SQLite
        run: |
          if ! ldconfig -p | grep -q 'libsqlite3.so '; then
            sudo apt-get update
            sudo apt-get install -y libsqlite3-dev
          fi

      - name: Regenerate goldens
        run: flutter test --no-pub --update-goldens --tags golden

      - name: Upload goldens
        uses: actions/upload-artifact@330a01c490aca151604b8cf639adc76d48f6c5d4 # v5
        with:
          name: updated-goldens
          path: test/goldens/**/goldens/*.png
          if-no-files-found: error
          retention-days: 7
```

- [ ] **Step 2: Widen the failure upload in `ci.yml`**

In the `verify` job's `Upload golden failures` step, change `path: test/goldens/failures/` to `path: test/goldens/**/failures/`, and the comment above it to:

```yaml
      # On a golden mismatch flutter_test writes masked/isolated diffs into a
      # failures/ folder next to each golden test file.
```

- [ ] **Step 3: Check both files parse**

Python with PyYAML is installed on this machine as `python` (not `python3`). Run:

```bash
python -c "import sys,yaml;[yaml.safe_load(open(p, encoding='utf-8')) for p in sys.argv[1:]]" .github/workflows/ci.yml .github/workflows/update-goldens.yml && echo OK
```

Expected: `OK`. This proves the YAML parses; GitHub validates the workflow semantics on the PR in Task 8.

- [ ] **Step 4: Record the amendment in the spec**

In the spec, section 1, under `### New workflow .github/workflows/update-goldens.yml`, replace the first bullet with:

```markdown
- Triggers: `workflow_dispatch`, and `pull_request` `labeled` with the label `update-goldens`. (Amended during planning, 2026-12-07: GitHub offers `workflow_dispatch` only for workflows already on the default branch, so dispatch alone could not produce the first baseline on the feature branch; a `pull_request` event runs the workflow file from the pull request.) `permissions: contents: read`; `ubuntu-latest`; checks out the pull request head, or the dispatched ref.
```

and in "First baseline", replace "dispatching `update-goldens` on the feature branch" with "adding the `update-goldens` label to the pull request".

- [ ] **Step 5: Commit**

```bash
git add .github/workflows/update-goldens.yml .github/workflows/ci.yml docs/superpowers/specs/2026-12-07-test-and-ci-hardening-design.md
git commit -m "ci: add the update-goldens workflow and upload every golden failure" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Strict commit checking and the `commits` job

**Files:**
- Modify: `tool/hooks.dart`, `test/tool/hooks_test.dart`, `.github/workflows/ci.yml`
- Create: `tool/check_commits.dart`, `test/tool/check_commits_test.dart`

**Interfaces:**
- Produces in `tool/hooks.dart`:
  - `String commitHeader(String message)`: first line that is not blank and not a `#` comment, right-trimmed; `''` if none.
  - `String? commitMessageProblem(String message, {bool strict = false})`: unchanged behavior when `strict` is false; when true, also rejects headers starting `fixup! `, `squash! ` or `amend! `.
- Produces in `tool/check_commits.dart`:
  - `typedef LoggedCommit = ({String sha, String message});`
  - `List<LoggedCommit> parseGitLog(String output)`: parses `git log -z --format=%H%x1f%B`.
  - `typedef CommitProblem = ({String sha, String header, String problem});`
  - `List<CommitProblem> commitProblems(Iterable<LoggedCommit> commits)`: strict checks.
  - `int runCheckCommits(List<String> args, {Directory? root, StringSink? out, StringSink? err, String? summaryPath})`: returns 0 / 1 / 2.

- [ ] **Step 1: Write failing tests for strict mode**

In `test/tool/hooks_test.dart`, inside `group('commit-msg', ...)`, after the existing tests add:

```dart
    group('strict (CI)', () {
      for (final message in [
        'fixup! feat: add notes',
        'squash! feat: add notes',
        'amend! feat: add notes',
      ]) {
        test('rejects $message', () {
          final problem = commitMessageProblem(message, strict: true);
          expect(problem, contains('autosquash'));
        });
      }

      for (final message in [
        'feat: add notes',
        'Merge pull request #8 from owner/feat/x',
        'Merge branch main into feat/x',
        'Revert "feat: add notes"',
      ]) {
        test('accepts $message', () {
          expect(commitMessageProblem(message, strict: true), isNull);
        });
      }

      test('still rejects a non-conventional header', () {
        expect(commitMessageProblem('add notes', strict: true), isNotNull);
      });
    });

    test('commitHeader skips comments and blank lines', () {
      expect(commitHeader('\n# comment\n  \nfeat: x  \nbody'), 'feat: x');
      expect(commitHeader('# only\n'), '');
    });
```

- [ ] **Step 2: Run them and watch them fail**

Run: `flutter test --no-pub test/tool/hooks_test.dart`
Expected: FAIL to compile (`strict` parameter and `commitHeader` do not exist).

- [ ] **Step 3: Implement strict mode in `tool/hooks.dart`**

Replace the header comment line `// CI re-runs the pre-commit checks, so skipping them never lets a violation\n// merge. Commit messages are checked only here, by the hook.` with:

```dart
// CI re-runs the pre-commit checks, so skipping them never lets a violation
// merge. CI also checks every commit message (tool/check_commits.dart), more
// strictly than commit-msg: it rejects fixup!/squash!/amend! commits too.
```

Replace `_gitGenerated` and `commitMessageProblem` with:

```dart
final _gitGenerated = RegExp('^(Merge |Revert "|fixup! |squash! |amend! )');
final _autosquash = RegExp('^(fixup|squash|amend)! ');

/// The first line of [message] that is neither blank nor a `#` comment,
/// right-trimmed; empty when there is none.
String commitHeader(String message) => message
    .split('\n')
    .map((line) => line.trimRight())
    .firstWhere(
      (line) => line.trim().isNotEmpty && !line.startsWith('#'),
      orElse: () => '',
    );

/// Null when [message] is acceptable, otherwise the reason it is not.
///
/// [strict] is CI's mode (tool/check_commits.dart): autosquash commits
/// (`fixup!`, `squash!`, `amend!`) fail too, because merge commits would carry
/// them onto main. The local commit-msg hook is lenient so `git commit
/// --fixup` keeps working while a branch is in progress.
String? commitMessageProblem(String message, {bool strict = false}) {
  final header = commitHeader(message);
  if (header.isEmpty) return 'The commit message is empty.';
  if (strict && _autosquash.hasMatch(header)) {
    return 'The first line "$header" is an autosquash commit.\n'
        'Squash it into the commit it fixes before review: '
        'git rebase -i --autosquash <base>';
  }
  if (_gitGenerated.hasMatch(header) || _conventional.hasMatch(header)) {
    return null;
  }
  return 'The first line "$header" is not a Conventional Commit.\n'
      'Expected: type(optional-scope)!: summary, where type is one of '
      '${conventionalTypes.join(', ')} (lowercase).\n'
      'Example: fix(items): keep the search query after a refresh';
}
```

- [ ] **Step 4: Run the hook tests**

Run: `flutter test --no-pub test/tool/hooks_test.dart`
Expected: PASS (all old tests unchanged, plus the new ones).

- [ ] **Step 5: Write failing tests for the checker**

Create `test/tool/check_commits_test.dart`:

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_commits.dart';

void main() {
  group('parseGitLog', () {
    test('splits records and fields', () {
      final commits = parseGitLog(
        'aaa\x1ffeat: one\n\nbody\n\x00bbb\x1ffix: two\n\x00',
      );
      expect(commits.map((c) => c.sha), ['aaa', 'bbb']);
      expect(commits.first.message, 'feat: one\n\nbody\n');
    });

    test('empty output is no commits', () {
      expect(parseGitLog(''), isEmpty);
    });
  });

  test('commitProblems is strict and names the header', () {
    final problems = commitProblems([
      (sha: 'a1', message: 'feat: fine'),
      (sha: 'b2', message: 'fixup! feat: fine'),
      (sha: 'c3', message: 'wip'),
    ]);
    expect(problems.map((p) => p.sha), ['b2', 'c3']);
    expect(problems.last.header, 'wip');
  });

  group('runCheckCommits on a real repository', () {
    late Directory repo;
    late String base;

    String git(List<String> args) {
      final result = Process.runSync('git', [
        '-C',
        repo.path,
        '-c',
        'user.name=Test',
        '-c',
        'user.email=test@example.test',
        '-c',
        'commit.gpgsign=false',
        '-c',
        'core.hooksPath=/dev/null',
        ...args,
      ]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
      return (result.stdout as String).trim();
    }

    void commit(String message) =>
        git(['commit', '-q', '--allow-empty', '-m', message]);

    setUp(() {
      repo = Directory.systemTemp.createTempSync('bedrock-commits-');
      git(['init', '-q', '-b', 'main']);
      commit('chore: start');
      base = git(['rev-parse', 'HEAD']);
    });
    tearDown(() => repo.deleteSync(recursive: true));

    int run(List<String> args, StringBuffer out, {String? summary}) =>
        runCheckCommits(
          args,
          root: repo,
          out: out,
          err: out,
          summaryPath: summary,
        );

    test('passes conventional commits and ignores merges', () {
      git(['switch', '-q', '-c', 'feat/x']);
      commit('feat: add x');
      git(['switch', '-q', 'main']);
      commit('docs: note');
      git(['merge', '-q', '--no-ff', 'feat/x', '-m', 'not conventional']);
      final head = git(['rev-parse', 'HEAD']);
      final out = StringBuffer();
      expect(run([base, head], out), 0, reason: '$out');
    });

    test('fails and lists every bad commit, also in the summary', () {
      commit('feat: good');
      commit('bad message');
      commit('fixup! feat: good');
      final head = git(['rev-parse', 'HEAD']);
      final summary = File('${repo.path}/summary.md');
      final out = StringBuffer();
      expect(run([base, head], out, summary: summary.path), 1);
      expect(out.toString(), contains('2 of 3 commit(s) fail'));
      expect(out.toString(), contains('bad message'));
      expect(out.toString(), contains('fixup! feat: good'));
      expect(summary.readAsStringSync(), contains('bad message'));
    });

    test('an empty range passes', () {
      final out = StringBuffer();
      expect(run([base, base], out), 0);
    });

    test('bad arguments and unknown revisions exit 2', () {
      final out = StringBuffer();
      expect(run([base], out), 2);
      expect(run([base, 'no-such-revision'], out), 2);
    });
  });
}
```

- [ ] **Step 6: Run them and watch them fail**

Run: `flutter test --no-pub test/tool/check_commits_test.dart`
Expected: FAIL to compile (`tool/check_commits.dart` does not exist).

- [ ] **Step 7: Implement the checker**

Create `tool/check_commits.dart`:

```dart
import 'dart:io';

import 'hooks.dart';

// Checks that every non-merge commit in a range is a Conventional Commit, in
// strict mode (fixup!/squash!/amend! fail too). CI runs it on every pull
// request (docs/ci-cd.md); the local commit-msg hook uses the same rules,
// leniently.
//
//   dart run tool/check_commits.dart <base> <head>
//
// Exit codes: 0 all good (or no commits), 1 a commit fails, 2 bad arguments
// or a git error.

typedef LoggedCommit = ({String sha, String message});
typedef CommitProblem = ({String sha, String header, String problem});

/// Parses `git log -z --format=%H%x1f%B`: records end with NUL, and the SHA is
/// separated from the message by a unit separator (0x1f).
List<LoggedCommit> parseGitLog(String output) => [
  for (final record in output.split('\x00'))
    if (record.contains('\x1f'))
      (
        sha: record.substring(0, record.indexOf('\x1f')).trim(),
        message: record.substring(record.indexOf('\x1f') + 1),
      ),
];

/// The commits in [commits] whose message fails the strict check.
List<CommitProblem> commitProblems(Iterable<LoggedCommit> commits) => [
  for (final commit in commits)
    if (commitMessageProblem(commit.message, strict: true) case final problem?)
      (
        sha: commit.sha,
        header: commitHeader(commit.message),
        problem: problem,
      ),
];

int runCheckCommits(
  List<String> args, {
  Directory? root,
  StringSink? out,
  StringSink? err,
  String? summaryPath,
}) {
  final o = out ?? stdout;
  final e = err ?? stderr;
  if (args.length != 2) {
    e.writeln('Usage: dart run tool/check_commits.dart <base> <head>');
    return 2;
  }
  final log = Process.runSync('git', [
    if (root != null) ...['-C', root.path],
    'log',
    '--no-merges',
    '-z',
    '--format=%H%x1f%B',
    '${args[0]}..${args[1]}',
  ]);
  if (log.exitCode != 0) {
    e.write(log.stderr);
    return 2;
  }
  final commits = parseGitLog(log.stdout as String);
  final problems = commitProblems(commits);
  if (problems.isEmpty) {
    o.writeln(
      '${commits.length} commit(s) checked; all are Conventional Commits.',
    );
    return 0;
  }
  o.writeln('${problems.length} of ${commits.length} commit(s) fail:');
  for (final p in problems) {
    final short = p.sha.length > 7 ? p.sha.substring(0, 7) : p.sha;
    o
      ..writeln('')
      ..writeln('$short ${p.header}')
      ..writeln(p.problem);
  }
  o
    ..writeln('')
    ..writeln(
      'Reword them (git rebase -i <base>, then "reword"), squash fixups, '
      'and push again. Format: docs/contributing.md#branches-and-commits',
    );
  if (summaryPath != null && summaryPath.isNotEmpty) {
    final summary = StringBuffer()
      ..writeln('### Commits that are not Conventional Commits')
      ..writeln();
    for (final p in problems) {
      final short = p.sha.length > 7 ? p.sha.substring(0, 7) : p.sha;
      summary.writeln('- `$short` ${p.header}');
    }
    summary
      ..writeln()
      ..writeln('See docs/contributing.md#branches-and-commits.');
    File(summaryPath).writeAsStringSync('$summary', mode: FileMode.append);
  }
  return 1;
}

void main(List<String> args) {
  exitCode = runCheckCommits(
    args,
    summaryPath: Platform.environment['GITHUB_STEP_SUMMARY'],
  );
}
```

- [ ] **Step 8: Run the checker tests**

Run: `flutter test --no-pub test/tool/check_commits_test.dart test/tool/hooks_test.dart`
Expected: PASS.
Then: `dart run tool/check_commits.dart origin/main HEAD`
Expected: exit 0 and "N commit(s) checked" (this branch's commits are conventional).

- [ ] **Step 9: Add the `commits` job to `ci.yml`**

Insert after the `changelog` job (before the Android section comment):

```yaml
  # ---------------------------------------------------------------------------
  # Every commit in a pull request is a Conventional Commit. Pull requests merge
  # with a merge commit, so every commit lands on main. The local commit-msg
  # hook can be skipped; this cannot. Strict: fixup!/squash!/amend! fail too.
  # ---------------------------------------------------------------------------
  commits:
    name: Conventional commits
    runs-on: ubuntu-latest
    if: github.event_name == 'pull_request'
    timeout-minutes: 10
    steps:
      - uses: actions/checkout@fbc6f3992d24b796d5a048ff273f7fcc4a7b6c09 # v5
        with:
          fetch-depth: 0
      - uses: ./.github/actions/setup-flutter

      - name: Every commit is a Conventional Commit
        env:
          BASE_SHA: ${{ github.event.pull_request.base.sha }}
          HEAD_SHA: ${{ github.event.pull_request.head.sha }}
        run: dart run tool/check_commits.dart "$BASE_SHA" "$HEAD_SHA"
```

- [ ] **Step 10: Format, analyze, commit**

```bash
dart format tool/hooks.dart tool/check_commits.dart test/tool/hooks_test.dart test/tool/check_commits_test.dart
flutter analyze --fatal-infos --fatal-warnings
git add tool/hooks.dart tool/check_commits.dart test/tool/hooks_test.dart test/tool/check_commits_test.dart .github/workflows/ci.yml
git commit -m "ci: check every pull request commit is a Conventional Commit" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: The `pre-push` hook

**Files:**
- Modify: `tool/hooks.dart`, `tool/install_hooks.dart`, `test/tool/hooks_test.dart`
- Create: `.githooks/pre-push` (git mode 100755)

**Interfaces:**
- Consumes: `isCodePath(String)`, `HookStep`, `commitMessageProblem` (unchanged) from `tool/hooks.dart`.
- Produces in `tool/hooks.dart`:
  - `const zeroSha = '0000000000000000000000000000000000000000';`
  - `typedef PushUpdate = ({String localRef, String localSha, String remoteRef, String remoteSha});`
  - `List<PushUpdate> parsePushUpdates(String input)`
  - `bool prePushNeedsTests(List<PushUpdate> updates, {required String? Function(String localSha) newBranchBase, required List<String>? Function(String base, String head) changedPaths})`
  - `const HookStep prePushStep` (`flutter test --no-pub`)
  - `Map<String, String> withoutGitVariables(Map<String, String> environment)`

- [ ] **Step 1: Write failing tests**

In `test/tool/hooks_test.dart`, add a group before `group('install_hooks', ...)`:

```dart
  group('pre-push', () {
    const a = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
    const b = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

    test('parses git stdin lines', () {
      final updates = parsePushUpdates(
        'refs/heads/x $a refs/heads/x $b\n\nrefs/heads/y $zeroSha refs/heads/y $a\n',
      );
      expect(updates, hasLength(2));
      expect(updates.first.localSha, a);
      expect(updates.first.remoteSha, b);
      expect(updates.last.localSha, zeroSha);
    });

    List<String>? docs(String base, String head) => ['docs/x.md'];
    List<String>? code(String base, String head) => ['lib/a.dart'];
    String? noBase(String sha) => null;
    String? mainBase(String sha) => b;

    test('a docs-only push skips the tests', () {
      expect(
        prePushNeedsTests(
          parsePushUpdates('refs/heads/x $a refs/heads/x $b'),
          newBranchBase: noBase,
          changedPaths: docs,
        ),
        isFalse,
      );
    });

    test('a code change runs the tests', () {
      expect(
        prePushNeedsTests(
          parsePushUpdates('refs/heads/x $a refs/heads/x $b'),
          newBranchBase: noBase,
          changedPaths: code,
        ),
        isTrue,
      );
    });

    test('an existing branch diffs from the remote sha', () {
      final ranges = <String>[];
      prePushNeedsTests(
        parsePushUpdates('refs/heads/x $a refs/heads/x $b'),
        newBranchBase: noBase,
        changedPaths: (base, head) {
          ranges.add('$base..$head');
          return ['docs/x.md'];
        },
      );
      expect(ranges, ['$b..$a']);
    });

    test('a new branch diffs from its base on main', () {
      final ranges = <String>[];
      prePushNeedsTests(
        parsePushUpdates('refs/heads/x $a refs/heads/x $zeroSha'),
        newBranchBase: mainBase,
        changedPaths: (base, head) {
          ranges.add('$base..$head');
          return ['docs/x.md'];
        },
      );
      expect(ranges, ['$b..$a']);
    });

    test('an unresolved base or a git error runs the tests', () {
      expect(
        prePushNeedsTests(
          parsePushUpdates('refs/heads/x $a refs/heads/x $zeroSha'),
          newBranchBase: noBase,
          changedPaths: docs,
        ),
        isTrue,
      );
      expect(
        prePushNeedsTests(
          parsePushUpdates('refs/heads/x $a refs/heads/x $b'),
          newBranchBase: noBase,
          changedPaths: (base, head) => null,
        ),
        isTrue,
      );
    });

    test('a branch deletion or an empty push runs nothing', () {
      expect(
        prePushNeedsTests(
          parsePushUpdates('(delete) $zeroSha refs/heads/x $b'),
          newBranchBase: noBase,
          changedPaths: code,
        ),
        isFalse,
      );
      expect(
        prePushNeedsTests(
          const [],
          newBranchBase: noBase,
          changedPaths: code,
        ),
        isFalse,
      );
    });

    test('the step is the full test suite', () {
      expect(prePushStep.executable, 'flutter');
      expect(prePushStep.arguments, ['test', '--no-pub']);
    });

    test('git hook variables are not passed to the tests', () {
      expect(
        withoutGitVariables({
          'GIT_DIR': '.git',
          'GIT_INDEX_FILE': 'x',
          'PATH': '/bin',
        }),
        {'PATH': '/bin'},
      );
    });
  });
```

Change the shim test at the bottom of the file to cover three hooks:

```dart
  test('committed hook shims call tool/hooks.dart', () {
    for (final hook in ['pre-commit', 'commit-msg', 'pre-push']) {
```

and in `'committed hook shims are executable in the git index'` change `expect(lines, hasLength(2));` to `expect(lines, hasLength(3));`.

- [ ] **Step 2: Run them and watch them fail**

Run: `flutter test --no-pub test/tool/hooks_test.dart`
Expected: FAIL to compile (`parsePushUpdates` etc. do not exist).

- [ ] **Step 3: Implement the pure functions in `tool/hooks.dart`**

Update the header comment's hook list to:

```dart
//   pre-commit: when code is staged, format-check the staged Dart files, then
//               dart analyze, then the four guard scripts. Docs-only commits
//               skip everything.
//   commit-msg: the first line must be a Conventional Commit.
//   pre-push:   when the pushed commits change code, flutter test. Docs-only
//               pushes and branch deletions skip it.
//
// Skip once with `git commit --no-verify` / `git push --no-verify`, or set
// BEDROCK_SKIP_HOOKS=1.
```

Add after `preCommitSteps`:

```dart
/// The all-zero object name git uses for "no commit" in hook input.
const zeroSha = '0000000000000000000000000000000000000000';

typedef PushUpdate = ({
  String localRef,
  String localSha,
  String remoteRef,
  String remoteSha,
});

/// Parses the pre-push hook's stdin: one `<local ref> <local sha> <remote
/// ref> <remote sha>` line per ref being pushed.
List<PushUpdate> parsePushUpdates(String input) => [
  for (final line in input.split('\n'))
    if (line.trim().split(RegExp(r'\s+')) case [
      final localRef,
      final localSha,
      final remoteRef,
      final remoteSha,
    ])
      (
        localRef: localRef,
        localSha: localSha,
        remoteRef: remoteRef,
        remoteSha: remoteSha,
      ),
];

/// Whether the pushed [updates] need the test run.
///
/// A deletion contributes nothing. An existing remote branch is compared from
/// its remote SHA; a new one from [newBranchBase] (the merge-base with
/// origin/main). Any changed path that [isCodePath] accepts means test, and so
/// does anything unresolved: a null base or a null [changedPaths] (git error).
bool prePushNeedsTests(
  List<PushUpdate> updates, {
  required String? Function(String localSha) newBranchBase,
  required List<String>? Function(String base, String head) changedPaths,
}) {
  for (final update in updates) {
    if (update.localSha == zeroSha) continue;
    final base = update.remoteSha == zeroSha
        ? newBranchBase(update.localSha)
        : update.remoteSha;
    if (base == null) return true;
    final paths = changedPaths(base, update.localSha);
    if (paths == null || paths.any(isCodePath)) return true;
  }
  return false;
}

const HookStep prePushStep = (
  label: 'flutter test',
  executable: 'flutter',
  arguments: ['test', '--no-pub'],
  fix: 'flutter test --no-pub',
);

/// [environment] without git's hook variables (GIT_DIR, GIT_INDEX_FILE, ...).
/// Tests that create temporary repositories would otherwise act on this
/// repository instead.
Map<String, String> withoutGitVariables(Map<String, String> environment) => {
  for (final entry in environment.entries)
    if (!entry.key.toUpperCase().startsWith('GIT_')) entry.key: entry.value,
};
```

- [ ] **Step 4: Run the tests**

Run: `flutter test --no-pub test/tool/hooks_test.dart`
Expected: the new `pre-push` group PASSES; the two shim tests FAIL (no `.githooks/pre-push` yet).

- [ ] **Step 5: Wire the I/O and the command**

In `tool/hooks.dart` add `import 'dart:convert';` at the top, and add before `main`:

```dart
Future<int> _prePush() async {
  String? gitOut(List<String> args) {
    final result = Process.runSync('git', args);
    return result.exitCode == 0 ? (result.stdout as String).trim() : null;
  }

  final input = await stdin.transform(utf8.decoder).join();
  final needed = prePushNeedsTests(
    parsePushUpdates(input),
    newBranchBase: (sha) => gitOut(['merge-base', sha, 'origin/main']),
    changedPaths: (base, head) => gitOut([
      'diff',
      '--name-only',
      '-z',
      base,
      head,
    ])?.split('\x00').where((path) => path.isNotEmpty).toList(),
  );
  if (!needed) return 0;
  stdout.writeln('pre-push: ${prePushStep.label}');
  final process = await Process.start(
    prePushStep.executable,
    prePushStep.arguments,
    runInShell: Platform.isWindows,
    mode: ProcessStartMode.inheritStdio,
    environment: withoutGitVariables(Platform.environment),
    includeParentEnvironment: false,
  );
  if (await process.exitCode != 0) {
    stderr.writeln(
      '\npre-push: ${prePushStep.label} failed. Fix it, or reproduce with:\n'
      '  ${prePushStep.fix}\n'
      'Skip once with git push --no-verify (CI still runs every test).',
    );
    return 1;
  }
  return 0;
}
```

In `main`'s `switch`, add before `default:`:

```dart
    case 'pre-push':
      exitCode = await _prePush();
```

and change the usage line to `'Usage: dart run tool/hooks.dart <pre-commit|commit-msg|pre-push> [args]'`.

- [ ] **Step 6: Add the shim**

Create `.githooks/pre-push` with exactly:

```sh
#!/bin/sh
exec dart run tool/hooks.dart pre-push "$@"
```

Make sure it ends with a newline and uses LF line endings (match `.githooks/pre-commit`: `git ls-files --eol .githooks`). Then:

```bash
git add .githooks/pre-push
git update-index --chmod=+x .githooks/pre-push
git ls-files -s .githooks
```

Expected: three lines, all starting `100755`.

- [ ] **Step 7: Update the installer message**

In `tool/install_hooks.dart`, replace the success message with:

```dart
  o.writeln(
    'Git hooks installed: pre-commit (format, analyze, guards), '
    'commit-msg (Conventional Commits) and pre-push (flutter test). '
    'See docs/contributing.md.',
  );
```

- [ ] **Step 8: Run tests and try the hook for real**

Run: `flutter test --no-pub test/tool/hooks_test.dart`
Expected: PASS.

Real-hook dry run without pushing anywhere:

```bash
printf 'refs/heads/x %s refs/heads/x %s\n' "$(git rev-parse HEAD)" "$(git rev-parse HEAD~1)" | BEDROCK_SKIP_HOOKS= dart run tool/hooks.dart pre-push origin x; echo "exit=$?"
```

Expected: HEAD~1..HEAD changes `tool/` files, so it prints `pre-push: flutter test`, runs the suite and ends `exit=0`.

```bash
printf 'refs/heads/x %s refs/heads/x %s\n' "$(git rev-parse HEAD)" "$(git rev-parse HEAD)" | dart run tool/hooks.dart pre-push origin x; echo "exit=$?"
```

Expected: no output, `exit=0` (empty range, nothing changed).

- [ ] **Step 9: Format, analyze, commit**

```bash
git checkout -- lib/l10n/generated 2>/dev/null || true
dart format tool/hooks.dart tool/install_hooks.dart test/tool/hooks_test.dart
flutter analyze --fatal-infos --fatal-warnings
git add tool/hooks.dart tool/install_hooks.dart test/tool/hooks_test.dart .githooks/pre-push
git commit -m "feat(hooks): run the test suite before a push that changes code" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

Note: the pre-commit hook runs on this commit as usual. The new pre-push hook takes effect for this repo immediately (core.hooksPath), so the first push in Task 8 runs it.

---

### Task 6: The `integration` job

**Files:**
- Modify: `.github/workflows/ci.yml`

**Interfaces:**
- Consumes: `integration_test/bedrock_test.dart` (unchanged), the `dev` flavor.
- Produces: job id `integration`, name `Integration flows (Android emulator)`; on failure, artifact `integration-logcat`.

- [ ] **Step 1: Add the job**

Insert after the `android` job (before the iOS section comment):

```yaml
  # ---------------------------------------------------------------------------
  # The five integration flows (integration_test/bedrock_test.dart) on an
  # Android emulator, on every pull request and push to main. Needs no secrets.
  # The AVD snapshot is cached before the app is ever installed, so every run
  # starts with a fresh install and no leftover database.
  # ---------------------------------------------------------------------------
  integration:
    name: Integration flows (Android emulator)
    runs-on: ubuntu-latest
    timeout-minutes: 45
    env:
      GRADLE_OPTS: -Dorg.gradle.jvmargs=-Xmx3g -Dorg.gradle.daemon=false -Dkotlin.daemon.jvmargs=-Xmx1g
      # One recent, CI-proven level (docs/ci-cd.md). The app's minSdk is 24.
      API_LEVEL: 35
    steps:
      - uses: actions/checkout@fbc6f3992d24b796d5a048ff273f7fcc4a7b6c09 # v5
      - uses: ./.github/actions/free-disk-space

      - name: Set up JDK
        uses: actions/setup-java@b6effb05e454b25005698d916606bdc6ffcbf961 # v5
        with:
          distribution: temurin
          java-version: '17'

      - uses: ./.github/actions/setup-flutter
        with:
          cache-key-suffix: integration

      - name: Cache Gradle
        uses: actions/cache@0057852bfaa89a56745cba8c7296529d2fc39830 # v4
        with:
          path: |
            ~/.gradle/caches
            ~/.gradle/wrapper
          key: gradle-${{ runner.os }}-${{ hashFiles('android/**/*.gradle*', 'android/gradle/wrapper/gradle-wrapper.properties') }}
          restore-keys: gradle-${{ runner.os }}-

      # Hosted Linux runners have KVM, but the runner user cannot open
      # /dev/kvm until this rule is in place.
      - name: Enable KVM
        run: |
          echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' | sudo tee /etc/udev/rules.d/99-kvm4all.rules
          sudo udevadm control --reload-rules
          sudo udevadm trigger --name-match=kvm

      - name: Cache AVD
        id: avd-cache
        uses: actions/cache@0057852bfaa89a56745cba8c7296529d2fc39830 # v4
        with:
          path: |
            ~/.android/avd/*
            ~/.android/adb*
          key: avd-${{ env.API_LEVEL }}-google_apis-x86_64

      # Boots once and saves a clean snapshot, before anything is installed.
      - name: Create AVD snapshot
        if: steps.avd-cache.outputs.cache-hit != 'true'
        uses: reactivecircus/android-emulator-runner@a421e43855164a8197daf9d8d40fe71c6996bb0d # v2.38.0
        with:
          api-level: ${{ env.API_LEVEL }}
          target: google_apis
          arch: x86_64
          force-avd-creation: false
          emulator-options: -no-window -gpu swiftshader_indirect -noaudio -no-boot-anim -camera-back none
          disable-animations: false
          script: echo "AVD snapshot created."

      # Each script line runs on its own. -no-snapshot-save keeps the cached
      # snapshot clean. The screen stays on so a sleeping display cannot stall
      # a flow; logcat is saved only when the flows fail.
      - name: Run integration flows
        uses: reactivecircus/android-emulator-runner@a421e43855164a8197daf9d8d40fe71c6996bb0d # v2.38.0
        with:
          api-level: ${{ env.API_LEVEL }}
          target: google_apis
          arch: x86_64
          force-avd-creation: false
          emulator-options: -no-snapshot-save -no-window -gpu swiftshader_indirect -noaudio -no-boot-anim -camera-back none
          disable-animations: true
          script: |
            adb shell svc power stayon true
            adb logcat -c
            flutter test integration_test/bedrock_test.dart --flavor dev -d emulator-5554 || (adb logcat -d > integration-logcat.txt; exit 1)

      - name: Upload logcat
        if: failure()
        uses: actions/upload-artifact@330a01c490aca151604b8cf639adc76d48f6c5d4 # v5
        with:
          name: integration-logcat
          path: integration-logcat.txt
          if-no-files-found: ignore
          retention-days: 7
```

- [ ] **Step 2: Check the file parses**

Run the same YAML check as Task 3 Step 3 on `.github/workflows/ci.yml`.
Expected: `OK` (or the documented by-eye fallback).

- [ ] **Step 3: Confirm the local command still works (optional, if an emulator is running)**

If `adb devices` lists `emulator-5554`, run:
`"$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe" -s emulator-5554 shell pm clear com.example.flutterbedrock.dev; flutter test integration_test/bedrock_test.dart --flavor dev -d emulator-5554`
Expected: all five flows pass. If no emulator is available, say so in the report; the PR run in Task 8 is the real check.

- [ ] **Step 4: Commit**

```bash
git checkout -- lib/l10n/generated 2>/dev/null || true
git add .github/workflows/ci.yml
git commit -m "ci: run the integration flows on an Android emulator" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: Docs and CHANGELOG

**Files:**
- Modify: `docs/testing.md`, `docs/contributing.md`, `docs/ci-cd.md`, `CHANGELOG.md`

**Interfaces:**
- Consumes: names from Tasks 1-6: tag `golden`, `goldenSkipReason`, `pumpScreenGolden`, `screen_cases.dart`, workflow `update-goldens.yml` and label `update-goldens`, artifact `updated-goldens`, jobs `integration` and `commits`, `tool/check_commits.dart`, hook `pre-push`.

- [ ] **Step 1: `docs/testing.md`**

Under `## Native smoke tests`, after the paragraph about what the tests cover, add:

```markdown
CI runs the same five flows on every pull request and push to `main`, on an Android API 35 emulator (the `integration` job, [CI/CD](ci-cd.md#integration--android-emulator)). Locally, clear a previous install first (`adb shell pm clear com.example.flutterbedrock.dev`): a leftover newer database fails the offline flow. Keep the emulator's screen on during the run.
```

Replace the whole `## Goldens` section with:

```markdown
## Goldens

Golden tests compare rendered pixels with committed PNGs. They run on **Linux only**, because wrapped text renders differently on Windows (the shared `AppEmptyState` images differ by about 1 %, with Flutter 3.41.6 and 3.44.6 alike). Elsewhere every golden test is reported as skipped with the reason "Goldens are compared on Linux CI only". Linux CI (the Flutter version in `.flutter-version`) is the reference.

- Golden tests live in files named `*_golden_test.dart`, carry `@Tags(['golden'])` and wrap their tests in `group(..., skip: goldenSkipReason)` (`test/goldens/golden_harness.dart`). `test/tool/golden_gate_test.dart` fails if one does not.
- They use flutter_test's FlutterTest font at DPR 1; `test/goldens/flutter_test_config.dart` allows 0.5 % of pixels to differ. Do not raise the tolerance to make a failure pass.
- `test/goldens/shared_widgets_golden_test.dart`: a few shared widgets, light and dark.
- `test/goldens/screens/screens_golden_test.dart`: whole screens through the real app, router and mock backend (`pumpScreenGolden`), on a 390 × 844 phone. Eight screens or states (login, Items list, empty and error, new item form, the form with validation errors, item detail, settings), each in `light`, `dark`, `text2x` (text scale 2, light), `ms` and `zh` (light): 40 images in `test/goldens/screens/goldens/`. The FlutterTest font draws every glyph as a box, so the locale variants catch length and overflow, not translations.
- `test/goldens/screens/screen_cases_test.dart` pumps the same 40 cases without comparing images, so overflow and errors are caught on every OS.

To add a screen, add a `ScreenCase` to `test/goldens/screens/screen_cases.dart`, then regenerate.

**Regenerating.** After an intended visual change, regenerate on Linux: add the `update-goldens` label to the pull request (or run the "Update goldens" workflow from the Actions tab). Download its `updated-goldens` artifact, unpack it into `test/goldens/`, look at the changed images, and commit them. On Linux you can also run `flutter test --no-pub --update-goldens --tags golden`. On a CI mismatch, the `golden-failures` artifact holds the diff images; for a single platform-only difference you may commit its `*_testImage.png` as the new golden. Golden images alone do not prove accessibility.
```

- [ ] **Step 2: `docs/contributing.md`**

Add a row to the hooks table after `commit-msg`:

```markdown
| `pre-push` | Only when the pushed commits change code (same paths as `pre-commit`; a branch deletion or a docs-only push skips it). Runs `flutter test --no-pub`. A new branch is compared from its merge-base with `origin/main`; if that cannot be found, the tests run. |
```

Replace the paragraph starting `The hooks live in .githooks/` with:

```markdown
The hooks live in `.githooks/` and run `tool/hooks.dart`; `install_hooks` points `core.hooksPath` at them, so updates (such as the new `pre-push`) arrive with `git pull`. Skip them once with `git commit --no-verify` or `git push --no-verify`, or set `BEDROCK_SKIP_HOOKS=1`. CI re-runs every check, so skipping a hook never lets a violation merge. CI's `commits` job checks every commit in a pull request and is stricter than the hook: `fixup!`, `squash!` and `amend!` commits fail too, because pull requests merge with a merge commit and every commit lands on `main`. Squash them before review (`git rebase -i --autosquash <base>`). The format check reads the file on disk, so a partially staged file is checked as it is in the working tree.
```

Replace the goldens bullet under "Before you open a pull request" with:

```markdown
- After an intended visual change, regenerate the goldens on Linux: add the `update-goldens` label to the pull request and commit the images from its artifact ([testing](testing.md#goldens)).
```

- [ ] **Step 3: `docs/ci-cd.md`**

In the pipeline map, add two lines under `├─ changelog`:

```
              ├─ commits     every commit is a Conventional Commit
              ├─ integration five flows on an Android API 35 emulator
```

and change `push to main ─── the same minus ios, but android builds a release AAB + APK` to `push to main ─── the same minus ios, changelog and commits; android builds a release AAB + APK`. Add a line after the tag block:

```
label update-goldens / manual ── update-goldens: regenerate goldens on Linux, upload them
```

Add sections after `### changelog`:

```markdown
### `commits` — Conventional Commits

Pull requests only. `dart run tool/check_commits.dart <base> <head>` checks every non-merge commit with the same rules as the `commit-msg` hook, plus one: `fixup!`, `squash!` and `amend!` commits fail, because the merge commit carries them onto `main`. Failing commits are listed in the log and the job summary.

### `integration` — Android emulator

Runs `flutter test integration_test/bedrock_test.dart --flavor dev -d emulator-5554` on an API 35 `google_apis` x86_64 emulator (`reactivecircus/android-emulator-runner`), on every pull request and push to `main`. The AVD snapshot is cached before the app is installed, so each run is a fresh install. On failure, the `integration-logcat` artifact holds the device log. To change the API level, edit `API_LEVEL` in the job; the cache key follows it.

### `update-goldens` (separate workflow)

`.github/workflows/update-goldens.yml` regenerates every golden on Linux and uploads them as `updated-goldens`. It runs when a pull request gets the `update-goldens` label, or from the Actions tab. It has read-only permissions and never commits ([testing](testing.md#goldens)).
```

In `## Running every CI check locally`, change `# once: pre-commit and commit-msg hooks` to `# once: pre-commit, commit-msg and pre-push hooks`, and add before the closing fence:

```bash
dart run tool/check_commits.dart origin/main HEAD   # what the commits job checks
flutter test integration_test/bedrock_test.dart --flavor dev -d <device-id>   # the integration job
```

- [ ] **Step 4: `CHANGELOG.md`**

Get the time: `TZ=Asia/Kuala_Lumpur date '+%Y-%m-%d %H:%M'`. Add under the intro, above the native flavors entry:

```markdown
## <YYYY-MM-DD HH:MM> — Test and CI hardening

- Added: CI runs the five integration flows on an Android API 35 emulator on every pull request and push to `main` (`integration` job; logcat artifact on failure).
- Added: 40 whole-screen goldens (eight screens or states, light, dark, text scale 2, Malay and Chinese) through the real app and router (`test/goldens/screens/`), plus a smoke test that pumps the same cases on every OS.
- Added: the `commits` CI job (`tool/check_commits.dart`) fails a pull request with a commit that is not a Conventional Commit, including `fixup!`, `squash!` and `amend!` commits.
- Added: a `pre-push` hook that runs `flutter test` when the pushed commits change code. Existing installs get it on the next pull.
- Added: the `update-goldens` workflow regenerates goldens on Linux (pull request label `update-goldens`, or run manually).
- Changed: golden tests run on Linux only and skip elsewhere, so `flutter test` on Windows is green; they are tagged `golden` (`dart_test.yaml`).
- Removed: the unused `test/screenshots/screenshot_util.dart`.
```

- [ ] **Step 5: Check the docs**

Run: `flutter test --no-pub test/tool/docs_rulebook_test.dart` and `dart run tool/check_rulebook.dart`
Expected: PASS (the rulebook is unchanged). Check every new relative link points at an existing heading: `#integration--android-emulator` must match the heading `### \`integration\` — Android emulator` (GitHub drops the backticks and the em dash, giving `integration--android-emulator`); `testing.md#goldens` must match `## Goldens`.

- [ ] **Step 6: Commit**

```bash
git add docs/testing.md docs/contributing.md docs/ci-cd.md CHANGELOG.md
git commit -m "docs: describe the emulator job, screen goldens, commit check and pre-push" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: Pull request, golden baseline, failure proofs (needs the owner's go-ahead)

This task is done by the controlling session, not a subagent, because every step touches GitHub.

**Files:**
- Create: the 40 PNGs in `test/goldens/screens/goldens/` (from CI)
- Modify (only if needed): `docs/superpowers/specs/2026-12-07-test-and-ci-hardening-design.md` (amendments)

- [ ] **Step 1: Run the full local verification**

```bash
dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver
flutter analyze --fatal-infos --fatal-warnings
dart run tool/check_architecture.dart
dart run tool/check_native_config.dart
dart run tool/check_design_tokens.dart
dart run tool/check_material_icons.dart
flutter test --no-pub
dart run tool/check_commits.dart origin/main HEAD
```

Expected: all clean; `flutter test` green with goldens skipped.

- [ ] **Step 2: Ask the owner**

Ask for the go-ahead to: push `feat/test-ci-hardening` (it also carries the unpushed roadmap commits `b764216` and `2c0b1d8` from `main`); open the pull request; add the `update-goldens` label; and open two throwaway draft pull requests against the feature branch for the failure proofs. Stop until the answer is yes.

- [ ] **Step 3: Push and open the pull request**

`git push -u origin feat/test-ci-hardening` (the new pre-push hook runs the suite first). Open the PR with `gh pr create --base main` and a body that summarizes the spec and ends with the Claude Code attribution line. Expect `verify` to fail on the 40 missing screen goldens until Step 4; every other job should pass.

- [ ] **Step 4: Golden baseline**

`gh label create update-goldens --description "Regenerate goldens on Linux" --color BFD4F2` (skip if it exists), then `gh pr edit --add-label update-goldens`. When the run finishes, `gh run download <run-id> -n updated-goldens -D test/goldens`. Look at several images (light, dark, text2x, zh) with the Read tool. Check that the shared-widget goldens did not change (`git status`; if they changed, investigate before committing). Commit only `test/goldens/screens/goldens/*.png`: `test: add the Linux screen golden baseline`. Remove the label, push, and confirm `verify` is green.

- [ ] **Step 5: Emulator job result**

Confirm `Integration flows (Android emulator)` is green and note its duration. If API 35 does not boot reliably (timeouts across two runs), switch `API_LEVEL` to 34, record it as a spec amendment, commit `ci: run the emulator job on API 34`, and update the docs that say 35.

- [ ] **Step 6: Failure proofs**

From the feature branch head:
1. `git switch -c proof/broken-flow`, change one expected string in `integration_test/bedrock_test.dart` (for example the `'Desk lamp'` expectation in the first flow), commit `test: prove the emulator job fails`, push, `gh pr create --draft --base feat/test-ci-hardening`. Confirm `integration` goes red.
2. `git switch feat/test-ci-hardening && git switch -c proof/bad-commit`, make an empty commit with `git commit --allow-empty --no-verify -m "bad commit message"` (the only place `--no-verify` is allowed: it proves CI catches what the hook would have stopped), push, open a draft PR against the feature branch. Confirm `commits` goes red and its summary names the commit.
3. Close both PRs and delete both branches, locally and on origin. Record the two run URLs for the final report.

Spec amendment: the spec says the throwaway commits are "dropped from the branch before merge"; doing them on separate throwaway branches meets that without force-pushing the feature branch. Add one line saying so to the spec's section 5.

- [ ] **Step 7: Hand back**

All checks on the PR green. Report to the owner, and continue with the final whole-branch review (subagent-driven-development's last step) before any merge decision.

- [ ] **Step 8: After the merge (owner's call)**

On `main`, update `docs/superpowers/2026-12-07-production-readiness-roadmap.md`: the Status log row for sub-project 2 (Done, PR number, spec and plan links, date), the header status line (next: sub-project 8), and a carry-forward entry for sub-project 2. That entry tells sub-project 8 to reuse `pumpScreenGolden`, the `golden` tag, `goldenSkipReason`, the `*_golden_test.dart` naming that `golden_gate_test` enforces, and the `update-goldens` workflow if stories drive goldens; and records the emulator API level, the job's duration, and the Build iOS-on-main question (out of scope here).
