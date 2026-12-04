# Contributor Workflow Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Committed git hooks installed by one command, a rulebook whose "Enforced by" references are checked by a test, three missing guide pages, a CI coverage floor, an unused-ARB-key test, a wider design-token guard, and a small cross-platform golden suite.

**Architecture:** Every new check is a plain Dart file under `tool/` with pure, unit-tested functions plus a thin `main`, following the existing `check_*.dart` pattern. Hooks are two-line `sh` scripts in `.githooks/` that hand off to `tool/hooks.dart`. The rulebook guard and the unused-ARB check run inside the normal `flutter test`, so CI needs no new jobs. Only `ci.yml`'s coverage step and a golden-failure artifact step change.

**Tech Stack:** Flutter 3.44.6 / Dart 3.12 on CI (the local SDK is 3.41.6), flutter_test, very_good_analysis, git (2.x, in `sh` via Git for Windows locally).

**Spec:** `docs/superpowers/specs/2026-12-03-contributor-workflow-design.md` (read it with this plan).

## Global Constraints

- Branch `feat/contributor-workflow` (already created; the spec is committed on it as `c0a0049`).
- Never push, open a PR or merge without the owner's explicit go-ahead.
- **Local toolchain hazard:**
  - Never run `flutter analyze`, `flutter pub get`, or `flutter test` without `--no-pub`; they rewrite `pubspec.lock`.
  - Use `flutter test --no-pub …` and `dart analyze --fatal-infos --fatal-warnings`.
  - If `pubspec.lock` changes anyway: `git checkout pubspec.lock`, then `touch .dart_tool/package_config.json .dart_tool/package_graph.json`.
- After every `flutter gen-l10n`, check that `git status --short pubspec.lock` is clean.
- Format only the files you touched: `dart format <files>`.
  - Never `dart format lib`.
  - Never format `lib/core/config/flavor.dart` or `lib/core/notifications/push_notification_service.dart`.
- Never run `tool/verify_generators.dart` locally (it only passes on CI's 3.44.6). No template changes are planned.
- The only expected local analyzer finding is the known 3.41 `unnecessary_import` info in `app_page_transitions_theme.dart`. Anything else is yours to fix.
- That same info makes `dart analyze --fatal-infos` exit non-zero **locally**, so the pre-commit hook's analyze step fails on this machine until Flutter is upgraded to 3.44.6. Do not install the hooks in this repo before Task 8, and uninstall them at the end of Task 8.
- No new dependencies. No version changes.
- Every user-facing string goes in `lib/l10n/app_en.arb`, `app_ms.arb` and `app_zh.arb`, then `flutter gen-l10n`. Generated l10n files are committed.
- `lib/core` must not import `features`, `demo` or `catalog`; run `dart run tool/check_architecture.dart`.
- Commit after each task with a Conventional Commit message ending in:
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`

---

## File map

| File | Task | Responsibility |
| --- | --- | --- |
| `tool/check_design_tokens.dart` | 1 | + font size, icon size, animation duration rules |
| `test/tool/design_tokens_test.dart` | 1 | cases for the new rules |
| `test/l10n_test.dart` | 2 | unused-key case |
| `lib/l10n/app_{en,ms,zh}.arb`, `lib/l10n/generated/*` | 2 | 38 unused keys removed |
| `tool/check_coverage.dart` (new) | 3 | lcov summary and floor |
| `test/tool/check_coverage_test.dart` (new) | 3 | tests |
| `.github/workflows/ci.yml` | 3, 5 | coverage floor step, golden-failure artifact |
| `tool/hooks.dart` (new) | 4 | pre-commit and commit-msg logic |
| `tool/install_hooks.dart` (new) | 4 | sets or unsets `core.hooksPath` |
| `.githooks/pre-commit`, `.githooks/commit-msg` (new) | 4 | `sh` shims |
| `tool/doctor.dart` | 4 | git-hooks check |
| `tool/setup_project.dart` | 4 | prints the install command |
| `test/tool/hooks_test.dart` (new) | 4 | tests |
| `test/goldens/flutter_test_config.dart` (new) | 5 | tolerant comparator |
| `test/goldens/golden_harness.dart` (new) | 5 | `pumpGolden` |
| `test/goldens/shared_widgets_golden_test.dart` (new) | 5 | ten goldens |
| `test/goldens/goldens/*.png` (new) | 5 | images |
| `.gitignore` | 5 | ignore `test/goldens/failures/` |
| `tool/check_rulebook.dart` (new) | 6 | rulebook parser and tree check |
| `test/tool/docs_rulebook_test.dart` (new) | 6 | guard |
| `docs/rules/{styling,widgets,icons,forms,architecture,localization}.md` (new) | 6 | rule pages |
| `docs/README.md`, `CLAUDE.md` | 6, 7 | index and pointers |
| `docs/contributing.md`, `docs/security.md`, `docs/forms.md` (new) | 7 | guides |
| `docs/ui-conventions.md`, `docs/testing.md`, `docs/customization.md`, `docs/ci-cd.md`, `.github/pull_request_template.md` | 7 | links and updates |
| `CHANGELOG.md`, `docs/superpowers/2026-12-01-react-gap-roadmap.md` | 8 | entry, status |

Note on the spec: the rulebook parser lives in `tool/check_rulebook.dart` (the repo pattern: logic in `tool/`, test in `test/tool/`), and `test/tool/docs_rulebook_test.dart` is the guard the spec names. The pre-commit format list mirrors CI's `dart format` roots (`lib test tool integration_test test_driver`), so `packages/` is never format-checked, exactly as on CI. The duration rule also covers `reverseTransitionDuration` (the `PageRouteBuilder` sibling of `transitionDuration`).

---

### Task 1: Token guard: font sizes, icon sizes, animation durations

**Files:**
- Modify: `tool/check_design_tokens.dart`
- Test: `test/tool/design_tokens_test.dart`

**Interfaces:**
- Produces:
  - `Map<int, String> parseDurationScale(String source)`
  - `tokenViolations(String file, String source, {required Map<double, String> spacing, required Map<double, String> radius, required Map<double, String> iconSizes, required Map<int, String> durations})`
  - Test names that Task 6 cites verbatim: `a numeric fontSize`, `a numeric icon size and names the token`, `an animation Duration literal`.

- [ ] **Step 1: Write the failing tests**

In `test/tool/design_tokens_test.dart`, replace the `scan` helper and its two scale maps' neighbourhood with:

```dart
  final iconSizes = <double, String>{
    14: 'xs',
    18: 'sm',
    24: 'md',
    32: 'lg',
    48: 'xl',
    64: 'xxl',
  };
  final durations = <int, String>{
    100: 'micro',
    150: 'fast',
    250: 'normal',
    400: 'moderate',
    600: 'slow',
  };
  List<String> scan(String source) => tokenViolations(
    'lib/features/demo/demo.dart',
    source,
    spacing: spacing,
    radius: radius,
    iconSizes: iconSizes,
    durations: durations,
  );
```

After the `parses a token scale from source` test, add:

```dart
  test('parses a duration scale from source', () {
    const source = '''
abstract final class AppDuration {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration slow = Duration(milliseconds: 600);
}
''';
    expect(parseDurationScale(source), {150: 'fast', 600: 'slow'});
  });
```

Inside `group('flags', ...)`, after `a token-ok marker without a reason`, add:

```dart
    test('a numeric fontSize', () {
      expect(scan('TextStyle(fontSize: 14)'), [
        'lib/features/demo/demo.dart:1: fontSize uses 14; use an '
            'AppTextStyles / Theme.of(context).textTheme style',
      ]);
    });

    test('a numeric icon size and names the token', () {
      expect(scan('AppIcon(AppIcons.home, size: 24)'), [
        'lib/features/demo/demo.dart:1: AppIcon size uses 24; '
            'use AppIconSize.md',
      ]);
      expect(
        scan('AppIcon(\n  AppIcons.home,\n  size: 20,\n)').single,
        startsWith(
          'lib/features/demo/demo.dart:3: AppIcon size uses 20, which is '
          'not on the AppIconSize scale (xs 14, sm 18, md 24',
        ),
      );
      expect(
        scan('IconButton(iconSize: 20, onPressed: null, icon: x)').single,
        contains('iconSize uses 20, which is not on the AppIconSize scale'),
      );
    });

    test('an animation Duration literal', () {
      expect(
        scan(
          'AnimatedOpacity(duration: const Duration(milliseconds: 250), '
          'opacity: 1)',
        ),
        [
          'lib/features/demo/demo.dart:1: duration uses a Duration literal; '
              'use AppDuration.normal',
        ],
      );
      expect(
        scan(
          'AnimatedSwitcher(\n  reverseDuration: Duration(milliseconds: 90),\n)',
        ).single,
        startsWith(
          'lib/features/demo/demo.dart:2: reverseDuration uses a Duration '
          'literal that is not on the AppDuration scale (micro 100ms',
        ),
      );
      expect(
        scan('PageRouteBuilder(transitionDuration: Duration(seconds: 1))'),
        hasLength(1),
      );
    });
```

In `group('allows', ...)`'s list, replace the entry
`'const SizedBox(child: Text("x", style: TextStyle(fontSize: 14)))',`
with `'const SizedBox(child: Text("x", maxLines: 14))',` (it tests that non-size SizedBox arguments pass; the old form now violates the font-size rule). Then append these entries to the list:

```dart
      'TextStyle(fontSize: base.fontSize! * 1.2)',
      'AppIcon(AppIcons.home, size: AppIconSize.md)',
      'AppIcon(icon!, size: iconSize)',
      'AppAvatar(size: 40)',
      'AnimatedOpacity(duration: AppDuration.fast, opacity: 1)',
      'AnimatedOpacity(duration: Duration.zero, opacity: 1)',
      'AppSearchBar(debounce: const Duration(milliseconds: 300))',
      'Future<void>.delayed(const Duration(seconds: 2))',
      'RetryInterceptor(baseDelay: const Duration(milliseconds: 400))',
      '/// AppIcon(AppIcons.notification, size: 20)',
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `flutter test --no-pub test/tool/design_tokens_test.dart`
Expected: FAIL to compile. `iconSizes`/`durations` are not parameters of `tokenViolations`, and `parseDurationScale` is undefined.

- [ ] **Step 3: Implement**

In `tool/check_design_tokens.dart`:

1. Change the file's header comment to:

```dart
// Enforces the design-token rules (docs/rules/styling.md): spacing, radius,
// colours, font sizes, icon sizes and animation durations in `lib/` come
// from `AppSpacing`, `AppRadius`, `context.appColors`, `AppTextStyles`,
// `AppIconSize` and `AppDuration`, not literals. A line is exempt when it, or
// the line directly above it, carries `// token-ok: <reason>`.
```

2. Below `final _identifierChar = ...;` add:

```dart
final _fontSize = RegExp(
  r'(?<![\w.$])fontSize\s*:\s*(\d+(?:\.\d+)?)(?![\w.])',
);
final _iconSizeParameter = RegExp(
  r'(?<![\w.$])iconSize\s*:\s*(\d+(?:\.\d+)?)(?![\w.])',
);
final _iconCall = RegExp(r'(?<![\w.$])(AppIcon|Icon)\s*\(');
final _iconSizeArgument = RegExp(r'^\s*size\s*:\s*(\d+(?:\.\d+)?)(?![\w.])');
final _durationParameter = RegExp(
  r'(?<![\w.$])(duration|reverseDuration|transitionDuration|'
  r'reverseTransitionDuration)\s*:\s*(?:const\s+)?Duration\s*\(',
);
final _durationValue = RegExp(
  r'^\s*(milliseconds|seconds)\s*:\s*(\d+)\s*,?\s*$',
);
final _durationEntry = RegExp(
  r'static const Duration (\w+) = Duration\(milliseconds: (\d+)\);',
);
```

3. After `parseTokenScale`, add:

```dart
/// Reads `static const Duration name = Duration(milliseconds: n);` entries:
/// milliseconds → name.
Map<int, String> parseDurationScale(String source) => {
  for (final match in _durationEntry.allMatches(source))
    int.parse(match.group(2)!): match.group(1)!,
};

/// The milliseconds of a `Duration(...)` argument list that holds exactly one
/// `milliseconds:` or `seconds:` literal, else null.
int? _milliseconds(String arguments) {
  final match = _durationValue.firstMatch(arguments);
  if (match == null) return null;
  final value = int.parse(match.group(2)!);
  return match.group(1) == 'seconds' ? value * 1000 : value;
}

String _describeDurations(Map<int, String> scale) => scale.entries
    .map((entry) => '${entry.value} ${entry.key}ms')
    .join(', ');
```

4. Change `tokenViolations`'s signature to add the two required parameters:

```dart
List<String> tokenViolations(
  String file,
  String source, {
  required Map<double, String> spacing,
  required Map<double, String> radius,
  required Map<double, String> iconSizes,
  required Map<int, String> durations,
}) {
```

5. In `tokenViolations`, after the raw-colour loop and before `return violations;`, add:

```dart
  for (final match in _fontSize.allMatches(code)) {
    final literal = match.group(1)!;
    if (double.parse(literal) == 0) continue;
    report(
      match.start,
      'fontSize uses $literal; use an AppTextStyles / '
      'Theme.of(context).textTheme style',
    );
  }

  void reportIconSize(String label, String literal, int offset) {
    final value = double.parse(literal);
    if (value == 0) return;
    final token = iconSizes[value];
    report(
      offset,
      token != null
          ? '$label uses $literal; use AppIconSize.$token'
          : '$label uses $literal, which is not on the AppIconSize scale '
                '(${_describe(iconSizes)}); add a token or justify it with '
                '// token-ok: <reason>',
    );
  }

  for (final match in _iconCall.allMatches(code)) {
    final name = match.group(1)!;
    final open = match.end - 1;
    final close = _matchingParen(code, open);
    for (final argument in _arguments(code, open, close)) {
      final size = _iconSizeArgument.firstMatch(argument.text);
      if (size == null) continue;
      reportIconSize(
        '$name size',
        size.group(1)!,
        argument.offset + argument.text.indexOf('size'),
      );
    }
  }
  for (final match in _iconSizeParameter.allMatches(code)) {
    reportIconSize('iconSize', match.group(1)!, match.start);
  }

  for (final match in _durationParameter.allMatches(code)) {
    final parameter = match.group(1)!;
    final open = match.end - 1;
    final close = _matchingParen(code, open);
    final milliseconds = _milliseconds(code.substring(open + 1, close));
    if (milliseconds == 0) continue;
    final token = milliseconds == null ? null : durations[milliseconds];
    report(
      match.start,
      token != null
          ? '$parameter uses a Duration literal; use AppDuration.$token'
          : '$parameter uses a Duration literal that is not on the '
                'AppDuration scale (${_describeDurations(durations)}); add a '
                'token or justify it with // token-ok: <reason>',
    );
  }
```

6. In `scanTree`, after reading `radius`, add:

```dart
  final iconSizes = parseTokenScale(
    read('lib/shared/theme/resources/app_icon_size.dart'),
  );
  final durations = parseDurationScale(
    read('lib/shared/theme/resources/app_duration.dart'),
  );
```

and pass `iconSizes: iconSizes, durations: durations,` to `tokenViolations`.

7. In `main`, change the two messages to:

```dart
    stdout.writeln(
      'Design tokens clean: no raw spacing, radius, colours, font sizes, '
      'icon sizes or animation durations.',
    );
```

and `'See docs/rules/styling.md.'` in place of `'See docs/ui-conventions.md.'`.

- [ ] **Step 4: Run the tests to verify they pass**

Run: `flutter test --no-pub test/tool/design_tokens_test.dart`
Expected: PASS. That includes `lib/ has no design-token violations`; the tree was checked clean on 2026-12-03.

Run: `dart run tool/check_design_tokens.dart`
Expected: `Design tokens clean: no raw spacing, radius, colours, font sizes, icon sizes or animation durations.`

- [ ] **Step 5: Format, analyze, commit**

```bash
dart format tool/check_design_tokens.dart test/tool/design_tokens_test.dart
dart analyze --fatal-infos --fatal-warnings
git add tool/check_design_tokens.dart test/tool/design_tokens_test.dart
git commit -m "feat(tool): token guard covers font sizes, icon sizes and animation durations" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Unused ARB keys fail a test; delete today's unused keys

**Files:**
- Modify: `test/l10n_test.dart`
- Modify: `lib/l10n/app_en.arb`, `lib/l10n/app_ms.arb`, `lib/l10n/app_zh.arb`
- Regenerate: `lib/l10n/generated/*`

**Interfaces:**
- Produces: the test name `every app_en.arb key is used in lib/` (Task 6 cites it verbatim), and the existing name `every ARB file has the same message keys as app_en.arb`.

- [ ] **Step 1: Write the failing test**

In `test/l10n_test.dart`, move the `keysOf` helper out of the parity test to top level (delete the local copy inside that test):

```dart
/// Message keys of an ARB file (metadata `@` keys excluded).
Set<String> keysOf(File file) =>
    (jsonDecode(file.readAsStringSync()) as Map<String, dynamic>).keys
        .where((key) => !key.startsWith('@'))
        .toSet();

/// Keys reached only indirectly (never as `.key` in Dart source). Every entry
/// needs a comment naming where it is used. Expected to stay empty.
const _dynamicKeys = <String>{};
```

At the end of `main`, add:

```dart
  test('every app_en.arb key is used in lib/', () {
    final source = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (file) =>
              file.path.endsWith('.dart') &&
              !file.path.replaceAll(r'\', '/').contains('lib/l10n/generated/'),
        )
        .map((file) => file.readAsStringSync())
        .join('\n');
    final unused =
        keysOf(File('lib/l10n/app_en.arb'))
            .where(
              (key) =>
                  !_dynamicKeys.contains(key) &&
                  !RegExp('\\.${RegExp.escape(key)}\\b').hasMatch(source),
            )
            .toList()
          ..sort();
    expect(
      unused,
      isEmpty,
      reason:
          'Unused ARB keys. Delete them (and their @ metadata) from every '
          'lib/l10n/app_*.arb, then run flutter gen-l10n: ${unused.join(', ')}',
    );
  });
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `flutter test --no-pub test/l10n_test.dart`
Expected: FAIL on `every app_en.arb key is used in lib/`, listing exactly these 38 keys (measured 2026-12-03):

`authBackToLogin, biometricReason, chatEmojiEmpty, chatEmojiSearchHint, chatEmojiTooltip, chatGifTooltip, fontSystemDefault, forgotEmailHelper, forgotSend, forgotSubtitle, forgotTitle, leaveAttachmentsLabel, loginBiometricNoCredentials, loginBiometricUnavailable, loginEmailHelper, loginForgotPassword, loginUseBiometric, loginWelcomeSubtitle, mediaPickerEmpty, mediaPickerRemove, otpResendCode, otpResendIn, otpSent, otpSubtitle, otpTitle, otpVerify, resetConfirmHelper, resetConfirmPassword, resetNewPassword, resetNewPasswordHelper, resetSubmit, resetSubtitle, resetSuccess, resetTitle, settingsFont, validatorPasswordTooShort, validatorPasswordsDoNotMatch, validatorRequired`

If the list differs, stop and report the difference before deleting anything.

- [ ] **Step 3: Confirm nothing outside `lib/` uses them**

Run:

```bash
for k in authBackToLogin biometricReason chatEmojiEmpty chatEmojiSearchHint chatEmojiTooltip chatGifTooltip fontSystemDefault forgotEmailHelper forgotSend forgotSubtitle forgotTitle leaveAttachmentsLabel loginBiometricNoCredentials loginBiometricUnavailable loginEmailHelper loginForgotPassword loginUseBiometric loginWelcomeSubtitle mediaPickerEmpty mediaPickerRemove otpResendCode otpResendIn otpSent otpSubtitle otpTitle otpVerify resetConfirmHelper resetConfirmPassword resetNewPassword resetNewPasswordHelper resetSubmit resetSubtitle resetSuccess resetTitle settingsFont validatorPasswordTooShort validatorPasswordsDoNotMatch validatorRequired; do grep -rlw "$k" test integration_test tool docs packages 2>/dev/null; done
```

Expected: no output.

- [ ] **Step 4: Delete the keys from all three ARBs**

The ARB files are exactly `json.dumps(indent=2, ensure_ascii=False)` plus a trailing newline (checked 2026-12-03), so this rewrite changes only the removed lines. Save the following as `<scratchpad>/drop_arb_keys.py` (outside the repo):

```python
import json, sys
keys = set(sys.argv[2:])
path = sys.argv[1]
data = json.load(open(path, encoding="utf8"))
out = {k: v for k, v in data.items() if k not in keys and not (k.startswith("@") and k[1:] in keys)}
open(path, "w", encoding="utf8", newline="\n").write(json.dumps(out, indent=2, ensure_ascii=False) + "\n")
```

Run it once per ARB with the 38 keys from Step 2:

```bash
KEYS="authBackToLogin biometricReason chatEmojiEmpty chatEmojiSearchHint chatEmojiTooltip chatGifTooltip fontSystemDefault forgotEmailHelper forgotSend forgotSubtitle forgotTitle leaveAttachmentsLabel loginBiometricNoCredentials loginBiometricUnavailable loginEmailHelper loginForgotPassword loginUseBiometric loginWelcomeSubtitle mediaPickerEmpty mediaPickerRemove otpResendCode otpResendIn otpSent otpSubtitle otpTitle otpVerify resetConfirmHelper resetConfirmPassword resetNewPassword resetNewPasswordHelper resetSubmit resetSubtitle resetSuccess resetTitle settingsFont validatorPasswordTooShort validatorPasswordsDoNotMatch validatorRequired"
for f in lib/l10n/app_en.arb lib/l10n/app_ms.arb lib/l10n/app_zh.arb; do python "<scratchpad>/drop_arb_keys.py" "$f" $KEYS; done
git diff --stat lib/l10n
```

Expected: only deletions in the three ARB files (`git diff --numstat lib/l10n` shows `0` in the added column for each).

- [ ] **Step 5: Regenerate and run the tests**

```bash
flutter gen-l10n
git status --short pubspec.lock
flutter test --no-pub test/l10n_test.dart
```

Expected: `pubspec.lock` clean; all l10n tests PASS (parity still holds).

- [ ] **Step 6: Analyze and commit**

```bash
dart analyze --fatal-infos --fatal-warnings
dart format test/l10n_test.dart
git add test/l10n_test.dart lib/l10n
git commit -m "test(l10n): fail on unused ARB keys; remove 38 unused keys" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Coverage floor

**Files:**
- Create: `tool/check_coverage.dart`
- Test: `test/tool/check_coverage_test.dart`
- Modify: `.github/workflows/ci.yml` (the `Coverage summary` step in the `verify` job)

**Interfaces:**
- Produces:
  - `class CoverageSummary { final int hit; final int total; double get percent; }`
  - `bool isGeneratedSource(String path)`
  - `CoverageSummary summarizeLcov(String lcov)`
  - `String describeCoverage(CoverageSummary summary)`
  - `int coverageExitCode(CoverageSummary summary, double? minimum)`
  - `int checkCoverageFile(String path, {double? minimum, required StringSink out, required StringSink err})`
  - CLI: `dart run tool/check_coverage.dart [--min <percent>] [<lcov path>]`

- [ ] **Step 1: Write the failing tests**

Create `test/tool/check_coverage_test.dart`:

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_coverage.dart';

const _lcov = r'''
SF:lib/a.dart
DA:1,1
DA:2,0
DA:3,5
end_of_record
SF:lib/a.g.dart
DA:1,0
end_of_record
SF:C:\repo\lib\l10n\generated\app_localizations.dart
DA:1,0
end_of_record
SF:lib/b.freezed.dart
DA:1,0
DA:2,0
end_of_record
''';

void main() {
  test('generated sources are recognised on any path style', () {
    expect(isGeneratedSource('lib/core/storage/app_database.g.dart'), isTrue);
    expect(isGeneratedSource('lib/x.freezed.dart'), isTrue);
    expect(
      isGeneratedSource(r'C:\repo\lib\l10n\generated\app_localizations.dart'),
      isTrue,
    );
    expect(
      isGeneratedSource('/home/runner/work/x/lib/l10n/generated/a.dart'),
      isTrue,
    );
    expect(isGeneratedSource('lib/features/items/items_screen.dart'), isFalse);
  });

  test('summarizes handwritten lines only', () {
    final summary = summarizeLcov(_lcov);
    expect(summary.hit, 2);
    expect(summary.total, 3);
    expect(
      describeCoverage(summary),
      'Coverage: 66.7% (2/3 lines, generated code excluded)',
    );
  });

  test('the floor compares the unrounded percentage', () {
    final summary = summarizeLcov(_lcov); // 66.666…%
    expect(coverageExitCode(summary, null), 0);
    expect(coverageExitCode(summary, 66), 0);
    expect(coverageExitCode(summary, 66.7), 1);
    expect(coverageExitCode(const CoverageSummary(3, 4), 75), 0);
  });

  test('an empty report fails', () {
    expect(coverageExitCode(summarizeLcov(''), null), 1);
  });

  test('a missing file fails with a clear message', () {
    final out = StringBuffer();
    final err = StringBuffer();
    final code = checkCoverageFile(
      '${Directory.systemTemp.path}/bedrock-no-such-lcov.info',
      out: out,
      err: err,
    );
    expect(code, 1);
    expect(err.toString(), contains('flutter test --coverage'));
  });

  test('below the floor fails and says so', () {
    final dir = Directory.systemTemp.createTempSync('bedrock-coverage-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/lcov.info')..writeAsStringSync(_lcov);
    final out = StringBuffer();
    final err = StringBuffer();
    expect(checkCoverageFile(file.path, minimum: 75, out: out, err: err), 1);
    expect(out.toString(), contains('Coverage: 66.7%'));
    expect(err.toString(), contains('below the 75.0% floor'));
  });
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `flutter test --no-pub test/tool/check_coverage_test.dart`
Expected: FAIL to compile (`tool/check_coverage.dart` does not exist).

- [ ] **Step 3: Implement `tool/check_coverage.dart`**

```dart
import 'dart:convert';
import 'dart:io';

// Line coverage of handwritten code, from an lcov report, with an optional
// floor. Generated code (*.g.dart, *.freezed.dart, lib/l10n/generated/) is
// excluded so codegen cannot move the number either way.
//
// Usage:
//   flutter test --coverage
//   dart run tool/check_coverage.dart [--min <percent>] [<lcov path>]
//
// Exits 1 when the report is missing or empty, or below --min.

/// Hit and total instrumented lines.
class CoverageSummary {
  const CoverageSummary(this.hit, this.total);

  final int hit;
  final int total;

  double get percent => total == 0 ? 0 : 100 * hit / total;
}

/// Whether [path] (any separator style, relative or absolute) is generated.
bool isGeneratedSource(String path) {
  final normalized = '/${path.replaceAll(r'\', '/')}';
  return normalized.endsWith('.g.dart') ||
      normalized.endsWith('.freezed.dart') ||
      normalized.contains('/lib/l10n/generated/');
}

/// Sums `DA:` records of non-generated `SF:` sections.
CoverageSummary summarizeLcov(String lcov) {
  var hit = 0;
  var total = 0;
  var skip = false;
  for (final raw in const LineSplitter().convert(lcov)) {
    final line = raw.trim();
    if (line.startsWith('SF:')) {
      skip = isGeneratedSource(line.substring(3));
    } else if (line == 'end_of_record') {
      skip = false;
    } else if (line.startsWith('DA:') && !skip) {
      final parts = line.substring(3).split(',');
      if (parts.length < 2) continue;
      total++;
      if ((int.tryParse(parts[1]) ?? 0) > 0) hit++;
    }
  }
  return CoverageSummary(hit, total);
}

String describeCoverage(CoverageSummary summary) =>
    'Coverage: ${summary.percent.toStringAsFixed(1)}% '
    '(${summary.hit}/${summary.total} lines, generated code excluded)';

/// 0 when [summary] is non-empty and at or above [minimum] (null: no floor).
int coverageExitCode(CoverageSummary summary, double? minimum) {
  if (summary.total == 0) return 1;
  if (minimum != null && summary.percent < minimum) return 1;
  return 0;
}

/// Reads [path], prints the summary to [out], explains failures on [err].
int checkCoverageFile(
  String path, {
  double? minimum,
  required StringSink out,
  required StringSink err,
}) {
  final file = File(path);
  if (!file.existsSync()) {
    err.writeln('No coverage report at $path. Run flutter test --coverage.');
    return 1;
  }
  final summary = summarizeLcov(file.readAsStringSync());
  if (summary.total == 0) {
    err.writeln('$path has no instrumented lines.');
    return 1;
  }
  out.writeln(describeCoverage(summary));
  final code = coverageExitCode(summary, minimum);
  if (code != 0) {
    err.writeln(
      'Coverage ${summary.percent.toStringAsFixed(1)}% is below the '
      '${minimum!.toStringAsFixed(1)}% floor. Add tests for the code you '
      'changed (see docs/testing.md).',
    );
  }
  return code;
}

void main(List<String> args) {
  double? minimum;
  var path = 'coverage/lcov.info';
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--min' && i + 1 < args.length) {
      minimum = double.parse(args[++i]);
    } else {
      path = args[i];
    }
  }
  final out = StringBuffer();
  exitCode = checkCoverageFile(path, minimum: minimum, out: out, err: stderr);
  stdout.write(out);
  final summaryFile = Platform.environment['GITHUB_STEP_SUMMARY'];
  if (summaryFile != null && out.isNotEmpty) {
    File(
      summaryFile,
    ).writeAsStringSync('### ${out.toString().trim()}\n', mode: FileMode.append);
  }
}
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `flutter test --no-pub test/tool/check_coverage_test.dart`
Expected: PASS.

- [ ] **Step 5: Check the real figure**

```bash
flutter test --no-pub --coverage
dart run tool/check_coverage.dart --min 75
git status --short
```

Expected: about `Coverage: 78.0% (… lines, generated code excluded)` and exit 0. If it is below 76%, stop and report the figure, because the agreed 75% floor would then be too tight. `coverage/` is already git-ignored (`git status --short` shows nothing new). If it is not, remove `coverage/` and add `coverage/` to `.gitignore` in this task.

- [ ] **Step 6: Swap the CI step**

In `.github/workflows/ci.yml`, job `verify`, replace the whole `- name: Coverage summary` step (its `if: always()` and the shell block) with:

```yaml
      # Handwritten-code line coverage (generated code excluded), written to
      # the job summary, and a floor. Lower --min only deliberately
      # (docs/customization.md).
      - name: Coverage floor
        run: dart run tool/check_coverage.dart --min 75
```

- [ ] **Step 7: Format, analyze, commit**

```bash
dart format tool/check_coverage.dart test/tool/check_coverage_test.dart
dart analyze --fatal-infos --fatal-warnings
git add tool/check_coverage.dart test/tool/check_coverage_test.dart .github/workflows/ci.yml .gitignore
git commit -m "ci: fail below 75% handwritten-code line coverage" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Git hooks

**Files:**
- Create: `tool/hooks.dart`, `tool/install_hooks.dart`, `.githooks/pre-commit`, `.githooks/commit-msg`
- Modify: `tool/doctor.dart`, `tool/setup_project.dart`
- Test: `test/tool/hooks_test.dart`

**Interfaces:**
- Produces:
  - `tool/hooks.dart`:
    - `const conventionalTypes`
    - `String? commitMessageProblem(String message)`
    - `bool isCodePath(String path)`
    - `bool isGeneratedDart(String path)`
    - `List<String> formatTargets(Iterable<String> staged)`
    - `typedef HookStep = ({String label, String executable, List<String> arguments, String fix})`
    - `List<HookStep> preCommitSteps(List<String> formatFiles)`
  - `tool/install_hooks.dart`:
    - `const hooksPath = '.githooks'`
    - `int installHooks(Directory root, {bool uninstall = false, StringSink? out, StringSink? err})`
  - Task 7 documents: `BEDROCK_SKIP_HOOKS=1`, `dart run tool/install_hooks.dart [--uninstall]`.

- [ ] **Step 1: Write the failing tests**

Create `test/tool/hooks_test.dart`:

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/hooks.dart';
import '../../tool/install_hooks.dart';

void main() {
  group('commit-msg', () {
    for (final message in [
      'feat: add notes',
      'fix(items): keep the query after refresh',
      'feat(api)!: drop v1 endpoints',
      'ci(deps/actions): bump checkout',
      'docs: x\n\nLonger body.\n\nCo-Authored-By: A <a@example.test>',
      '# Please enter the commit message\nchore: tidy\n',
      'chore: tidy\r\n',
      'Merge branch main into feat/x',
      'Revert "feat: add notes"',
      'fixup! feat: add notes',
      'squash! feat: add notes',
      'amend! feat: add notes',
    ]) {
      test('accepts ${message.replaceAll('\n', r'\n').replaceAll('\r', r'\r')}', () {
        expect(commitMessageProblem(message), isNull);
      });
    }

    for (final message in [
      'add notes',
      'feature: add notes',
      'Feat: add notes',
      'feat:',
      'feat: ',
      'feat:add notes',
      'feat(Items): add notes',
      '',
      '# only a comment\n',
    ]) {
      test('rejects "${message.replaceAll('\n', r'\n')}"', () {
        expect(commitMessageProblem(message), isNotNull);
      });
    }

    test('the rejection names the format and an example', () {
      final problem = commitMessageProblem('add notes')!;
      expect(problem, contains('type(optional-scope)!: summary'));
      expect(problem, contains('Example: fix(items):'));
    });
  });

  group('staged paths', () {
    test('code paths trigger the checks; docs-only does not', () {
      for (final path in [
        'lib/main.dart',
        'test/x_test.dart',
        'tool/generate.dart',
        'packages/bedrock_api/lib/x.dart',
        'android/app/build.gradle.kts',
        'ios/Runner/Info.plist',
        'integration_test/bedrock_test.dart',
        'pubspec.yaml',
        'analysis_options.yaml',
        'lib/l10n/app_en.arb',
      ]) {
        expect(isCodePath(path), isTrue, reason: path);
      }
      for (final path in [
        'docs/README.md',
        'CHANGELOG.md',
        'README.md',
        '.github/workflows/ci.yml',
        'CLAUDE.md',
      ]) {
        expect(isCodePath(path), isFalse, reason: path);
      }
    });

    test('format targets mirror CI roots and skip generated files', () {
      expect(
        formatTargets([
          'lib/a.dart',
          'lib/a.g.dart',
          'lib/b.freezed.dart',
          'lib/l10n/generated/app_localizations.dart',
          'test/a_test.dart',
          'tool/x.dart',
          'integration_test/y.dart',
          'test_driver/z.dart',
          'packages/bedrock_api/lib/x.dart',
          'docs/a.md',
          'lib/l10n/app_en.arb',
        ]),
        [
          'lib/a.dart',
          'test/a_test.dart',
          'tool/x.dart',
          'integration_test/y.dart',
          'test_driver/z.dart',
        ],
      );
    });

    test('pre-commit runs format, analyze, then the four guards', () {
      expect(preCommitSteps(['lib/a.dart']).map((s) => s.label), [
        'format',
        'analyze',
        'check_architecture',
        'check_native_config',
        'check_design_tokens',
        'check_material_icons',
      ]);
      expect(preCommitSteps([]).first.label, 'analyze');
      expect(
        preCommitSteps([]).first.arguments,
        ['analyze', '--fatal-infos', '--fatal-warnings'],
      );
    });
  });

  group('install_hooks', () {
    late Directory repo;

    String? hooksPathOf(Directory dir) {
      final result = Process.runSync('git', [
        '-C',
        dir.path,
        'config',
        '--get',
        'core.hooksPath',
      ]);
      return result.exitCode == 0 ? (result.stdout as String).trim() : null;
    }

    setUp(() {
      repo = Directory.systemTemp.createTempSync('bedrock-hooks-');
      Process.runSync('git', ['init', '-q', repo.path]);
    });
    tearDown(() => repo.deleteSync(recursive: true));

    test('installs, uninstalls, and is idempotent', () {
      Directory('${repo.path}/.githooks').createSync();
      final sink = StringBuffer();
      expect(installHooks(repo, out: sink, err: sink), 0);
      expect(hooksPathOf(repo), '.githooks');
      expect(installHooks(repo, out: sink, err: sink), 0);
      expect(installHooks(repo, uninstall: true, out: sink, err: sink), 0);
      expect(hooksPathOf(repo), isNull);
      expect(installHooks(repo, uninstall: true, out: sink, err: sink), 0);
    });

    test('fails without a .githooks directory', () {
      final err = StringBuffer();
      expect(installHooks(repo, out: StringBuffer(), err: err), 1);
      expect(err.toString(), contains('.githooks'));
    });

    test('fails outside a git work tree', () {
      final plain = Directory.systemTemp.createTempSync('bedrock-no-git-');
      addTearDown(() => plain.deleteSync(recursive: true));
      final err = StringBuffer();
      expect(installHooks(plain, out: StringBuffer(), err: err), 1);
      expect(err.toString(), contains('Not a git work tree'));
    });
  });

  test('committed hook shims are executable and call tool/hooks.dart', () {
    for (final hook in ['pre-commit', 'commit-msg']) {
      final shim = File('.githooks/$hook').readAsStringSync();
      expect(shim, startsWith('#!/bin/sh\n'));
      expect(shim, contains('dart run tool/hooks.dart $hook'));
    }
    final index = Process.runSync('git', ['ls-files', '-s', '.githooks']);
    final lines = (index.stdout as String).trim().split('\n');
    expect(lines, hasLength(2));
    for (final line in lines) {
      expect(line, startsWith('100755'), reason: line);
    }
  });
}
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `flutter test --no-pub test/tool/hooks_test.dart`
Expected: FAIL to compile (`tool/hooks.dart` and `tool/install_hooks.dart` do not exist).

- [ ] **Step 3: Implement `tool/hooks.dart`**

```dart
import 'dart:io';

// Git hook logic, called by the shims in .githooks/ (installed with
// `dart run tool/install_hooks.dart`; see docs/contributing.md).
//
//   pre-commit: when code is staged, format-check the staged Dart files, then
//               dart analyze, then the four guard scripts. Docs-only commits
//               skip everything.
//   commit-msg: the first line must be a Conventional Commit.
//
// Skip once with `git commit --no-verify`, or set BEDROCK_SKIP_HOOKS=1.
// CI runs every check again, so skipping never lets a violation merge.

const conventionalTypes = [
  'feat',
  'fix',
  'docs',
  'style',
  'refactor',
  'perf',
  'test',
  'build',
  'ci',
  'chore',
  'revert',
];

final _conventional = RegExp(
  '^(${conventionalTypes.join('|')})'
  r'(\([a-z0-9_./-]+\))?!?: \S.*$',
);
final _gitGenerated = RegExp(r'^(Merge |Revert "|fixup! |squash! |amend! )');

/// Null when [message] is acceptable, otherwise the reason it is not.
String? commitMessageProblem(String message) {
  final header = message
      .split('\n')
      .map((line) => line.trimRight())
      .firstWhere(
        (line) => line.trim().isNotEmpty && !line.startsWith('#'),
        orElse: () => '',
      );
  if (header.isEmpty) return 'The commit message is empty.';
  if (_gitGenerated.hasMatch(header) || _conventional.hasMatch(header)) {
    return null;
  }
  return 'The first line "$header" is not a Conventional Commit.\n'
      'Expected: type(optional-scope)!: summary, where type is one of '
      '${conventionalTypes.join(', ')} (lowercase).\n'
      'Example: fix(items): keep the search query after a refresh';
}

const _codeRoots = [
  'lib/',
  'test/',
  'tool/',
  'packages/',
  'android/',
  'ios/',
  'integration_test/',
];
const _codeFiles = {'pubspec.yaml', 'analysis_options.yaml'};

/// Whether staging [path] should run the pre-commit checks.
bool isCodePath(String path) =>
    _codeRoots.any(path.startsWith) ||
    _codeFiles.contains(path) ||
    path.endsWith('.arb');

/// Generated Dart that build_runner / gen-l10n own.
bool isGeneratedDart(String path) =>
    path.endsWith('.g.dart') ||
    path.endsWith('.freezed.dart') ||
    path.startsWith('lib/l10n/generated/');

/// The same roots CI format-checks (`.github/workflows/ci.yml`).
const _formatRoots = [
  'lib/',
  'test/',
  'tool/',
  'integration_test/',
  'test_driver/',
];

/// Staged Dart files the format check covers.
List<String> formatTargets(Iterable<String> staged) => [
  for (final path in staged)
    if (path.endsWith('.dart') &&
        _formatRoots.any(path.startsWith) &&
        !isGeneratedDart(path))
      path,
];

typedef HookStep = ({
  String label,
  String executable,
  List<String> arguments,
  String fix,
});

const _guards = [
  'check_architecture',
  'check_native_config',
  'check_design_tokens',
  'check_material_icons',
];

/// The pre-commit checks, in order. Format runs only when [formatFiles] is
/// non-empty.
List<HookStep> preCommitSteps(List<String> formatFiles) => [
  if (formatFiles.isNotEmpty)
    (
      label: 'format',
      executable: 'dart',
      arguments: [
        'format',
        '--output=none',
        '--set-exit-if-changed',
        ...formatFiles,
      ],
      fix: 'dart format ${formatFiles.join(' ')}',
    ),
  (
    label: 'analyze',
    executable: 'dart',
    arguments: const ['analyze', '--fatal-infos', '--fatal-warnings'],
    fix: 'dart analyze --fatal-infos --fatal-warnings',
  ),
  for (final guard in _guards)
    (
      label: guard,
      executable: 'dart',
      arguments: ['run', 'tool/$guard.dart'],
      fix: 'dart run tool/$guard.dart',
    ),
];

Future<int> _preCommit() async {
  final staged = await Process.run('git', [
    'diff',
    '--cached',
    '--name-only',
    '--diff-filter=ACMR',
    '-z',
  ]);
  if (staged.exitCode != 0) {
    stderr.write(staged.stderr);
    return 1;
  }
  final paths = (staged.stdout as String)
      .split('\x00')
      .where((path) => path.isNotEmpty)
      .toList();
  if (!paths.any(isCodePath)) return 0;
  for (final step in preCommitSteps(formatTargets(paths))) {
    stdout.writeln('pre-commit: ${step.label}');
    final process = await Process.start(
      step.executable,
      step.arguments,
      runInShell: Platform.isWindows,
      mode: ProcessStartMode.inheritStdio,
    );
    if (await process.exitCode != 0) {
      stderr.writeln(
        '\npre-commit: ${step.label} failed. Fix it, or reproduce with:\n'
        '  ${step.fix}\n'
        'Skip once with git commit --no-verify (CI still runs every check).',
      );
      return 1;
    }
  }
  return 0;
}

Future<void> main(List<String> args) async {
  if (Platform.environment['BEDROCK_SKIP_HOOKS'] == '1') return;
  switch (args.isEmpty ? null : args.first) {
    case 'pre-commit':
      exitCode = await _preCommit();
    case 'commit-msg':
      if (args.length < 2) {
        stderr.writeln('commit-msg: missing the message file argument.');
        exitCode = 2;
        return;
      }
      final problem = commitMessageProblem(File(args[1]).readAsStringSync());
      if (problem != null) {
        stderr
          ..writeln(problem)
          ..writeln('Skip once with git commit --no-verify.');
        exitCode = 1;
      }
    default:
      stderr.writeln(
        'Usage: dart run tool/hooks.dart <pre-commit|commit-msg> [args]',
      );
      exitCode = 2;
  }
}
```

- [ ] **Step 4: Implement `tool/install_hooks.dart`**

```dart
import 'dart:io';

// Points git at the committed hooks in .githooks/ (docs/contributing.md).
//
//   dart run tool/install_hooks.dart              # install
//   dart run tool/install_hooks.dart --uninstall  # remove
//
// Uses `core.hooksPath`, so hook updates arrive with `git pull` and nothing
// is copied into .git/hooks.

const hooksPath = '.githooks';

/// Sets (or with [uninstall], unsets) `core.hooksPath` in the repo at [root].
/// Returns a process exit code.
int installHooks(
  Directory root, {
  bool uninstall = false,
  StringSink? out,
  StringSink? err,
}) {
  final o = out ?? stdout;
  final e = err ?? stderr;
  ProcessResult git(List<String> args) =>
      Process.runSync('git', ['-C', root.path, ...args]);

  final inside = git(['rev-parse', '--is-inside-work-tree']);
  if (inside.exitCode != 0 || (inside.stdout as String).trim() != 'true') {
    e.writeln(
      'Not a git work tree: ${root.path}. Clone the repo or run git init '
      'first.',
    );
    return 1;
  }
  if (uninstall) {
    final result = git(['config', '--unset', 'core.hooksPath']);
    // Exit code 5: the key was not set, which is already the goal.
    if (result.exitCode != 0 && result.exitCode != 5) {
      e.write(result.stderr);
      return 1;
    }
    o.writeln('Git hooks uninstalled (core.hooksPath unset).');
    return 0;
  }
  if (!Directory('${root.path}/$hooksPath').existsSync()) {
    e.writeln('$hooksPath/ is missing in ${root.path}; nothing to install.');
    return 1;
  }
  final result = git(['config', 'core.hooksPath', hooksPath]);
  if (result.exitCode != 0) {
    e.write(result.stderr);
    return 1;
  }
  o.writeln(
    'Git hooks installed: pre-commit (format, analyze, guards) and '
    'commit-msg (Conventional Commits). See docs/contributing.md.',
  );
  return 0;
}

void main(List<String> args) {
  exitCode = installHooks(
    Directory.current,
    uninstall: args.contains('--uninstall'),
  );
}
```

- [ ] **Step 5: Create the shims with the executable bit**

`.githooks/pre-commit` (LF line endings, no trailing blank line):

```sh
#!/bin/sh
exec dart run tool/hooks.dart pre-commit "$@"
```

`.githooks/commit-msg`:

```sh
#!/bin/sh
exec dart run tool/hooks.dart commit-msg "$@"
```

Then:

```bash
git add --chmod=+x .githooks/pre-commit .githooks/commit-msg
git ls-files -s .githooks
```

Expected: both lines start with `100755`. Check that `file .githooks/*` reports no CRLF. If `core.autocrlf` added CRLF, add `.githooks/* text eol=lf` to `.gitattributes` (create it if absent), `git add .gitattributes`, and re-add the files.

- [ ] **Step 6: Doctor and setup hints**

In `tool/doctor.dart`:

1. Add `//   * git hooks are installed (core.hooksPath is .githooks);` to the header's check list, after the l10n bullet.
2. Add `_checkGitHooks(),` to the `results` list after `_checkL10n(),`.
3. Add this function after `_checkL10n`:

```dart
_Result _checkGitHooks() {
  const label = 'Git hooks';
  final ProcessResult inside;
  try {
    inside = Process.runSync('git', ['rev-parse', '--is-inside-work-tree']);
  } on ProcessException {
    return const _Result(_Status.skip, label, 'git not found on PATH');
  }
  if (inside.exitCode != 0) {
    return const _Result(_Status.skip, label, 'not a git work tree');
  }
  final value = (Process.runSync('git', [
    'config',
    '--get',
    'core.hooksPath',
  ]).stdout as String).trim();
  if (value == '.githooks') {
    return const _Result(_Status.ok, label, 'installed (.githooks)');
  }
  return _Result(
    _Status.warn,
    label,
    value.isEmpty ? 'not installed' : 'core.hooksPath is $value',
    'dart run tool/install_hooks.dart',
  );
}
```

In `tool/setup_project.dart`'s `main`, after the deep-links `stdout.writeln`, add:

```dart
  stdout.writeln(
    'Install the git hooks: dart run tool/install_hooks.dart '
    '(docs/contributing.md).',
  );
```

- [ ] **Step 7: Run the tests to verify they pass**

Run: `flutter test --no-pub test/tool/hooks_test.dart test/tool/setup_project_test.dart`
Expected: PASS.

Run: `dart run tool/doctor.dart`
Expected: a `WARN  Git hooks  not installed` line with `-> dart run tool/install_hooks.dart`. Do NOT install the hooks yet (see Global Constraints).

- [ ] **Step 8: Format, analyze, commit**

```bash
dart format tool/hooks.dart tool/install_hooks.dart tool/doctor.dart tool/setup_project.dart test/tool/hooks_test.dart
dart analyze --fatal-infos --fatal-warnings
git add tool/hooks.dart tool/install_hooks.dart tool/doctor.dart tool/setup_project.dart test/tool/hooks_test.dart .githooks
git commit -m "feat(tool): committed git hooks with a one-command installer" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

(Add `.gitattributes` to the `git add` only if Step 5 created it.)

---

### Task 5: Golden tests for shared widgets

**Files:**
- Create: `test/goldens/flutter_test_config.dart`, `test/goldens/golden_harness.dart`, `test/goldens/shared_widgets_golden_test.dart`, `test/goldens/goldens/*.png`
- Modify: `.gitignore`, `.github/workflows/ci.yml` (job `verify`)

**Interfaces:**
- Produces:
  - `const goldenTolerance = 0.005`
  - `class TolerantGoldenComparator extends LocalFileComparator`
  - `Future<void> pumpGolden(WidgetTester tester, Widget widget, {Brightness brightness = Brightness.light, Size size = const Size(360, 240)})`
  - Regenerate with `flutter test --no-pub --update-goldens test/goldens` (documented in Task 7).

- [ ] **Step 1: The comparator and harness**

`test/goldens/flutter_test_config.dart`:

```dart
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Share of pixels allowed to differ (0.5 %). It absorbs anti-aliasing and
/// SDK differences between Windows/macOS/Linux and the local vs CI Flutter.
/// Do not raise it to make a failure pass. Regenerate instead
/// (docs/testing.md).
const goldenTolerance = 0.005;

/// Applies to tests in test/goldens/ only (flutter_test picks the nearest
/// flutter_test_config.dart).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final current = goldenFileComparator;
  if (current is LocalFileComparator) {
    goldenFileComparator = TolerantGoldenComparator(
      current.basedir.resolve('golden_test.dart'),
    );
  }
  await testMain();
}

/// A [LocalFileComparator] that passes when at most [goldenTolerance] of the
/// pixels differ. Beyond that it fails and writes the usual failure images to
/// test/goldens/failures/.
class TolerantGoldenComparator extends LocalFileComparator {
  TolerantGoldenComparator(super.testFile);

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (result.passed || result.diffPercent <= goldenTolerance) {
      result.dispose();
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }
}
```

`test/goldens/golden_harness.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps [widget] for a golden: fixed logical size, DPR 1, text scale 1,
/// English, and flutter_test's default FlutterTest font (identical on every
/// OS). Match the result with `find.byType(MaterialApp)`.
Future<void> pumpGolden(
  WidgetTester tester,
  Widget widget, {
  Brightness brightness = Brightness.light,
  Size size = const Size(360, 240),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.forBrightness(brightness),
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Center(child: widget),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
```

Check the import paths against the repo before running: `AppSpacing` lives in `lib/shared/theme/resources/app_spacing.dart`; `AppTheme.forBrightness(Brightness)` is in `lib/shared/theme/app_theme.dart`.

- [ ] **Step 2: Write the golden tests**

`test/goldens/shared_widgets_golden_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'golden_harness.dart';

void main() {
  for (final brightness in Brightness.values) {
    final mode = brightness.name;

    Future<void> expectGolden(String name) => expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/${name}_$mode.png'),
    );

    testWidgets('AppButton variants ($mode)', (tester) async {
      await pumpGolden(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final variant in AppButtonVariant.values)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppButton(
                  label: variant.name,
                  variant: variant,
                  onPressed: () {},
                ),
              ),
          ],
        ),
        brightness: brightness,
        size: const Size(360, 300),
      );
      await expectGolden('app_button');
    });

    testWidgets('AppCard ($mode)', (tester) async {
      await pumpGolden(
        tester,
        const AppCard(child: Text('Card content')),
        brightness: brightness,
        size: const Size(360, 160),
      );
      await expectGolden('app_card');
    });

    testWidgets('AppListTile ($mode)', (tester) async {
      await pumpGolden(
        tester,
        const AppListTile(
          title: 'Title',
          subtitle: 'Subtitle',
          leading: AppIcon(AppIcons.home),
        ),
        brightness: brightness,
        size: const Size(360, 140),
      );
      await expectGolden('app_list_tile');
    });

    testWidgets('AppTextField with an error ($mode)', (tester) async {
      await pumpGolden(
        tester,
        const AppTextField(
          label: 'Email',
          hint: 'name@example.test',
          errorText: 'Enter a valid email',
        ),
        brightness: brightness,
        size: const Size(360, 200),
      );
      await expectGolden('app_text_field_error');
    });

    testWidgets('AppEmptyState ($mode)', (tester) async {
      await pumpGolden(
        tester,
        const AppEmptyState(
          title: 'Nothing here yet',
          message: 'Items you add appear here.',
          icon: AppIcons.search,
        ),
        brightness: brightness,
        size: const Size(360, 320),
      );
      await expectGolden('app_empty_state');
    });
  }
}
```

`AppEmptyState` gets a glyph icon, not its default `AppImages.empty` PNG, because image assets decode asynchronously and would make the golden flaky. Before running, confirm each import path with `ls` (for example `lib/shared/widgets/app_list_tile/app_list_tile.dart`) and that `AppIcons.home` and `AppIcons.search` exist. Adjust imports and `const` only (drop `const` where a constructor is not const), not the widgets chosen.

- [ ] **Step 3: Run without goldens to see them fail**

Run: `flutter test --no-pub test/goldens`
Expected: FAIL with "Could not be compared against non-existent file" for each of the 10 goldens.

- [ ] **Step 4: Generate and inspect**

```bash
flutter test --no-pub --update-goldens test/goldens
flutter test --no-pub test/goldens
ls test/goldens/goldens
```

Expected: 10 PNGs (`app_button_light.png`, `app_button_dark.png`, and so on); second run PASS. Open two or three PNGs with the Read tool and check that the widget is visible, not clipped and not blank. If a widget overflows, enlarge only that test's `size`, then regenerate.

- [ ] **Step 5: Ignore failures and upload them on CI**

Append to `.gitignore`:

```gitignore
# Golden diff output (flutter_test writes it on a mismatch)
test/goldens/failures/
```

In `.github/workflows/ci.yml`, job `verify`, directly after the `Test` step (before `Coverage floor`), add:

```yaml
      # On a golden mismatch flutter_test writes masked/isolated diffs here.
      - name: Upload golden failures
        if: failure()
        uses: actions/upload-artifact@330a01c490aca151604b8cf639adc76d48f6c5d4 # v5
        with:
          name: golden-failures
          path: test/goldens/failures/
          if-no-files-found: ignore
          retention-days: 14
```

- [ ] **Step 6: Confirm the rest of the suite is unaffected**

Run: `flutter test --no-pub`
Expected: all tests pass (339 before this sub-project, plus the new ones).

- [ ] **Step 7: Format, analyze, commit**

```bash
dart format test/goldens
dart analyze --fatal-infos --fatal-warnings
git add test/goldens .gitignore .github/workflows/ci.yml
git commit -m "test: tolerant cross-platform goldens for five shared widgets" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Rulebook pages and the rulebook guard

**Files:**
- Create: `tool/check_rulebook.dart`, `test/tool/docs_rulebook_test.dart`
- Create: `docs/rules/styling.md`, `docs/rules/widgets.md`, `docs/rules/icons.md`, `docs/rules/forms.md`, `docs/rules/architecture.md`, `docs/rules/localization.md`
- Modify: `docs/README.md`, `CLAUDE.md`

**Interfaces:**
- Consumes these test names and strings, which must exist verbatim:
  - From Task 1: `a numeric SizedBox gap and names the token`, `an off-scale value inside a multi-line EdgeInsets call`, `radius literals`, `raw colours`, `a numeric fontSize`, `a numeric icon size and names the token`, `an animation Duration literal`, `a token-ok marker without a reason`.
  - From Task 2: `every ARB file has the same message keys as app_en.arb`, `every app_en.arb key is used in lib/`.
- Produces:
  - `List<String> rulePageProblems(String file, String markdown, {required bool Function(String path) exists, required String Function(String path) read})`
  - `List<String> rulebookProblems(Directory root)`
  - CLI `dart run tool/check_rulebook.dart`

- [ ] **Step 1: Write the failing tests**

`test/tool/docs_rulebook_test.dart`:

````dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_rulebook.dart';

const _good = '''
# Sample rules

Intro text.

## Use the token

Why it matters.

Incorrect:

```dart
bad();
```

Correct:

```dart
good();
```

**Enforced by:** `tool/a.dart` (case `flags x`) (case `flags y`), `tool/b.dart`
''';

void main() {
  final files = <String, String>{
    'tool/a.dart': "test('flags x', () {}); test('flags y', () {});",
    'tool/b.dart': '',
  };
  List<String> check(String markdown) => rulePageProblems(
    'docs/rules/sample.md',
    markdown,
    exists: files.containsKey,
    read: (path) => files[path]!,
  );

  test('a well-formed rule passes', () {
    expect(check(_good), isEmpty);
  });

  test('a convention rule passes', () {
    expect(
      check(
        _good.replaceFirst(
          RegExp(r'\*\*Enforced by:\*\*.*'),
          '**Convention:** checked in review.',
        ),
      ),
      isEmpty,
    );
  });

  test('a missing Correct block fails', () {
    expect(
      check(_good.replaceFirst('Correct:\n\n```dart\ngood();\n```\n', '')),
      contains(contains('needs a "Correct:" line')),
    );
  });

  test('two status lines fail', () {
    expect(
      check('$_good\n**Convention:** also this.\n'),
      contains(contains('exactly one')),
    );
  });

  test('a missing status line fails', () {
    expect(
      check(_good.replaceFirst(RegExp(r'\*\*Enforced by:\*\*.*'), '')),
      contains(contains('exactly one')),
    );
  });

  test('a path that does not exist fails', () {
    expect(
      check(_good.replaceFirst('`tool/b.dart`', '`tool/missing.dart`')),
      contains(contains('tool/missing.dart, which does not exist')),
    );
  });

  test('a case that is not in its file fails', () {
    expect(
      check(_good.replaceFirst('`flags y`', '`flags z`')),
      contains(contains('case "flags z" is not in tool/a.dart')),
    );
  });

  test('a heading inside a code block is not a rule', () {
    expect(
      check(_good.replaceFirst('bad();', '## not a rule\nbad();')),
      isEmpty,
    );
  });

  test('a page without rules fails', () {
    expect(check('# Empty\n'), contains(contains('has no "## " rules')));
  });

  test('the repo rulebook is consistent', () {
    final problems = rulebookProblems(Directory.current);
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
````

- [ ] **Step 2: Run the tests to verify they fail**

Run: `flutter test --no-pub test/tool/docs_rulebook_test.dart`
Expected: FAIL to compile (`tool/check_rulebook.dart` does not exist).

- [ ] **Step 3: Implement `tool/check_rulebook.dart`**

````dart
import 'dart:io';

// Keeps docs/rules/*.md honest. Every `## ` rule needs an `Incorrect:` and a
// `Correct:` code block and exactly one `**Enforced by:**` or
// `**Convention:**` line. In an "Enforced by" line every backticked path must
// exist, and every `(case `name`)` after a path must appear verbatim in that
// file. Every rule page must be linked from docs/README.md, and CLAUDE.md
// must mention docs/rules/.
//
// Run with `dart run tool/check_rulebook.dart`; CI runs it through
// test/tool/docs_rulebook_test.dart.

final _reference = RegExp(r'(\(case\s+)?`([^`]+)`');

class _Rule {
  _Rule(this.title);

  final String title;
  final lines = <String>[];
  final prose = <String>[];
}

List<_Rule> _splitRules(String markdown) {
  final rules = <_Rule>[];
  var inFence = false;
  for (final line in markdown.replaceAll('\r\n', '\n').split('\n')) {
    final isFence = line.trimLeft().startsWith('```');
    if (!inFence && !isFence && line.startsWith('## ')) {
      rules.add(_Rule(line.substring(3).trim()));
      continue;
    }
    if (isFence) inFence = !inFence;
    if (rules.isEmpty) continue;
    rules.last.lines.add(line);
    if (!inFence && !isFence) rules.last.prose.add(line);
  }
  return rules;
}

bool _hasBlockAfter(List<String> lines, String label) {
  for (var i = 0; i < lines.length; i++) {
    if (lines[i].trim() != label) continue;
    for (var j = i + 1; j < lines.length; j++) {
      if (lines[j].trim().isEmpty) continue;
      if (lines[j].trimLeft().startsWith('```')) return true;
      break;
    }
  }
  return false;
}

Iterable<String> _referenceProblems(
  String where,
  String line,
  bool Function(String path) exists,
  String Function(String path) read,
) sync* {
  String? path;
  var paths = 0;
  for (final match in _reference.allMatches(line)) {
    final value = match.group(2)!;
    if (match.group(1) == null) {
      path = value;
      paths++;
      if (!exists(value)) yield '$where names $value, which does not exist';
    } else if (path == null) {
      yield '$where has a case before any path';
    } else if (exists(path) && !read(path).contains(value)) {
      yield '$where: case "$value" is not in $path';
    }
  }
  if (paths == 0) yield '$where: "Enforced by" names no check';
}

/// Problems in one rule page. [exists] and [read] take repo-relative paths.
List<String> rulePageProblems(
  String file,
  String markdown, {
  required bool Function(String path) exists,
  required String Function(String path) read,
}) {
  final problems = <String>[];
  final rules = _splitRules(markdown);
  if (rules.isEmpty) problems.add('$file has no "## " rules');
  for (final rule in rules) {
    final where = '$file "${rule.title}"';
    if (!_hasBlockAfter(rule.lines, 'Incorrect:')) {
      problems.add('$where needs an "Incorrect:" line and a code block');
    }
    if (!_hasBlockAfter(rule.lines, 'Correct:')) {
      problems.add('$where needs a "Correct:" line and a code block');
    }
    final enforced = [
      for (final line in rule.prose)
        if (line.startsWith('**Enforced by:**')) line,
    ];
    final conventions = rule.prose
        .where((line) => line.startsWith('**Convention:**'))
        .length;
    if (enforced.length + conventions != 1) {
      problems.add(
        '$where needs exactly one "**Enforced by:**" or "**Convention:**" '
        'line',
      );
    }
    for (final line in enforced) {
      problems.addAll(_referenceProblems(where, line, exists, read));
    }
  }
  return problems;
}

/// Every problem in the repo at [root]'s rulebook.
List<String> rulebookProblems(Directory root) {
  bool exists(String path) => File('${root.path}/$path').existsSync();
  String read(String path) => File('${root.path}/$path').readAsStringSync();

  final directory = Directory('${root.path}/docs/rules');
  if (!directory.existsSync()) return ['docs/rules/ is missing'];
  final pages =
      directory
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.md'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  final problems = <String>[];
  if (pages.isEmpty) problems.add('docs/rules/ has no pages');
  final index = exists('docs/README.md') ? read('docs/README.md') : '';
  for (final page in pages) {
    final name = page.uri.pathSegments.last;
    problems.addAll(
      rulePageProblems(
        'docs/rules/$name',
        page.readAsStringSync(),
        exists: exists,
        read: read,
      ),
    );
    if (!index.contains('rules/$name')) {
      problems.add('docs/README.md does not link rules/$name');
    }
  }
  if (!exists('CLAUDE.md') || !read('CLAUDE.md').contains('docs/rules/')) {
    problems.add('CLAUDE.md does not mention docs/rules/');
  }
  return problems;
}

void main() {
  final problems = rulebookProblems(Directory.current);
  if (problems.isEmpty) {
    stdout.writeln('Rulebook clean: every rule names a real check or is a '
        'convention.');
    return;
  }
  stderr
    ..writeln(problems.join('\n'))
    ..writeln('\n${problems.length} rulebook problem(s). See docs/rules/.');
  exitCode = 1;
}
````

- [ ] **Step 4: Run the parser tests**

Run: `flutter test --no-pub test/tool/docs_rulebook_test.dart`
Expected: every test passes except `the repo rulebook is consistent`, which fails with `docs/rules/ is missing`.

- [ ] **Step 5: Write the six rule pages**

Each page begins `# <Topic> rules` and this intro paragraph (adapt the topic word):

> Each rule shows an Incorrect and a Correct form. Enforced rules name their check; the rest are conventions reviewers watch for. Exceptions to an enforced token rule use `// token-ok: <reason>` (see [styling](styling.md)).

`docs/rules/styling.md` (each `##` below is one rule; write every block exactly):

````md
# Styling rules

Each rule shows an Incorrect and a Correct form. Enforced rules name their check; the rest are conventions reviewers watch for. Token values live in `lib/shared/theme/resources/`; this page shows how to use them. The guard covers `lib/` outside `lib/shared/theme`, generated code and l10n output.

## Spacing from AppSpacing

Gaps and padding come from the scale (xs 4, sm 8, md 16, lg 24, xl 32, xxl 48), so a density change is one edit.

Incorrect:

```dart
const SizedBox(height: 16);
padding: const EdgeInsets.symmetric(vertical: 12),
```

Correct:

```dart
const SizedBox(height: AppSpacing.md);
padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `a numeric SizedBox gap and names the token`) (case `an off-scale value inside a multi-line EdgeInsets call`)

## Radius from AppRadius

Corner radii come from `AppRadius` (sm 4, md 12, lg 16, xl 32, pill 999) or the shared component's own shape.

Incorrect:

```dart
borderRadius: BorderRadius.circular(12),
```

Correct:

```dart
borderRadius: BorderRadius.circular(AppRadius.md),
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `radius literals`)

## Semantic colours, never raw

Colours come from `context.appColors`, so dark mode and a rebrand need no screen change. `Colors.transparent` is the only raw colour allowed.

Incorrect:

```dart
color: Colors.grey,
color: const Color(0xFF64748B),
```

Correct:

```dart
color: context.appColors.textSecondary,
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `raw colours`)

## Font sizes from the text styles

Text sizes come from `AppTextStyles` (`context.appText`) or `Theme.of(context).textTheme`, so typography stays consistent and respects the theme.

Incorrect:

```dart
Text(title, style: const TextStyle(fontSize: 18));
```

Correct:

```dart
Text(title, style: Theme.of(context).textTheme.titleMedium);
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `a numeric fontSize`)

## Icon sizes from AppIconSize

Icon sizes come from `AppIconSize` (xs 14, sm 18, md 24, lg 32, xl 48, xxl 64).

Incorrect:

```dart
AppIcon(AppIcons.home, size: 24);
```

Correct:

```dart
AppIcon(AppIcons.home, size: AppIconSize.md);
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `a numeric icon size and names the token`)

## Animation durations from AppDuration

`duration:`, `reverseDuration:`, `transitionDuration:` and `reverseTransitionDuration:` take an `AppDuration` token (micro 100, fast 150, normal 250, moderate 400, slow 600 ms). Timeouts, debounce and retry delays are not animation and are not covered.

Incorrect:

```dart
AnimatedOpacity(duration: const Duration(milliseconds: 250), opacity: 1, child: child);
```

Correct:

```dart
AnimatedOpacity(duration: AppDuration.normal, opacity: 1, child: child);
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `an animation Duration literal`)

## Exceptions need a reason

When a value is deliberately off the scale, put `// token-ok: <reason>` on the same line or the line above. A marker without a reason is itself a violation. Prefer adding a token when the value will be reused.

Incorrect:

```dart
const SizedBox(height: 12), // token-ok
```

Correct:

```dart
const SizedBox(height: 12), // token-ok: matches the brand spec's 12 px gap
```

**Enforced by:** `tool/check_design_tokens.dart`, `test/tool/design_tokens_test.dart` (case `a token-ok marker without a reason`)
````

`docs/rules/widgets.md`:

````md
# Widget rules

Each rule shows an Incorrect and a Correct form. Enforced rules name their check; the rest are conventions reviewers watch for. The shared library is `lib/shared/widgets`; the [component inventory](../component-inventory.md) lists it.

## Shared controls over raw Material

When a shared control exists, screens and the catalog use it, so behaviour, theming and accessibility stay in one place. If it lacks something, extend the shared widget instead of bypassing it.

Incorrect:

```dart
ListTile(title: Text(item.name));
Card(child: content);
```

Correct:

```dart
AppListTile(title: item.name);
AppCard(child: content);
```

**Enforced by:** `test/tool/shared_widget_usage_test.dart` (case `'ListTile': 'AppListTile'`) (case `'Card': 'AppCard'`)

## Shared loading and action widgets

Progress and the primary floating action also go through the shared library.

Incorrect:

```dart
const CircularProgressIndicator();
FloatingActionButton(onPressed: add, child: icon);
```

Correct:

```dart
const AppLoadingIndicator();
AppFloatingActionButton(onPressed: add, icon: AppIcons.add);
```

**Enforced by:** `test/tool/shared_widget_usage_test.dart` (case `'CircularProgressIndicator': 'AppLoadingIndicator / AppProgressIndicator'`) (case `'FloatingActionButton': 'AppFloatingActionButton'`)

## Screens are AppScaffold

`AppScaffold` provides the app bar, back behaviour, safe areas and the offline banner.

Incorrect:

```dart
return Scaffold(appBar: AppBar(title: Text(title)), body: body);
```

Correct:

```dart
return AppScaffold(title: title, body: body);
```

**Convention:** checked in review.

## Buttons are AppButton or AppIconButton

Shared buttons carry the size, tone, loading and touch-target rules.

Incorrect:

```dart
ElevatedButton(onPressed: save, child: Text(l.itemsSave));
```

Correct:

```dart
AppButton(label: l.itemsSave, isLoading: saving, onPressed: save);
```

**Convention:** checked in review.

## Loading states render the real widget

Skeletons wrap the real widget in `Skeletonizer`, so the placeholder can never drift from the layout (see [skeleton loading](../skeleton-loading.md)).

Incorrect:

```dart
if (loading) return Container(height: 72, color: grey);
```

Correct:

```dart
return Skeletonizer(enabled: loading, child: AppListTile(title: item.name));
```

**Convention:** checked in review.
````

Before saving, open `lib/shared/widgets/app_floating_action_button/` and `lib/shared/widgets/feedback/` and correct the Correct examples to the real constructor parameters (`AppFloatingActionButton`'s icon parameter name; `AppLoadingIndicator`'s location and constructor). Keep the rule meaning unchanged.

`docs/rules/icons.md`:

````md
# Icon rules

Each rule shows an Incorrect and a Correct form. Enforced rules name their check; the rest are conventions reviewers watch for.

## Icons go through AppIcon

Every icon renders through `AppIcon` with a semantic `AppIcons.*` name, so the icon set changes in one file.

Incorrect:

```dart
const Icon(Icons.home);
```

Correct:

```dart
const AppIcon(AppIcons.home);
```

**Enforced by:** `tool/check_material_icons.dart` (case `Material's Icon(...) widget`) (case `Material's Icons.* glyphs`)

## No raw HugeIcons glyphs

`HugeIcons.*` constants are referenced only by `AppIcons` itself.

Incorrect:

```dart
AppIcon(AppGlyphData(HugeIcons.strokeRoundedHome01));
```

Correct:

```dart
const AppIcon(AppIcons.home);
```

**Enforced by:** `tool/check_material_icons.dart` (case `raw HugeIcons.* glyphs (use AppIcons.*)`)

## Illustrations through AppImages

Bundled images are named in `AppImages`, never as a literal asset path.

Incorrect:

```dart
Image.asset('assets/images/trash.png');
```

Correct:

```dart
const AppIcon(AppImages.empty, size: AppIconSize.xxl);
```

**Convention:** checked in review.
````

`docs/rules/forms.md`:

````md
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
````

`docs/rules/architecture.md`:

````md
# Architecture rules

Each rule shows an Incorrect and a Correct form. Enforced rules name their check; the rest are conventions reviewers watch for. Background: [architecture](../architecture.md).

## Core never imports examples

`lib/core` must not import `features`, `demo` or `catalog`, so core stays reusable when the examples are deleted.

Incorrect:

```dart
// lib/core/network/base_api.dart
import 'package:flutter_bedrock/features/items/domain/item.dart';
```

Correct:

```dart
// lib/core/network/base_api.dart
import 'package:flutter_bedrock/core/errors/app_exception.dart';
```

**Enforced by:** `tool/check_architecture.dart` (case `core must not depend on examples`)

## Features do not reach into each other's data or domain

A feature imports another feature's presentation entry points at most, never its `data/` or `domain/`.

Incorrect:

```dart
// lib/features/orders/...
import 'package:flutter_bedrock/features/items/data/items_repository_impl.dart';
```

Correct:

```dart
// Share the type through lib/core or lib/shared instead.
import 'package:flutter_bedrock/core/state/paged_list.dart';
```

**Enforced by:** `tool/check_architecture.dart` (case `imports another feature layer`)

## Repositories return Result

Domain repositories return `Result<T>` (`Success`/`Failure`), so callers handle errors with a `switch` instead of try/catch.

Incorrect:

```dart
Future<Item> create(ItemDraft draft);
```

Correct:

```dart
Future<Result<Item>> create(ItemDraft draft);
```

**Convention:** checked in review.

## Network access through BaseApi

HTTP goes through the configured Dio behind `BaseApi` or the generated client adapters, so interceptors (auth, retry, error mapping, redacted logging) always apply.

Incorrect:

```dart
final response = await Dio().get<Map<String, dynamic>>('https://api.example.com/items');
```

Correct:

```dart
final response = await api.get<Map<String, dynamic>>(ApiEndpoints.items);
```

**Convention:** checked in review.

## Riverpod for state, GetIt at the edges

Screens and controllers read services and state through Riverpod providers. GetIt stays at infrastructure and composition boundaries.

Incorrect:

```dart
final repository = getIt<ItemsRepository>(); // inside a widget
```

Correct:

```dart
final repository = ref.read(itemsRepositoryProvider);
```

**Convention:** checked in review.
````

Before saving, check the Correct snippets against the code: the `BaseApi` method and `ApiEndpoints` member names, `Result`'s import path, and the `paged_list.dart` path. Fix the names, not the rules.

`docs/rules/localization.md`:

````md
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
````

- [ ] **Step 6: Index the pages**

In `docs/README.md`, add after the `## UI and localization` section:

```md
## Rules

Each rule shows Incorrect/Correct code and names the check that enforces it ([contributing](contributing.md) explains the hooks that run those checks).

- [Styling](rules/styling.md)
- [Widgets](rules/widgets.md)
- [Icons](rules/icons.md)
- [Forms](rules/forms.md)
- [Architecture](rules/architecture.md)
- [Localization](rules/localization.md)
```

In `CLAUDE.md`, after the line starting `- Use semantic tokens and AppIcons.`, add:

```md
- The rulebook in docs/rules/ shows each rule with Incorrect/Correct code and the check that enforces it; keep it in sync when a check changes (test/tool/docs_rulebook_test.dart fails otherwise).
```

(`docs/contributing.md` is created in Task 7. Until then the link in the Rules intro is dangling, which no check catches.)

- [ ] **Step 7: Run the guard**

```bash
flutter test --no-pub test/tool/docs_rulebook_test.dart
dart run tool/check_rulebook.dart
```

Expected: PASS and `Rulebook clean: …`. Fix any reported path or case by correcting the page; never edit a test name to suit a page.

- [ ] **Step 8: Format, analyze, commit**

```bash
dart format tool/check_rulebook.dart test/tool/docs_rulebook_test.dart
dart analyze --fatal-infos --fatal-warnings
git add tool/check_rulebook.dart test/tool/docs_rulebook_test.dart docs/rules docs/README.md CLAUDE.md
git commit -m "docs: rulebook with checked Enforced-by references" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: Guide pages and doc updates

**Files:**
- Create: `docs/contributing.md`, `docs/security.md`, `docs/forms.md`
- Modify: `docs/README.md`, `docs/ui-conventions.md`, `docs/testing.md`, `docs/customization.md`, `docs/ci-cd.md`, `.github/pull_request_template.md`, `CLAUDE.md`

**Interfaces:**
- Consumes: Task 3 (`check_coverage --min 75`), Task 4 (`install_hooks`, `BEDROCK_SKIP_HOOKS`, hook steps), Task 5 (golden commands), Task 6 (rule pages).

Every factual claim below was checked on 2026-12-03. Re-check any you change against the named file.

- [ ] **Step 1: `docs/contributing.md`**

```md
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
| `pre-commit` | Only when code is staged (`lib/`, `test/`, `tool/`, `packages/`, `android/`, `ios/`, `integration_test/`, `pubspec.yaml`, `analysis_options.yaml`, `*.arb`). Runs `dart format --set-exit-if-changed` on the staged Dart files, then `dart analyze --fatal-infos --fatal-warnings`, then `check_architecture`, `check_native_config`, `check_design_tokens`, `check_material_icons`. Docs-only commits skip it. |
| `commit-msg` | Rejects a first line that is not a Conventional Commit. Git's own `Merge …`, `Revert "…"`, `fixup!`, `squash!` and `amend!` messages pass. |

The hooks live in `.githooks/` and run `tool/hooks.dart`; `install_hooks` points `core.hooksPath` at them, so updates arrive with `git pull`. Skip once with `git commit --no-verify`, or set `BEDROCK_SKIP_HOOKS=1`. CI runs every check again, so skipping never lets a violation merge. The format check reads the file on disk, so a partially staged file is checked as it is in the working tree.

## Before you open a pull request

- Follow the [rulebook](README.md#rules); each rule names the check that enforces it.
- Run what CI runs: see [Running every CI check locally](ci-cd.md#running-every-ci-check-locally).
- Add a `CHANGELOG.md` entry dated in Kuala Lumpur time (`## YYYY-MM-DD — Title`). CI fails a pull request that does not touch `CHANGELOG.md`.
- After changing ARB files run `flutter gen-l10n`. After changing `@freezed`/`@JsonSerializable`/`@riverpod`/Drift sources run `dart run build_runner build --delete-conflicting-outputs`. Commit the generated output.
- After changing `tool/generate.dart` or `tool/templates/`, run `dart run tool/verify_generators.dart`.
- After an intended visual change to a shared widget, regenerate the goldens: `flutter test --update-goldens test/goldens` ([testing](testing.md)).
- Do not push, publish or release without the maintainer's go-ahead.

## Pull requests

Open the pull request against `main` and fill in `.github/pull_request_template.md`. The jobs it runs are described in [CI/CD](ci-cd.md).
```

- [ ] **Step 2: `docs/security.md`**

Write it from these verified facts (keep it short and only claim what the code does):

```md
# Security

What the template does for you, what it leaves to you, and how to report a problem.

## Configuration and secrets

Configuration comes from `--dart-define` values read in `lib/core/config/env.dart` (`API_MODE`, `API_BASE_URL`, `CONNECT_TIMEOUT_MS`, `RECEIVE_TIMEOUT_MS`, `ENABLE_*` flags). Values compiled into an app can be extracted from the binary, so never put a secret there. Keep signing material in CI secrets ([CI secrets](ci-secrets/README.md)) and never commit it.

## Production rejects mocks

`Env` throws `Production cannot use mock transport.` when the prod flavor is configured with `API_MODE=mock`, so a release cannot ship the demo backend.

## Logging never carries secrets

- `AppLogger` passes every entry through `Redactor` (`lib/core/logging/redactor.dart`) before Talker or any crash transport sees it. `Redactor` removes keys, bearer tokens, JWTs and sensitive `key=value` pairs.
- The network `LoggingInterceptor` hides `Authorization`, `Cookie`, `Set-Cookie` and `X-Api-Key`, and does not log request or response bodies.
- Crash reporting is off unless `ENABLE_CRASH_REPORTING` is set. See [error handling and logging](error-handling-and-logging.md).

## Credentials on the device

- The session token is stored with `flutter_secure_storage` (Keychain / Keystore) under `SecureStorageKeys.sessionToken` (`lib/core/storage/secure_storage.dart`).
- Account passwords are never persisted. `SecureStorageKeys.savedPassword` exists only so old installs can delete it.

## Navigation input

Deep links and `?from=` return paths are untrusted. `safeReturnPath` accepts only returnable internal paths, and every deep link passes the same route policy (`lib/app/router/route_policy.dart`) as in-app navigation ([deep links](deep-links.md)).

## Dependencies

Versions in `pubspec.yaml` and `tool/native_contract.json` are deliberate. Dependabot proposes updates, and an update lands only through a reviewed pull request.

## Not included

There is no certificate pinning. Token refresh on 401 is not built in: `auth_interceptor.dart` is the documented extension point. Add both if your threat model needs them.

## Reporting a vulnerability

Do not open a public issue. Use the repository's private vulnerability reporting (GitHub: Security → Report a vulnerability), or contact the maintainers privately.
```

Before saving, confirm in the code: the exact `Production cannot use mock transport.` text in `env.dart`; that `LoggingInterceptor` hides those four headers and logs no bodies (`lib/core/network/interceptors/logging_interceptor.dart`); that the session token is written under `SecureStorageKeys.sessionToken` (`lib/core/session/session_manager.dart`); and that `safeReturnPath` is in `route_policy.dart`. Correct any mismatch in the page.

- [ ] **Step 3: `docs/forms.md`**

```md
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

Cover invalid input, a server validation failure, the dirty-leave prompt and the saving state. `test/features/items/` has examples.
```

Before saving, check: `AppCheckbox`, `AppSwitch` and the pickers exist in `lib/shared/widgets/forms/` (listed 2026-12-03); `ValidationException.errors`; `popOrGoHome`; and that `test/features/items/` contains form tests (`ls test/features/items`). If it holds none, name the folder that does.

- [ ] **Step 4: Update the existing docs**

1. `docs/README.md`: under `## Getting started`, after `- [Developer guide](developer-guide.md)`, add `- [Contributing](contributing.md)`. Under `## Architecture and services`, after the Authentication line, add `- [Security](security.md)`. Under `## UI and localization`, after `- [UI component conventions](ui-conventions.md)`, add `- [Forms](forms.md)`.
2. `docs/ui-conventions.md`: replace the whole `## Design tokens (enforced)` section (its heading through the paragraph ending "…need `token-ok` too.") with:

   ```md
   ## Design tokens (enforced)

   Spacing, radius, colours, font sizes, icon sizes and animation durations come from tokens; `dart run tool/check_design_tokens.dart` enforces it. The rules, examples and the `// token-ok: <reason>` escape hatch are in [styling rules](rules/styling.md).
   ```

3. `docs/testing.md`: append:

   ```md
   ## Goldens

   `test/goldens/` holds pixel goldens for a few shared widgets in light and dark. They use flutter_test's FlutterTest font, a fixed size and DPR 1, and `test/goldens/flutter_test_config.dart` allows 0.5 % of pixels to differ, so the same images pass on Windows, macOS and Linux. After an intended visual change, regenerate them on any OS:

       flutter test --update-goldens test/goldens

   On a CI mismatch, the job uploads a `golden-failures` artifact with the diff images. Do not raise the tolerance to make a failure pass. Golden images alone do not prove accessibility.

   ## Coverage

   CI fails when line coverage of handwritten code (generated `*.g.dart`, `*.freezed.dart` and `lib/l10n/generated/` excluded) drops below 75 %. Locally:

       flutter test --coverage
       dart run tool/check_coverage.dart --min 75
   ```

4. `docs/customization.md`: append:

   ```md
   CI's coverage floor (`dart run tool/check_coverage.dart --min 75` in `.github/workflows/ci.yml`) is measured with the demo features and their tests in place. If you delete them, measure again and set `--min` a few points under the new figure. Do not set it to 0.
   ```

5. `docs/ci-cd.md`:
   - In the pipeline map (line 15), change `coverage` to `coverage floor`.
   - In `### verify`, replace `and a coverage line in the job summary.` with `then `dart run tool/check_coverage.dart --min 75`, which writes handwritten-code coverage to the job summary and fails below 75 %. A golden mismatch uploads a `golden-failures` artifact.`
   - In `## Running every CI check locally`, add `dart run tool/install_hooks.dart  # once: pre-commit and commit-msg hooks` after the doctor line, and `dart run tool/check_rulebook.dart` after `check_design_tokens`. Add these two lines after `flutter test`:

     ```bash
     flutter test --coverage
     dart run tool/check_coverage.dart --min 75
     ```

6. `.github/pull_request_template.md`:
   - After the `## Golden rules` paragraph, add: `Each rule, with examples, is in [docs/rules](../docs/rules/). Install the git hooks once with `dart run tool/install_hooks.dart` ([contributing](../docs/contributing.md)).`
   - Append a rule link to these items:
     - localization item: ` ([rules](../docs/rules/localization.md))`
     - icons item: ` ([rules](../docs/rules/icons.md))`
     - shared-controls item: ` ([rules](../docs/rules/widgets.md))`
     - theme-tokens item: ` ([rules](../docs/rules/styling.md))`; also change its text `(no raw spacing, radius or colours)` to `(no raw spacing, radius, colours, font sizes, icon sizes or durations)`
     - cross-feature item: ` ([rules](../docs/rules/architecture.md))`
7. `CLAUDE.md`: after the rulebook line added in Task 6, add: `- Contributor workflow (hooks, commits, checks before a PR) is in docs/contributing.md; install hooks with dart run tool/install_hooks.dart.`

- [ ] **Step 5: Check the links and guards**

Run:

```bash
grep -oE '\]\([^)#]+\.md' docs/contributing.md docs/security.md docs/forms.md docs/README.md docs/rules/*.md | sed -E 's/^([^:]+):\]\(/\1 /' | while read src link; do d=$(dirname "$src"); [ -f "$d/$link" ] || echo "BROKEN: $src -> $link"; done
flutter test --no-pub test/tool/docs_rulebook_test.dart
```

Expected: no `BROKEN` lines; rulebook test PASS.

- [ ] **Step 6: Commit**

```bash
git add docs CLAUDE.md .github/pull_request_template.md
git commit -m "docs: contributing, security and forms guides; link the rulebook" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: Changelog, roadmap, full verification, hooks exercised

**Files:**
- Modify: `CHANGELOG.md`, `docs/superpowers/2026-12-01-react-gap-roadmap.md`

- [ ] **Step 1: Full local verification**

```bash
flutter test --no-pub
dart analyze --fatal-infos --fatal-warnings
dart run tool/check_architecture.dart
dart run tool/check_native_config.dart
dart run tool/check_design_tokens.dart
dart run tool/check_material_icons.dart
dart run tool/check_rulebook.dart
flutter test --no-pub --coverage && dart run tool/check_coverage.dart --min 75
git diff --name-only --diff-filter=ACMR main -- '*.dart' | grep -v -e '\.g\.dart$' -e '\.freezed\.dart$' -e '^lib/l10n/generated/' | xargs dart format --output=none --set-exit-if-changed
git status --short
```

Expected:
- All tests pass.
- The analyzer reports only the known `unnecessary_import` info.
- The guards are clean, and `check_native_config` reports 16 settings.
- Coverage is ≥ 75 %.
- The format check is clean for the Dart files this branch changed. It deliberately skips untouched files, which the local 3.41 formatter may disagree with CI about; see Global Constraints.
- `git status --short` is clean apart from ignored `coverage/`.

Record the test count and coverage figure for the CHANGELOG and roadmap.

- [ ] **Step 2: Exercise the hooks for real**

```bash
dart run tool/install_hooks.dart
git commit --allow-empty -m "bad message"            # expect: rejected by commit-msg
printf 'void   main( ) {}\n' > tool/_hook_probe.dart
git add tool/_hook_probe.dart
git commit -m "test: hook probe"                     # expect: rejected at "pre-commit: format"
git rm --cached -q tool/_hook_probe.dart && rm tool/_hook_probe.dart
```

Expected: the first commit fails with `is not a Conventional Commit`. The second fails at `pre-commit: format` with the `dart format tool/_hook_probe.dart` hint. No commit is created (`git log --oneline -1` is still Task 7's). Record both outcomes.

- [ ] **Step 3: CHANGELOG entry**

At the top of `CHANGELOG.md` (below the intro paragraph, above `## 2026-12-02 — State and navigation patterns`), add, using today's Kuala Lumpur date:

```md
## 2026-12-03 — Contributor workflow

- Git hooks: `dart run tool/install_hooks.dart` points git at the committed `.githooks/`. `pre-commit` format-checks staged Dart files, runs `dart analyze` and the four guards (docs-only commits skip it); `commit-msg` requires Conventional Commits. `doctor` warns when the hooks are not installed. Guide: `docs/contributing.md`.
- Rulebook: `docs/rules/` (styling, widgets, icons, forms, architecture, localization) shows each rule with Incorrect/Correct code and names its check; `test/tool/docs_rulebook_test.dart` fails when a named check or test case no longer exists.
- New guides: `docs/contributing.md`, `docs/security.md`, `docs/forms.md`.
- CI fails below 75 % line coverage of handwritten code (`tool/check_coverage.dart`; measured <figure> %).
- `check_design_tokens` also flags literal font sizes, icon sizes and animation durations.
- Goldens for `AppButton`, `AppCard`, `AppListTile`, `AppTextField` and `AppEmptyState` in light and dark, with a 0.5 % cross-platform tolerance (`test/goldens/`).
- A test fails on unused ARB keys; 38 unused keys (old forgot-password, OTP, reset, chat, media-picker and validator strings) were removed from all three ARBs.
```

Replace `<figure>` with the Step 1 coverage figure.

- [ ] **Step 4: Roadmap**

In `docs/superpowers/2026-12-01-react-gap-roadmap.md`:

1. Line 3 status: `Status: **sub-projects 1-3 done; sub-project 4 done on branch `feat/contributor-workflow` (PR pending).**`
2. Status log row 4: `| 4 | Contributor workflow | Done on branch (PR pending) | [spec](specs/2026-12-03-contributor-workflow-design.md) | [plan](plans/2026-12-03-contributor-workflow.md) | 2026-12-03 |`
3. Append a carry-forward entry:

```md
- **Sub-project 4 (2026-12-03):**
  - **Hooks.** `.githooks/` shims → `tool/hooks.dart`; install with `dart run tool/install_hooks.dart` (`core.hooksPath`). Pre-commit: staged-file format, `dart analyze --fatal-infos --fatal-warnings`, four guards; skipped for docs-only commits; `BEDROCK_SKIP_HOOKS=1` or `--no-verify` bypass. On the local Flutter 3.41 the analyze step fails on the known `unnecessary_import` info, so hooks are only practical after upgrading to 3.44.6.
  - **Rulebook.** `docs/rules/*.md`; `tool/check_rulebook.dart` + `test/tool/docs_rulebook_test.dart`. Renaming a guard test case now requires updating the rule page that cites it.
  - **Coverage floor** 75 % of handwritten lines (`tool/check_coverage.dart`, `--min` in `ci.yml`); measured <figure> % on 2026-12-03.
  - **Goldens** in `test/goldens/` with a folder-scoped 0.5 % tolerant comparator; CI uploads `golden-failures` on mismatch. <State here whether the first CI run passed on Linux without regeneration.>
  - **Token guard** now also covers `fontSize`, icon `size`/`iconSize` and `duration`-family parameters.
  - **ARB.** Unused-key test added; 38 keys removed.
  - Deferred: commit-message linting on CI; goldens for whole screens; a pre-push test hook.
```

Fill both placeholders with the real figure, and update the golden sentence after CI has run.

- [ ] **Step 5: Commit (docs-only, so the installed pre-commit hook skips)**

```bash
git add CHANGELOG.md docs/superpowers/2026-12-01-react-gap-roadmap.md
git commit -m "docs: changelog and roadmap for contributor workflow" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

Expected: the commit-msg hook accepts it, the pre-commit hook exits immediately (docs only), and the commit is created.

- [ ] **Step 6: Uninstall the hooks on this machine**

```bash
dart run tool/install_hooks.dart --uninstall
```

The local Flutter 3.41 would make the analyze step block every code commit. Tell the owner and let them reinstall after upgrading.

- [ ] **Step 7: Stop for the owner**

Report: test count, coverage figure, the hook-probe results, and anything not verifiable locally (Build iOS, goldens on Linux). Ask for the go-ahead to push `feat/contributor-workflow` and open a PR. **Do not push without it.**

After the PR's CI runs:
- **Build iOS:** if it fails, investigate sub-project 3's native changes first (`Info.plist` deep-link keys, `connectivity_plus` 7.3.1 via Swift packages, the pbxproj). A fix lands as its own commit with its own CHANGELOG line.
- **Goldens:** if they fail on Linux, download the `golden-failures` artifact, regenerate, and record it in the roadmap. Do not raise the tolerance.
