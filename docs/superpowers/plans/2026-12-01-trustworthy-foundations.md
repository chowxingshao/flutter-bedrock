# Trustworthy Foundations Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `tool/generate.dart` emit a wired feature slice and component that pass every check with no manual edits, enforce the "theme tokens only" rule with a guard, and remove stale references.

**Architecture:** The generator becomes a small library under `tool/generator/` (names, imports, templates, wiring, plan) driven by real template files in `tool/templates/`. It builds a complete in-memory `GenerationPlan` (new files plus edits to anchored files and ARBs), validates everything, then writes. A separate text-scanning guard, `tool/check_design_tokens.dart`, enforces spacing, radius and colour tokens. `tool/verify_generators.dart` proves the generators end-to-end in a throwaway copy, locally and in CI.

**Tech Stack:** Dart 3.11 / Flutter 3.44.6, `dart:io` + `dart:convert` only for tools, `flutter_test`, Riverpod 3.2.1, go_router, gen-l10n, GitHub Actions.

**Spec:** [docs/superpowers/specs/2026-12-01-trustworthy-foundations-design.md](../specs/2026-12-01-trustworthy-foundations-design.md). Roadmap: [docs/superpowers/2026-12-01-react-gap-roadmap.md](../2026-12-01-react-gap-roadmap.md), sub-project 1.

## Global Constraints

- Flutter is pinned by `.flutter-version` (3.44.6); Dart SDK `^3.11.4`. Add **no** dependencies; do not edit `pubspec.yaml`.
- `pubspec.lock` already has an unrelated uncommitted change. Never stage it. Stage explicit paths only; never `git add -A` or `git add .`.
- `flutter analyze --fatal-infos --fatal-warnings` must stay clean for `lib/`, `test/` and `tool/` (very_good_analysis). If a lint flags code from this plan, fix the style without changing behavior and note it in the Ledger.
- Every user-facing string goes through ARB files in **all three** locales (`app_en.arb`, `app_ms.arb`, `app_zh.arb`); run `flutter gen-l10n` and commit `lib/l10n/generated/`. Generated code is never hand-edited.
- App, feature and catalog code uses shared widgets from `lib/shared/widgets` and `AppSpacing`/`AppRadius`/`context.appColors` tokens only.
- Generator refusals throw `GeneratorException` (defined in Task 5); bad names throw `FormatException`. A refused run writes nothing.
- Anchor markers are exactly `// bedrock:anchor route-constants` (in `lib/app/router/routes.dart`) and `// bedrock:anchor routes` (in `lib/app/router/app_router.dart`).
- Do not push, publish or release. iOS/macOS checks cannot run on this Windows machine: report them as not run.
- Commit messages follow Conventional Commits and end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- `CHANGELOG.md` gets one entry dated with the Kuala Lumpur date (`TZ=Asia/Kuala_Lumpur date +%F`), in the existing `## YYYY-MM-DD — Title` format.
- Commands below are written for Git Bash; run them from the repository root `flutter-bedrock/`.

## File Structure

| Path | Status | Responsibility |
| --- | --- | --- |
| `tool/generator/names.dart` | new | Name validation, case conversions, placeholder maps, package name |
| `tool/generator/imports.dart` | new | `newlineOf`, `sortImportBlock` |
| `tool/generator/templates.dart` | new | Render `*.tmpl` trees with path/content placeholders |
| `tool/generator/wiring.dart` | new | Anchor constants, `insertAtAnchor`, `addImport`, `insertArbEntries` |
| `tool/generator/plan.dart` | new | `GeneratorException`, `GenerationPlan`, `checkCreateTargets`, `writePlan` |
| `tool/generate.dart` | rewrite | `generateFeature`, `generateComponent`, CLI `main` |
| `tool/templates/feature/**.tmpl` | new | Seven feature templates (5 lib, 2 test) |
| `tool/templates/component/**.tmpl` | new | Component template |
| `tool/check_design_tokens.dart` | new | Token guard library + CLI |
| `tool/verify_generators.dart` | new | End-to-end generator verification in a temp copy |
| `test/tool/generator_anchors_test.dart` | new | Each anchor exists exactly once |
| `test/tool/generator_helpers_test.dart` | new | names/imports/templates unit tests |
| `test/tool/generator_wiring_test.dart` | new | wiring unit tests |
| `test/tool/generate_test.dart` | rewrite | Full plan tests against copies of the real files |
| `test/tool/design_tokens_test.dart` | new | Guard fixtures + real tree |
| `test/l10n_test.dart` | modify | ARB key parity |
| `lib/app/router/routes.dart`, `app_router.dart` | modify | Anchors, stale constants removed |
| `lib/app/shell/main_shell.dart`, `lib/core/network/api_endpoints.dart` | modify | Stale `_template` references |
| `lib/l10n/app_*.arb` + `lib/l10n/generated/**` | modify | Remove four unused keys |
| 8 screens/catalog files, `app_modal_blur.dart`, `app_scaffold.dart` | modify | Token fixes |
| `.github/workflows/ci.yml` | modify | `guards` step + `generators` job |
| `docs/generators.md` | new | Generator guide |
| `docs/ui-conventions.md`, `docs/README.md`, `docs/ci-cd.md`, `docs/react-bedrock-parity.md`, `README.md`, `CLAUDE.md`, `.github/pull_request_template.md`, `CHANGELOG.md`, roadmap | modify | Documentation |

---

### Task 0: Branch and commit the design documents

**Files:**
- Commit: `docs/superpowers/2026-12-01-react-gap-roadmap.md`, `docs/superpowers/specs/2026-12-01-trustworthy-foundations-design.md`, `docs/superpowers/plans/2026-12-01-trustworthy-foundations.md`

- [ ] **Step 1: Create the branch**

```bash
git switch -c feat/trustworthy-foundations
git status --short
```
Expected: ` M pubspec.lock` plus the three untracked docs. Leave `pubspec.lock` alone.

- [ ] **Step 2: Commit the docs**

```bash
git add docs/superpowers/2026-12-01-react-gap-roadmap.md docs/superpowers/specs/2026-12-01-trustworthy-foundations-design.md docs/superpowers/plans/2026-12-01-trustworthy-foundations.md
git commit -m "docs: add React gap roadmap and trustworthy foundations design and plan

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 1: ARB key parity test and unused key removal

**Files:**
- Modify: `test/l10n_test.dart`
- Modify: `lib/l10n/app_en.arb`, `lib/l10n/app_ms.arb`, `lib/l10n/app_zh.arb` (lines 4, 6, 7, 8 in each)
- Regenerate: `lib/l10n/generated/*.dart`

**Interfaces:**
- Produces: a test guaranteeing every `lib/l10n/*.arb` has the same non-`@` keys as `app_en.arb` (Task 7's generator relies on it).

- [ ] **Step 1: Add the parity test**

In `test/l10n_test.dart`, add these imports at the top (keep the existing ones, alphabetical, `dart:` first):

```dart
import 'dart:convert';
import 'dart:io';
```

Add this test inside `main()`, after the existing `ships translations for every supported locale` test:

```dart
  test('every ARB file has the same message keys as app_en.arb', () {
    Set<String> keysOf(File file) =>
        (jsonDecode(file.readAsStringSync()) as Map<String, dynamic>).keys
            .where((key) => !key.startsWith('@'))
            .toSet();
    final arbs = Directory('lib/l10n')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.arb'))
        .toList();
    final english = keysOf(arbs.singleWhere((f) => f.path.endsWith('app_en.arb')));
    final problems = <String>[];
    for (final arb in arbs) {
      final keys = keysOf(arb);
      final missing = english.difference(keys);
      final extra = keys.difference(english);
      if (missing.isNotEmpty) {
        problems.add('${arb.path} is missing: ${missing.join(', ')}');
      }
      if (extra.isNotEmpty) {
        problems.add('${arb.path} has keys app_en.arb lacks: ${extra.join(', ')}');
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
```

- [ ] **Step 2: Run it**

Run: `flutter test test/l10n_test.dart`
Expected: PASS (the ARBs are in parity today). If it FAILS, the message lists real missing keys: add a translation for each listed key to the listed file, and record it in the Ledger.

- [ ] **Step 3: Prove the test can fail**

Temporarily delete the line whose key is `"tabSettings"` from `lib/l10n/app_ms.arb`, run `flutter test test/l10n_test.dart`, and confirm FAIL with `app_ms.arb is missing: tabSettings`. Restore the line with `git checkout -- lib/l10n/app_ms.arb`.

- [ ] **Step 4: Confirm the four keys are unused**

Run: `grep -rn -E "\b(tabHome|homeWelcome|homeWelcomeSubtitle|homeViewExample)\b" lib test --include=*.dart | grep -v l10n/generated`
Expected: no output. If anything prints, keep that key and note it in the Ledger.

- [ ] **Step 5: Remove the keys**

In each of `app_en.arb`, `app_ms.arb`, `app_zh.arb`, delete the four lines whose keys are `"tabHome"`, `"homeWelcome"`, `"homeWelcomeSubtitle"`, `"homeViewExample"` (lines 4, 6, 7, 8; line 5 `"tabSettings"` stays). They have no `@` metadata entries.

- [ ] **Step 6: Regenerate and test**

Run:
```bash
flutter gen-l10n
flutter analyze --fatal-infos --fatal-warnings
flutter test test/l10n_test.dart
```
Expected: analyzer clean, tests PASS.

- [ ] **Step 7: Commit**

```bash
git add test/l10n_test.dart lib/l10n/app_en.arb lib/l10n/app_ms.arb lib/l10n/app_zh.arb lib/l10n/generated
git commit -m "test: enforce ARB key parity and drop unused home strings

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Route anchors and stale reference cleanup

**Files:**
- Create: `tool/generator/wiring.dart` (constants only; Task 6 adds functions)
- Create: `test/tool/generator_anchors_test.dart`
- Modify: `lib/app/router/routes.dart` (whole file), `lib/app/router/app_router.dart:30`, `lib/app/shell/main_shell.dart:12-13`, `lib/core/network/api_endpoints.dart:3-6,26-27`

**Interfaces:**
- Produces (in `tool/generator/wiring.dart`):
  - `const String routeConstantsAnchor = '// bedrock:anchor route-constants';`
  - `const String routesAnchor = '// bedrock:anchor routes';`
  - `const String routesFile = 'lib/app/router/routes.dart';`
  - `const String routerFile = 'lib/app/router/app_router.dart';`
  - `const Map<String, String> anchors` (file → marker)

- [ ] **Step 1: Create the anchor constants**

`tool/generator/wiring.dart`:

```dart
/// Markers `tool/generate.dart` inserts code above. Never rename or delete
/// them: `test/tool/generator_anchors_test.dart` fails if one goes missing.
const routeConstantsAnchor = '// bedrock:anchor route-constants';
const routesAnchor = '// bedrock:anchor routes';

const routesFile = 'lib/app/router/routes.dart';
const routerFile = 'lib/app/router/app_router.dart';

/// Every anchored file and the marker it must contain exactly once.
const anchors = {routesFile: routeConstantsAnchor, routerFile: routesAnchor};
```

- [ ] **Step 2: Write the failing anchor test**

`test/tool/generator_anchors_test.dart`:

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/generator/wiring.dart';

void main() {
  for (final MapEntry(key: file, value: marker) in anchors.entries) {
    test('$file contains "$marker" exactly once', () {
      final hits = File(file)
          .readAsLinesSync()
          .where((line) => line.trim() == marker);
      expect(
        hits,
        hasLength(1),
        reason: 'tool/generate.dart inserts code above this marker; restore it.',
      );
    });
  }
}
```

- [ ] **Step 3: Run it to see it fail**

Run: `flutter test test/tool/generator_anchors_test.dart`
Expected: FAIL for both files (0 hits).

- [ ] **Step 4: Confirm the stale symbols are unused**

Run:
```bash
for s in example exampleName forgotPassword forgotPasswordName otpVerification otpVerificationName resetPassword resetPasswordName publicRoutes; do printf "%s: " $s; grep -rn --include=*.dart -E "Routes\.$s\b" lib test | wc -l; done
grep -rn "ApiEndpoints.examples" lib test | wc -l
```
Expected: every count `0`. Keep any symbol whose count is not 0 and note it in the Ledger.

- [ ] **Step 5: Rewrite `lib/app/router/routes.dart`**

Replace the whole file with:

```dart
/// Centralised route paths and names. Reference these constants instead of
/// hard-coding path strings at call sites (`context.goNamed(Routes.homeName)`).
abstract final class Routes {
  static const splash = '/';
  static const splashName = 'splash';

  static const login = '/login';
  static const loginName = 'login';

  // Bottom-nav tabs (inside the main shell).
  static const home = '/home';
  static const homeName = 'home';

  static const settings = '/settings';
  static const settingsName = 'settings';

  // Routes pushed over the shell. `tool/generate.dart feature` inserts its
  // constants above the next line; keep it (docs/generators.md).
  // bedrock:anchor route-constants
}
```

- [ ] **Step 6: Add the router anchor**

In `lib/app/router/app_router.dart`, directly after the line `    routes: [` (line 30, the top-level list), insert:

```dart
      // Routes pushed over the shell. `tool/generate.dart feature` inserts
      // its GoRoutes above the next line; keep it (docs/generators.md).
      // bedrock:anchor routes
```

- [ ] **Step 7: Fix the stale comments**

In `lib/app/shell/main_shell.dart`, replace:

```dart
/// Routes pushed over this shell (e.g. the `_template` example screen) cover
/// the bottom bar.
```
with:
```dart
/// Routes pushed over this shell (the Items form and generated feature
/// screens) cover the bottom bar.
```

In `lib/core/network/api_endpoints.dart`, replace:

```dart
/// minimal set matching the UI scaffolding that does exist (auth screens +
/// the `_template` example feature). Wire these to your own datasources, add
/// your own endpoints alongside them, and delete what you don't need.
```
with:
```dart
/// minimal set matching the UI scaffolding that does exist (the auth
/// screens). Wire these to your own datasources, add your own endpoints
/// alongside them, and delete what you don't need.
```
and delete these lines (plus the blank line before them):
```dart
  // `_template` example feature (see `features/_template`).
  static const examples = '/examples';
```

- [ ] **Step 8: Verify**

Run:
```bash
grep -rn "_template" lib --include=*.dart | grep -v l10n/generated
flutter analyze --fatal-infos --fatal-warnings
flutter test test/tool/generator_anchors_test.dart test/app
```
Expected: no `_template` output; analyzer clean; tests PASS.

- [ ] **Step 9: Commit**

```bash
git add tool/generator/wiring.dart test/tool/generator_anchors_test.dart lib/app/router/routes.dart lib/app/router/app_router.dart lib/app/shell/main_shell.dart lib/core/network/api_endpoints.dart
git commit -m "refactor: add generator route anchors and remove stale template references

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: Design-token guard

**Files:**
- Create: `tool/check_design_tokens.dart`
- Create: `test/tool/design_tokens_test.dart`

**Interfaces:**
- Produces:
  - `String blankCommentsAndStrings(String source)`
  - `Map<double, String> parseTokenScale(String source)`
  - `bool isInTokenScope(String path)` (path relative, `/`-separated)
  - `List<String> tokenViolations(String file, String source, {required Map<double, String> spacing, required Map<double, String> radius})` returning `'<file>:<line>: <message>'`
  - `List<String> scanTree(Directory root)` (sorted violations for `root/lib`)
  - CLI: `dart run tool/check_design_tokens.dart` exits 1 on violations

- [ ] **Step 1: Write the failing tests**

`test/tool/design_tokens_test.dart`:

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_design_tokens.dart';

void main() {
  final spacing = parseTokenScale(
    File('lib/shared/theme/resources/app_spacing.dart').readAsStringSync(),
  );
  final radius = parseTokenScale(
    File('lib/shared/theme/resources/app_radius.dart').readAsStringSync(),
  );
  List<String> scan(String source) => tokenViolations(
    'lib/features/demo/demo.dart',
    source,
    spacing: spacing,
    radius: radius,
  );

  test('parses the token scales from the theme files', () {
    expect(spacing, {
      4.0: 'xs',
      8.0: 'sm',
      16.0: 'md',
      24.0: 'lg',
      32.0: 'xl',
      48.0: 'xxl',
    });
    expect(radius[12.0], 'md');
  });

  group('flags', () {
    test('a numeric SizedBox gap and names the token', () {
      expect(scan('const SizedBox(height: 16);'), [
        'lib/features/demo/demo.dart:1: SizedBox uses 16; use AppSpacing.md',
      ]);
    });

    test('an off-scale value inside a multi-line EdgeInsets call', () {
      final violations = scan(
        'const EdgeInsets.symmetric(\n'
        '  horizontal: AppSpacing.md,\n'
        '  vertical: 12,\n'
        ');',
      );
      expect(violations, hasLength(1));
      expect(
        violations.single,
        startsWith(
          'lib/features/demo/demo.dart:3: EdgeInsets.symmetric uses 12, '
          'which is not on the AppSpacing scale (xs 4, sm 8, md 16',
        ),
      );
      expect(violations.single, endsWith('// token-ok: <reason>'));
    });

    test('directional insets', () {
      expect(
        scan('EdgeInsetsDirectional.only(start: 8)').single,
        endsWith('use AppSpacing.sm'),
      );
    });

    test('radius literals', () {
      expect(
        scan('BorderRadius.circular(12)').single,
        endsWith('use AppRadius.md'),
      );
      expect(
        scan('Radius.circular(3)').single,
        contains('not on the AppRadius scale'),
      );
    });

    test('raw colours', () {
      expect(scan('const Color(0xFF112233)'), hasLength(1));
      expect(scan('Color.fromARGB(255, 0, 0, 0)'), hasLength(1));
      expect(
        scan('Colors.black.withValues(alpha: 0.5)').single,
        contains('Colors.black is a raw colour'),
      );
    });

    test('a token-ok marker without a reason', () {
      expect(
        scan('const SizedBox(height: 12), // token-ok'),
        contains(contains('token-ok needs a reason')),
      );
    });
  });

  group('allows', () {
    for (final source in [
      'const SizedBox(height: AppSpacing.md)',
      'SizedBox(width: double.infinity)',
      'const SizedBox(child: Text("x", style: TextStyle(fontSize: 14)))',
      'EdgeInsets.all(0)',
      'EdgeInsets.zero',
      'BorderRadius.circular(AppRadius.lg * t)',
      'context.appColors.primary',
      'AppColors.light.primary',
      'Colors.transparent',
      '// SizedBox(height: 16)',
      "final s = 'SizedBox(height: 16) Colors.black';",
      'final s = r"EdgeInsets.all(8)";',
      "final s = '''\nColors.black\n''';",
      '/* Color(0xFF000000) */',
      'const SizedBox(height: 12), // token-ok: matches the brand spec',
      '// token-ok: matches the brand spec\nconst SizedBox(height: 12),',
    ]) {
      test(source, () => expect(scan(source), isEmpty));
    }
  });

  test('scope skips theme, generated and l10n output', () {
    expect(isInTokenScope('lib/features/items/x.dart'), isTrue);
    expect(isInTokenScope('lib/shared/widgets/x.dart'), isTrue);
    expect(isInTokenScope('lib/shared/theme/resources/app_colors.dart'), isFalse);
    expect(isInTokenScope('lib/l10n/generated/app_localizations.dart'), isFalse);
    expect(isInTokenScope('lib/core/storage/app_database.g.dart'), isFalse);
    expect(isInTokenScope('test/x.dart'), isFalse);
  });

  test('blanking keeps offsets and line breaks', () {
    const source = "a('b') // c\nd";
    final blanked = blankCommentsAndStrings(source);
    expect(blanked.length, source.length);
    expect(blanked, "a(   )     \nd");
  });
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `flutter test test/tool/design_tokens_test.dart`
Expected: FAIL to compile (`tool/check_design_tokens.dart` does not exist).

- [ ] **Step 3: Implement the guard**

`tool/check_design_tokens.dart`:

```dart
import 'dart:io';

// Enforces the design-token rule (docs/ui-conventions.md): spacing, radius
// and colours in `lib/` come from `AppSpacing`, `AppRadius` and
// `context.appColors`, not literals. A line is exempt when it, or the line
// directly above it, carries `// token-ok: <reason>`.

final _spacingCall = RegExp(
  r'(?<![\w.$])(SizedBox(?:\.square|\.fromSize)?|EdgeInsets(?:Directional)?\.\w+)\s*\(',
);
final _radiusCall = RegExp(
  r'(?<![\w.$])(BorderRadius(?:Directional)?\.circular|Radius\.(?:circular|elliptical))\s*\(',
);
final _rawColour = RegExp(
  r'(?<![\w.$])(?:Color(?:\.fromARGB|\.fromRGBO)?\s*\(|Colors\.\w+)',
);
final _number = RegExp(r'(?<![\w.$])\d+(?:\.\d+)?(?![\w.])');
final _sizeArgument = RegExp(r'^\s*(?:width|height|dimension|size)\s*:');
final _tokenOk = RegExp(r'//\s*token-ok\b(?::(.*))?');
final _scaleEntry = RegExp(r'static const double (\w+) = (\d+(?:\.\d+)?);');
final _identifierChar = RegExp(r'[\w$]');

/// Reads `static const double name = value;` entries: value → name.
Map<double, String> parseTokenScale(String source) => {
  for (final match in _scaleEntry.allMatches(source))
    double.parse(match.group(2)!): match.group(1)!,
};

/// Whether [path] (relative, `/`-separated) is checked by the guard.
bool isInTokenScope(String path) =>
    path.startsWith('lib/') &&
    path.endsWith('.dart') &&
    !path.startsWith('lib/shared/theme/') &&
    !path.startsWith('lib/l10n/generated/') &&
    !path.endsWith('.g.dart') &&
    !path.endsWith('.freezed.dart');

class _Frame {
  _Frame.string(this.delimiter, {required this.raw}) : isInterpolation = false;
  _Frame.interpolation() : delimiter = '', raw = false, isInterpolation = true;

  final String delimiter;
  final bool raw;
  final bool isInterpolation;
  int braces = 0;
}

/// Replaces every comment and string-literal character with a space, keeping
/// line breaks, so offsets and line numbers still match [source]. Code inside
/// `${...}` interpolations is kept.
String blankCommentsAndStrings(String source) {
  final out = StringBuffer();
  final stack = <_Frame>[];
  var i = 0;
  void keep(int count) {
    out.write(source.substring(i, i + count));
    i += count;
  }

  void blank(int count) {
    final end = i + count > source.length ? source.length : i + count;
    for (var k = i; k < end; k++) {
      final char = source[k];
      out.write(char == '\n' || char == '\r' ? char : ' ');
    }
    i = end;
  }

  while (i < source.length) {
    final frame = stack.isEmpty ? null : stack.last;
    if (frame == null || frame.isInterpolation) {
      if (source.startsWith('//', i)) {
        final end = source.indexOf('\n', i);
        blank((end == -1 ? source.length : end) - i);
        continue;
      }
      if (source.startsWith('/*', i)) {
        var depth = 0;
        var j = i;
        while (j < source.length) {
          if (source.startsWith('/*', j)) {
            depth++;
            j += 2;
          } else if (source.startsWith('*/', j)) {
            depth--;
            j += 2;
            if (depth == 0) break;
          } else {
            j++;
          }
        }
        blank(j - i);
        continue;
      }
      final raw =
          source[i] == 'r' &&
          i + 1 < source.length &&
          (source[i + 1] == "'" || source[i + 1] == '"') &&
          (i == 0 || !_identifierChar.hasMatch(source[i - 1]));
      final quoteAt = raw ? i + 1 : i;
      final quote = source[quoteAt];
      if (quote == "'" || quote == '"') {
        final delimiter = source.startsWith(quote * 3, quoteAt)
            ? quote * 3
            : quote;
        blank(quoteAt - i + delimiter.length);
        stack.add(_Frame.string(delimiter, raw: raw));
        continue;
      }
      if (frame != null && source[i] == '{') {
        frame.braces++;
        keep(1);
        continue;
      }
      if (frame != null && source[i] == '}') {
        if (frame.braces == 0) {
          stack.removeLast();
          blank(1);
        } else {
          frame.braces--;
          keep(1);
        }
        continue;
      }
      keep(1);
      continue;
    }
    if (!frame.raw && source[i] == r'\') {
      blank(2);
      continue;
    }
    if (source.startsWith(frame.delimiter, i)) {
      blank(frame.delimiter.length);
      stack.removeLast();
      continue;
    }
    if (!frame.raw && source.startsWith(r'${', i)) {
      blank(2);
      stack.add(_Frame.interpolation());
      continue;
    }
    blank(1);
  }
  return out.toString();
}

int _matchingParen(String code, int open) {
  var depth = 0;
  for (var i = open; i < code.length; i++) {
    if (code[i] == '(') {
      depth++;
    } else if (code[i] == ')') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return code.length;
}

/// The depth-0 arguments between [open] and [close]: (offset, text).
List<({int offset, String text})> _arguments(String code, int open, int close) {
  final arguments = <({int offset, String text})>[];
  var depth = 0;
  var start = open + 1;
  for (var i = open + 1; i < close; i++) {
    final char = code[i];
    if (char == '(' || char == '[' || char == '{') {
      depth++;
    } else if (char == ')' || char == ']' || char == '}') {
      depth--;
    } else if (char == ',' && depth == 0) {
      arguments.add((offset: start, text: code.substring(start, i)));
      start = i + 1;
    }
  }
  arguments.add((offset: start, text: code.substring(start, close)));
  return arguments;
}

String _format(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : '$value';

String _describe(Map<double, String> scale) => scale.entries
    .map((entry) => '${entry.value} ${_format(entry.key)}')
    .join(', ');

/// Violations in one file, as `'<file>:<line>: <message>'`.
List<String> tokenViolations(
  String file,
  String source, {
  required Map<double, String> spacing,
  required Map<double, String> radius,
}) {
  final code = blankCommentsAndStrings(source);
  final lines = source.split('\n');
  final violations = <String>[];
  final exempt = <int>{};
  for (var index = 0; index < lines.length; index++) {
    final marker = _tokenOk.firstMatch(lines[index]);
    if (marker == null) continue;
    if ((marker.group(1) ?? '').trim().isEmpty) {
      violations.add(
        '$file:${index + 1}: token-ok needs a reason: // token-ok: <why>',
      );
      continue;
    }
    exempt
      ..add(index + 1)
      ..add(index + 2);
  }

  final reported = <int>{};
  void report(int offset, String message) {
    final line = '\n'.allMatches(code.substring(0, offset)).length + 1;
    if (exempt.contains(line) || !reported.add(offset)) return;
    violations.add('$file:$line: $message');
  }

  void checkCalls(RegExp call, Map<double, String> scale, String tokens) {
    for (final match in call.allMatches(code)) {
      final name = match.group(1)!;
      final open = match.end - 1;
      final close = _matchingParen(code, open);
      for (final argument in _arguments(code, open, close)) {
        if (name.startsWith('SizedBox') &&
            !_sizeArgument.hasMatch(argument.text)) {
          continue;
        }
        for (final number in _number.allMatches(argument.text)) {
          final literal = number.group(0)!;
          final value = double.parse(literal);
          if (value == 0) continue;
          final token = scale[value];
          report(
            argument.offset + number.start,
            token != null
                ? '$name uses $literal; use $tokens.$token'
                : '$name uses $literal, which is not on the $tokens scale '
                      '(${_describe(scale)}); add a token or justify it with '
                      '// token-ok: <reason>',
          );
        }
      }
    }
  }

  checkCalls(_spacingCall, spacing, 'AppSpacing');
  checkCalls(_radiusCall, radius, 'AppRadius');
  for (final match in _rawColour.allMatches(code)) {
    final name = match.group(0)!.replaceAll(RegExp(r'\s*\($'), '');
    if (name == 'Colors.transparent') continue;
    report(match.start, '$name is a raw colour; use a context.appColors token');
  }
  return violations;
}

/// Every violation under `root/lib`, sorted.
List<String> scanTree(Directory root) {
  String read(String path) => File('${root.path}/$path').readAsStringSync();
  final spacing = parseTokenScale(
    read('lib/shared/theme/resources/app_spacing.dart'),
  );
  final radius = parseTokenScale(
    read('lib/shared/theme/resources/app_radius.dart'),
  );
  final rootPath = root.absolute.path.replaceAll(r'\', '/');
  final violations = <String>[];
  for (final file
      in Directory('${root.path}/lib').listSync(recursive: true).whereType<File>()) {
    final path = file.absolute.path
        .replaceAll(r'\', '/')
        .substring(rootPath.length + 1);
    if (!isInTokenScope(path)) continue;
    violations.addAll(
      tokenViolations(path, file.readAsStringSync(), spacing: spacing, radius: radius),
    );
  }
  return violations..sort();
}

void main() {
  final violations = scanTree(Directory.current);
  if (violations.isEmpty) {
    stdout.writeln('Design tokens clean: no raw spacing, radius or colours.');
    return;
  }
  stderr
    ..writeln(violations.join('\n'))
    ..writeln(
      '\n${violations.length} design-token violation(s). '
      'See docs/ui-conventions.md.',
    );
  exitCode = 1;
}
```

- [ ] **Step 4: Run the tests**

Run: `flutter test test/tool/design_tokens_test.dart`
Expected: PASS.

- [ ] **Step 5: Format and analyze**

Run:
```bash
dart format tool/check_design_tokens.dart test/tool/design_tokens_test.dart
flutter analyze --fatal-infos --fatal-warnings
```
Expected: clean.

- [ ] **Step 6: Commit**

```bash
git add tool/check_design_tokens.dart test/tool/design_tokens_test.dart
git commit -m "feat: add design-token guard for spacing, radius and colours

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Fix existing token violations and enforce on the real tree

**Files:**
- Modify: `test/tool/design_tokens_test.dart` (add real-tree test)
- Modify: `lib/app/screens/settings_screen.dart`, `lib/catalog/catalog_app.dart`, `lib/catalog/catalog_examples.dart`, `lib/catalog/motion_example.dart`, `lib/features/auth/presentation/screens/login_screen.dart`, `lib/features/items/presentation/screens/items_screen.dart`, `lib/features/items/presentation/screens/item_detail_screen.dart`, `lib/features/items/presentation/screens/item_form_screen.dart`, `lib/shared/widgets/overlays/app_modal_blur.dart`, `lib/shared/widgets/layouts/app_scaffold/app_scaffold.dart`
- Modify: `.github/workflows/ci.yml` (`guards` job)

**Interfaces:**
- Consumes: `scanTree(Directory)` from Task 3.

- [ ] **Step 1: Add the real-tree test**

Append inside `main()` of `test/tool/design_tokens_test.dart`:

```dart
  test('lib/ has no design-token violations', () {
    final violations = scanTree(Directory.current);
    expect(violations, isEmpty, reason: violations.join('\n'));
  });
```

- [ ] **Step 2: Run it to see it fail**

Run: `dart run tool/check_design_tokens.dart`
Expected: exit 1 listing about 26 violations, including the 24 below plus `app_modal_blur.dart:29` and `app_scaffold.dart:370`. Save the output in the Ledger.

- [ ] **Step 3: Replace spacing literals with tokens**

Each value maps to `AppSpacing`: `8 → AppSpacing.sm`, `16 → AppSpacing.md`, `24 → AppSpacing.lg`. Edit exactly these lines (line numbers from the 2026-12-01 baseline):

| File | Lines | Before → after |
| --- | --- | --- |
| `lib/app/screens/settings_screen.dart` | 45, 60 | `SizedBox(height: 24)` → `SizedBox(height: AppSpacing.lg)` |
| `lib/catalog/catalog_app.dart` | 74 | `EdgeInsets.all(16)` → `EdgeInsets.all(AppSpacing.md)` |
| `lib/catalog/catalog_examples.dart` | 408 | `EdgeInsets.all(16)` → `EdgeInsets.all(AppSpacing.md)` |
| `lib/catalog/catalog_examples.dart` | 411 | `EdgeInsets.only(bottom: 16)` → `EdgeInsets.only(bottom: AppSpacing.md)` |
| `lib/catalog/motion_example.dart` | 26, 35, 43 | `SizedBox(height: 16)` → `SizedBox(height: AppSpacing.md)` |
| `lib/features/auth/presentation/screens/login_screen.dart` | 70, 91 | `SizedBox(height: 24)` → `SizedBox(height: AppSpacing.lg)` |
| same | 78 | `SizedBox(height: 16)` → `SizedBox(height: AppSpacing.md)` |
| same | 88 | `EdgeInsets.symmetric(vertical: 16)` → `EdgeInsets.symmetric(vertical: AppSpacing.md)` |
| `lib/features/items/presentation/screens/items_screen.dart` | 38 | `SizedBox(height: 16)` → `SizedBox(height: AppSpacing.md)` |
| same | 47, 61 | `SizedBox(height: 8)` → `SizedBox(height: AppSpacing.sm)` |
| same | 69 | `EdgeInsets.only(bottom: 8)` → `EdgeInsets.only(bottom: AppSpacing.sm)` |
| `lib/features/items/presentation/screens/item_detail_screen.dart` | 74, 76 | `SizedBox(height: 16)` → `SizedBox(height: AppSpacing.md)` |
| same | 78 | `SizedBox(height: 24)` → `SizedBox(height: AppSpacing.lg)` |
| `lib/features/items/presentation/screens/item_form_screen.dart` | 117, 131 | `SizedBox(height: 16)` → `SizedBox(height: AppSpacing.md)` |
| same | 145 | `EdgeInsets.symmetric(vertical: 16)` → `EdgeInsets.symmetric(vertical: AppSpacing.md)` |
| same | 152 | `SizedBox(height: 24)` → `SizedBox(height: AppSpacing.lg)` |

`const` stays valid because the `AppSpacing` members are `static const double`.

In each of those 8 files, add this import in alphabetical position among the `package:flutter_bedrock/...` imports:

```dart
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
```

- [ ] **Step 4: Justify the one off-scale gap**

`lib/features/items/presentation/screens/item_detail_screen.dart:92` is `const SizedBox(height: 12),`. 12 is not on the spacing scale, and changing it would change the layout. Change the line to:

```dart
              const SizedBox(height: 12), // token-ok: existing detail layout; not on the spacing scale
```

Keep the existing indentation.

- [ ] **Step 5: Fix the two raw colours**

In `lib/shared/widgets/overlays/app_modal_blur.dart`, replace:

```dart
          child: const ColoredBox(color: Color(0x00000000)),
```
with:
```dart
          child: const ColoredBox(color: Colors.transparent),
```

In `lib/shared/widgets/layouts/app_scaffold/app_scaffold.dart`, replace:

```dart
                      // This one stays hard-coded black on purpose: it's a dim
                      // *over the receding content itself* (any theme), whose
                      // alpha is driven by push-back depth, not the theme.
                      IgnorePointer(
                        child: ColoredBox(
                          color: Colors.black.withValues(alpha: 0.28 * t),
```
with:
```dart
                      IgnorePointer(
                        child: ColoredBox(
                          // token-ok: theme-independent dim over the receding content; alpha follows push-back depth
                          color: Colors.black.withValues(alpha: 0.28 * t),
```

- [ ] **Step 6: Re-run the guard**

Run: `dart run tool/check_design_tokens.dart`
Expected: `Design tokens clean: no raw spacing, radius or colours.`

If anything else is reported (for example a multi-line call or a `SizedBox(child: ..., width: 40)` the baseline grep missed), fix it the same way:
- on-scale value: use the named token and add the import;
- off-scale value: add a `// token-ok: <reason>` on that line or the line above, saying why;
- raw colour: use `context.appColors.<token>`, or `token-ok` when theme-independent by design.

List each extra fix in the Ledger.

- [ ] **Step 7: Add the CI step**

In `.github/workflows/ci.yml`, in the `guards` job, directly after the step named `Icons go through AppIcon` (and its `run:` line), insert:

```yaml
      - name: Design tokens (no raw spacing, radius or colours)
        run: dart run tool/check_design_tokens.dart
```

- [ ] **Step 8: Verify nothing else changed**

Run:
```bash
dart format --output=none --set-exit-if-changed lib test tool
flutter analyze --fatal-infos --fatal-warnings
flutter test
```
Expected: format clean, analyzer clean, all tests PASS (the values are identical, so widget tests and screenshots are unaffected).

- [ ] **Step 9: Commit**

```bash
git add test/tool/design_tokens_test.dart .github/workflows/ci.yml lib/app/screens/settings_screen.dart lib/catalog/catalog_app.dart lib/catalog/catalog_examples.dart lib/catalog/motion_example.dart lib/features/auth/presentation/screens/login_screen.dart lib/features/items/presentation/screens/items_screen.dart lib/features/items/presentation/screens/item_detail_screen.dart lib/features/items/presentation/screens/item_form_screen.dart lib/shared/widgets/overlays/app_modal_blur.dart lib/shared/widgets/layouts/app_scaffold/app_scaffold.dart
git commit -m "refactor: replace raw spacing and colour literals with design tokens

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

Also stage any file fixed in Step 6.

---

### Task 5: Generator helpers (names, imports, templates, plan)

**Files:**
- Create: `tool/generator/names.dart`, `tool/generator/imports.dart`, `tool/generator/templates.dart`, `tool/generator/plan.dart`
- Create: `test/tool/generator_helpers_test.dart`

**Interfaces:**
- Produces:
  - `names.dart`:
    - `void validateName(String value)` throws `FormatException`
    - `String pascalCase(String)`, `String camelCase(String)`, `String kebabCase(String)`, `String words(String)`, `String sentenceCase(String)`
    - `String packageName(Directory root)`
    - `Map<String, String> featurePlaceholders({required String package, required String plural, required String singular})`, keys: `package plural singular Plural Singular pluralCamel pluralKebab pluralWords singularWords`
    - `Map<String, String> componentPlaceholders({required String package, required String name})`, keys: `package name Name`
  - `imports.dart`: `String newlineOf(String source)`, `String sortImportBlock(String source)`
  - `templates.dart`:
    - `String fillPlaceholders(String source, Map<String, String> values)` (`{{key}}`)
    - `String fillPathPlaceholders(String path, Map<String, String> values)` (`__key__`)
    - `Map<String, String> renderTemplates(Directory templateDir, Map<String, String> values)` (relative output path → content; `.dart` outputs get `sortImportBlock`)
  - `plan.dart`:
    - `class GeneratorException implements Exception { final String message; }`
    - `class GenerationPlan { Map<String, String> created; Map<String, String> modified; List<String> nextSteps; List<String> get dartFiles; }`
    - `void checkCreateTargets(Directory root, Iterable<String> paths)`
    - `void writePlan(Directory root, GenerationPlan plan)`

- [ ] **Step 1: Write the failing tests**

`test/tool/generator_helpers_test.dart`:

```dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/generator/imports.dart';
import '../../tool/generator/names.dart';
import '../../tool/generator/plan.dart';
import '../../tool/generator/templates.dart';

Directory tempDir() {
  final dir = Directory.systemTemp.createTempSync('bedrock-helpers-');
  addTearDown(() => dir.deleteSync(recursive: true));
  return dir;
}

void main() {
  group('names', () {
    test('derives every feature placeholder from snake_case names', () {
      expect(
        featurePlaceholders(
          package: 'my_app',
          plural: 'purchase_orders',
          singular: 'purchase_order',
        ),
        {
          'package': 'my_app',
          'plural': 'purchase_orders',
          'singular': 'purchase_order',
          'Plural': 'PurchaseOrders',
          'Singular': 'PurchaseOrder',
          'pluralCamel': 'purchaseOrders',
          'pluralKebab': 'purchase-orders',
          'pluralWords': 'purchase orders',
          'singularWords': 'purchase order',
        },
      );
    });

    test('derives component placeholders', () {
      expect(componentPlaceholders(package: 'my_app', name: 'status_pill'), {
        'package': 'my_app',
        'name': 'status_pill',
        'Name': 'StatusPill',
      });
    });

    test('rejects unusable names', () {
      for (final bad in ['../escape', 'Notes', 'switch', 'with space', '']) {
        expect(
          () => featurePlaceholders(package: 'a', plural: bad, singular: 'note'),
          throwsFormatException,
          reason: bad,
        );
      }
      expect(
        () => featurePlaceholders(package: 'a', plural: 'notes', singular: 'notes'),
        throwsFormatException,
      );
    });

    test('sentence case capitalises only the first letter', () {
      expect(sentenceCase('purchase orders'), 'Purchase orders');
    });

    test('reads the package name from pubspec.yaml', () {
      final root = tempDir();
      File('${root.path}/pubspec.yaml').writeAsStringSync('name: my_app\n');
      expect(packageName(root), 'my_app');
    });
  });

  group('imports', () {
    test('sorts dart, package, then relative imports and keeps the rest', () {
      const source =
          "// header\n"
          "import 'package:b/b.dart';\n"
          "import '../x.dart';\n"
          "import 'dart:io';\n"
          "import 'package:a/a.dart';\n"
          "\n"
          "void main() {}\n";
      expect(
        sortImportBlock(source),
        "// header\n"
        "import 'dart:io';\n"
        "\n"
        "import 'package:a/a.dart';\n"
        "import 'package:b/b.dart';\n"
        "\n"
        "import '../x.dart';\n"
        "\n"
        "void main() {}\n",
      );
    });

    test('keeps CRLF line endings', () {
      const source = "import 'package:b/b.dart';\r\nimport 'dart:io';\r\n";
      expect(
        sortImportBlock(source),
        "import 'dart:io';\r\n\r\nimport 'package:b/b.dart';\r\n",
      );
      expect(newlineOf(source), '\r\n');
    });
  });

  group('templates', () {
    test('fills path and content placeholders and sorts imports', () {
      final dir = tempDir();
      File('${dir.path}/lib/__plural__/__singular__.dart.tmpl')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          "import 'package:{{package}}/b.dart';\n"
          "import 'dart:io';\n"
          "class {{Singular}} {}\n",
        );
      final rendered = renderTemplates(dir, {
        'package': 'app',
        'plural': 'notes',
        'singular': 'note',
        'Singular': 'Note',
      });
      expect(rendered, {
        'lib/notes/note.dart':
            "import 'dart:io';\n\nimport 'package:app/b.dart';\nclass Note {}\n",
      });
    });

    test('refuses leftover placeholders', () {
      final dir = tempDir();
      File('${dir.path}/a.dart.tmpl').writeAsStringSync('{{missing}}');
      expect(
        () => renderTemplates(dir, {'package': 'app'}),
        throwsA(isA<GeneratorException>()),
      );
    });

    test('refuses a missing template directory', () {
      expect(
        () => renderTemplates(Directory('does/not/exist'), {}),
        throwsA(isA<GeneratorException>()),
      );
    });
  });

  group('plan', () {
    test('refuses to overwrite an existing file', () {
      final root = tempDir();
      File('${root.path}/lib/a.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('x');
      expect(
        () => checkCreateTargets(root, ['lib/a.dart']),
        throwsA(isA<GeneratorException>()),
      );
      expect(() => checkCreateTargets(root, ['lib/b.dart']), returnsNormally);
    });

    test('writes created and modified files', () {
      final root = tempDir();
      writePlan(
        root,
        const GenerationPlan(
          created: {'lib/new/a.dart': 'a'},
          modified: {'lib/b.arb': 'b'},
          nextSteps: [],
        ),
      );
      expect(File('${root.path}/lib/new/a.dart').readAsStringSync(), 'a');
      expect(File('${root.path}/lib/b.arb').readAsStringSync(), 'b');
    });

    test('lists only Dart files for formatting', () {
      const plan = GenerationPlan(
        created: {'lib/b.dart': '', 'lib/x.arb': ''},
        modified: {'lib/a.dart': ''},
        nextSteps: [],
      );
      expect(plan.dartFiles, ['lib/a.dart', 'lib/b.dart']);
    });
  });
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `flutter test test/tool/generator_helpers_test.dart`
Expected: FAIL to compile (files missing).

- [ ] **Step 3: Implement `tool/generator/names.dart`**

```dart
import 'dart:io';

import '../name_validation.dart';

final _snakeCase = RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$');

/// Throws [FormatException] unless [value] is a usable lower_snake_case name.
void validateName(String value) {
  if (!_snakeCase.hasMatch(value) || reservedNames.contains(value)) {
    throw FormatException(
      '"$value" must be lower_snake_case and not a reserved word.',
    );
  }
}

String pascalCase(String snake) => snake
    .split('_')
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join();

String camelCase(String snake) {
  final pascal = pascalCase(snake);
  return '${pascal[0].toLowerCase()}${pascal.substring(1)}';
}

String kebabCase(String snake) => snake.replaceAll('_', '-');

String words(String snake) => snake.replaceAll('_', ' ');

String sentenceCase(String text) =>
    '${text[0].toUpperCase()}${text.substring(1)}';

/// The `name:` from `root/pubspec.yaml`.
String packageName(Directory root) {
  final match = RegExp(
    r'^name:\s*(\w+)',
    multiLine: true,
  ).firstMatch(File('${root.path}/pubspec.yaml').readAsStringSync());
  if (match == null) throw const FormatException('pubspec.yaml has no name.');
  return match.group(1)!;
}

Map<String, String> featurePlaceholders({
  required String package,
  required String plural,
  required String singular,
}) {
  validateName(plural);
  validateName(singular);
  if (plural == singular) {
    throw const FormatException('<plural> and <singular> must differ.');
  }
  return {
    'package': package,
    'plural': plural,
    'singular': singular,
    'Plural': pascalCase(plural),
    'Singular': pascalCase(singular),
    'pluralCamel': camelCase(plural),
    'pluralKebab': kebabCase(plural),
    'pluralWords': words(plural),
    'singularWords': words(singular),
  };
}

Map<String, String> componentPlaceholders({
  required String package,
  required String name,
}) {
  validateName(name);
  return {'package': package, 'name': name, 'Name': pascalCase(name)};
}
```

- [ ] **Step 4: Implement `tool/generator/imports.dart`**

```dart
final _import = RegExp(r'''^import\s+['"]''');
final _dartImport = RegExp(r'''^import\s+['"]dart:''');
final _packageImport = RegExp(r'''^import\s+['"]package:''');

/// The line ending [source] uses: CRLF if it has any, otherwise LF.
String newlineOf(String source) => source.contains('\r\n') ? '\r\n' : '\n';

int _section(String line) => _dartImport.hasMatch(line)
    ? 0
    : _packageImport.hasMatch(line)
    ? 1
    : 2;

/// Sorts the contiguous block of single-line imports that starts at the first
/// import: `dart:`, then `package:`, then relative, each alphabetical and
/// separated by a blank line (the `directives_ordering` lint). Lines before
/// and after the block are untouched.
String sortImportBlock(String source) {
  final newline = newlineOf(source);
  final lines = source.split(newline);
  final start = lines.indexWhere(_import.hasMatch);
  if (start == -1) return source;
  var end = start;
  while (end < lines.length &&
      (_import.hasMatch(lines[end]) || lines[end].trim().isEmpty)) {
    end++;
  }
  while (end > start && lines[end - 1].trim().isEmpty) {
    end--;
  }
  final imports =
      lines
          .sublist(start, end)
          .where((line) => line.trim().isNotEmpty)
          .toSet()
          .toList()
        ..sort((a, b) {
          final bySection = _section(a).compareTo(_section(b));
          return bySection != 0 ? bySection : a.compareTo(b);
        });
  final block = <String>[];
  for (var i = 0; i < imports.length; i++) {
    if (i > 0 && _section(imports[i]) != _section(imports[i - 1])) {
      block.add('');
    }
    block.add(imports[i]);
  }
  return [
    ...lines.sublist(0, start),
    ...block,
    ...lines.sublist(end),
  ].join(newline);
}
```

- [ ] **Step 5: Implement `tool/generator/plan.dart`**

```dart
import 'dart:io';

/// A generator refusal. Nothing has been written when this is thrown.
class GeneratorException implements Exception {
  const GeneratorException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Everything one generator run writes, computed before touching the disk.
class GenerationPlan {
  const GenerationPlan({
    required this.created,
    required this.modified,
    required this.nextSteps,
  });

  /// New files: relative path → content.
  final Map<String, String> created;

  /// Existing files to overwrite: relative path → full new content.
  final Map<String, String> modified;

  /// Follow-up instructions printed after writing.
  final List<String> nextSteps;

  /// Every Dart file this plan writes, sorted, for `dart format`.
  List<String> get dartFiles =>
      [...created.keys, ...modified.keys]
          .where((path) => path.endsWith('.dart'))
          .toList()
        ..sort();
}

/// Throws [GeneratorException] when a new file would overwrite something or
/// be written through a symlink.
void checkCreateTargets(Directory root, Iterable<String> paths) {
  for (final path in paths) {
    if (FileSystemEntity.typeSync('${root.path}/$path', followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw GeneratorException('Refusing to overwrite $path.');
    }
    var parent = File('${root.path}/$path').parent;
    while (parent.path.length > root.path.length) {
      if (FileSystemEntity.isLinkSync(parent.path)) {
        throw GeneratorException('Refusing to write through a link: $path.');
      }
      parent = parent.parent;
    }
  }
}

void writePlan(Directory root, GenerationPlan plan) {
  for (final entry in {...plan.created, ...plan.modified}.entries) {
    File('${root.path}/${entry.key}')
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(entry.value);
  }
}
```

- [ ] **Step 6: Implement `tool/generator/templates.dart`**

```dart
import 'dart:io';

import 'imports.dart';
import 'plan.dart';

final _leftoverContent = RegExp(r'\{\{\w+\}\}');
final _leftoverPath = RegExp(r'__[A-Za-z]+__');

/// Replaces every `{{key}}` in [source] with its value.
String fillPlaceholders(String source, Map<String, String> values) {
  var result = source;
  for (final MapEntry(:key, :value) in values.entries) {
    result = result.replaceAll('{{$key}}', value);
  }
  return result;
}

/// Replaces every `__key__` path segment fragment with its value.
String fillPathPlaceholders(String path, Map<String, String> values) {
  var result = path;
  for (final MapEntry(:key, :value) in values.entries) {
    result = result.replaceAll('__${key}__', value);
  }
  return result;
}

/// Renders every `*.tmpl` file under [templateDir]: relative output path
/// (`/`-separated, `.tmpl` removed) → content. Dart outputs have their
/// imports sorted.
Map<String, String> renderTemplates(
  Directory templateDir,
  Map<String, String> values,
) {
  if (!templateDir.existsSync()) {
    throw GeneratorException('Missing templates: ${templateDir.path}');
  }
  final base = templateDir.absolute.path.replaceAll(r'\', '/');
  final rendered = <String, String>{};
  for (final file in templateDir.listSync(recursive: true).whereType<File>()) {
    final full = file.absolute.path.replaceAll(r'\', '/');
    if (!full.endsWith('.tmpl')) continue;
    final relative = full.substring(base.length + 1, full.length - 5);
    final path = fillPathPlaceholders(relative, values);
    if (_leftoverPath.hasMatch(path)) {
      throw GeneratorException('Unfilled placeholder in path $path');
    }
    final content = fillPlaceholders(file.readAsStringSync(), values);
    final leftover = _leftoverContent.firstMatch(content);
    if (leftover != null) {
      throw GeneratorException(
        'Unfilled placeholder ${leftover.group(0)} in $path',
      );
    }
    rendered[path] = path.endsWith('.dart')
        ? sortImportBlock(content)
        : content;
  }
  return rendered;
}
```

- [ ] **Step 7: Run the tests**

Run: `flutter test test/tool/generator_helpers_test.dart`
Expected: PASS.

- [ ] **Step 8: Format, analyze, commit**

```bash
dart format tool/generator test/tool/generator_helpers_test.dart
flutter analyze --fatal-infos --fatal-warnings
git add tool/generator/names.dart tool/generator/imports.dart tool/generator/templates.dart tool/generator/plan.dart test/tool/generator_helpers_test.dart
git commit -m "feat: add generator naming, import sorting, template and plan helpers

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Wiring functions

**Files:**
- Modify: `tool/generator/wiring.dart` (append functions below the constants from Task 2)
- Create: `test/tool/generator_wiring_test.dart`

**Interfaces:**
- Consumes: `newlineOf`, `sortImportBlock` (Task 5), `GeneratorException` (Task 5).
- Produces:
  - `String insertAtAnchor(String source, {required String anchor, required String snippet, required String file})`
  - `String addImport(String source, String importLine)`
  - `String insertArbEntries(String source, Map<String, String> entries, {required String file})`

- [ ] **Step 1: Write the failing tests**

`test/tool/generator_wiring_test.dart`:

```dart
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/generator/plan.dart';
import '../../tool/generator/wiring.dart';

void main() {
  group('insertAtAnchor', () {
    const source =
        'class R {\n'
        '  static const a = 1;\n'
        '  // bedrock:anchor x\n'
        '}\n';

    test('inserts above the marker with its indentation', () {
      expect(
        insertAtAnchor(
          source,
          anchor: '// bedrock:anchor x',
          snippet: 'static const b = 2;\nstatic const c = 3;',
          file: 'r.dart',
        ),
        'class R {\n'
        '  static const a = 1;\n'
        '  static const b = 2;\n'
        '  static const c = 3;\n'
        '  // bedrock:anchor x\n'
        '}\n',
      );
    });

    test('keeps CRLF', () {
      final crlf = source.replaceAll('\n', '\r\n');
      final result = insertAtAnchor(
        crlf,
        anchor: '// bedrock:anchor x',
        snippet: 'static const b = 2;',
        file: 'r.dart',
      );
      expect(result.replaceAll('\r\n', ''), isNot(contains('\n')));
    });

    test('names the missing marker', () {
      expect(
        () => insertAtAnchor(
          'class R {}\n',
          anchor: '// bedrock:anchor x',
          snippet: 'x',
          file: 'r.dart',
        ),
        throwsA(
          isA<GeneratorException>().having(
            (e) => e.message,
            'message',
            allOf(contains('r.dart'), contains('// bedrock:anchor x')),
          ),
        ),
      );
    });

    test('refuses a duplicated marker', () {
      expect(
        () => insertAtAnchor(
          '// bedrock:anchor x\n// bedrock:anchor x\n',
          anchor: '// bedrock:anchor x',
          snippet: 'x',
          file: 'r.dart',
        ),
        throwsA(isA<GeneratorException>()),
      );
    });
  });

  group('addImport', () {
    const source =
        "import 'package:z/z.dart';\nimport 'package:a/a.dart';\n\nvoid f() {}\n";

    test('adds the import in sorted position', () {
      expect(
        addImport(source, "import 'package:m/m.dart';"),
        "import 'package:a/a.dart';\n"
        "import 'package:m/m.dart';\n"
        "import 'package:z/z.dart';\n"
        "\n"
        "void f() {}\n",
      );
    });

    test('is a no-op when the import exists', () {
      final once = addImport(source, "import 'package:m/m.dart';");
      expect(addImport(once, "import 'package:m/m.dart';"), once);
    });
  });

  group('insertArbEntries', () {
    const arb = '{\n  "@@locale": "en",\n  "a": "A"\n}\n';

    test('appends escaped entries and stays valid JSON', () {
      final result = insertArbEntries(arb, {'b': 'B "q"'}, file: 'app_en.arb');
      expect(result, '{\n  "@@locale": "en",\n  "a": "A",\n  "b": "B \\"q\\""\n}\n');
      expect((jsonDecode(result) as Map<String, dynamic>)['b'], 'B "q"');
    });

    test('handles an empty object', () {
      expect(
        insertArbEntries('{\n}\n', {'b': 'B'}, file: 'x.arb'),
        '{\n  "b": "B"\n}\n',
      );
    });

    test('keeps CRLF', () {
      final result = insertArbEntries(
        arb.replaceAll('\n', '\r\n'),
        {'b': 'B'},
        file: 'x.arb',
      );
      expect(result.replaceAll('\r\n', ''), isNot(contains('\n')));
    });

    test('refuses an existing key', () {
      expect(
        () => insertArbEntries(arb, {'a': 'again'}, file: 'app_en.arb'),
        throwsA(isA<GeneratorException>()),
      );
    });
  });
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `flutter test test/tool/generator_wiring_test.dart`
Expected: FAIL to compile (functions missing).

- [ ] **Step 3: Implement the functions**

Add at the top of `tool/generator/wiring.dart` (above the existing constants):

```dart
import 'dart:convert';

import 'imports.dart';
import 'plan.dart';
```

Append below the constants:

```dart
/// Inserts [snippet] on the lines directly above the single [anchor] line,
/// indented like the anchor. Throws [GeneratorException] when the anchor is
/// missing or duplicated.
String insertAtAnchor(
  String source, {
  required String anchor,
  required String snippet,
  required String file,
}) {
  final newline = newlineOf(source);
  final lines = source.split(newline);
  final hits = [
    for (var i = 0; i < lines.length; i++)
      if (lines[i].trim() == anchor) i,
  ];
  if (hits.isEmpty) {
    throw GeneratorException(
      '$file is missing the "$anchor" marker. Restore it (docs/generators.md).',
    );
  }
  if (hits.length > 1) {
    throw GeneratorException('$file has "$anchor" more than once; keep one.');
  }
  final at = hits.single;
  final indent = lines[at].substring(0, lines[at].indexOf('//'));
  lines.insertAll(at, [
    for (final line in snippet.trimRight().split('\n'))
      line.isEmpty ? '' : '$indent$line',
  ]);
  return lines.join(newline);
}

/// Adds [importLine] (unless present) and re-sorts the import block.
String addImport(String source, String importLine) {
  final newline = newlineOf(source);
  final lines = source.split(newline);
  if (lines.any((line) => line.trim() == importLine)) return source;
  final first = lines.indexWhere((line) => line.startsWith('import '));
  lines.insert(first == -1 ? 0 : first, importLine);
  return sortImportBlock(lines.join(newline));
}

/// Appends [entries] before the final `}` of an ARB file as text, so existing
/// formatting and escapes are untouched. Throws [GeneratorException] when a
/// key exists or the result is not valid JSON.
String insertArbEntries(
  String source,
  Map<String, String> entries, {
  required String file,
}) {
  final existing = jsonDecode(source) as Map<String, dynamic>;
  for (final key in entries.keys) {
    if (existing.containsKey(key)) {
      throw GeneratorException('$file already has the key "$key".');
    }
  }
  final newline = newlineOf(source);
  final close = source.lastIndexOf('}');
  final body = source.substring(0, close).trimRight();
  final indent =
      RegExp(r'^([ \t]+)"', multiLine: true).firstMatch(source)?.group(1) ??
      '  ';
  final additions = [
    for (final MapEntry(:key, :value) in entries.entries)
      '$indent${jsonEncode(key)}: ${jsonEncode(value)}',
  ].join(',$newline');
  final separator = body.endsWith('{') ? '' : ',';
  final result =
      '$body$separator$newline$additions$newline}${source.substring(close + 1)}';
  try {
    jsonDecode(result);
  } on FormatException catch (error) {
    throw GeneratorException('Editing $file produced invalid JSON: $error');
  }
  return result;
}
```

- [ ] **Step 4: Run the tests**

Run: `flutter test test/tool/generator_wiring_test.dart test/tool/generator_anchors_test.dart`
Expected: PASS.

- [ ] **Step 5: Format, analyze, commit**

```bash
dart format tool/generator/wiring.dart test/tool/generator_wiring_test.dart
flutter analyze --fatal-infos --fatal-warnings
git add tool/generator/wiring.dart test/tool/generator_wiring_test.dart
git commit -m "feat: add anchor, import and ARB wiring for generators

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: Templates and the generator CLI

**Files:**
- Create: the eight template files listed in Steps 3–4
- Rewrite: `tool/generate.dart`
- Rewrite: `test/tool/generate_test.dart`

**Interfaces:**
- Consumes: everything from Tasks 2, 5 and 6.
- Produces:
  - `GenerationPlan generateFeature(Directory root, String plural, String singular, {Directory? templates})`
  - `GenerationPlan generateComponent(Directory root, String name, {Directory? templates})`
  - `List<String> arbFiles(Directory root)`
  - `const String usage`
  - CLI `main`
  - `tool/generate.dart` re-exports `generator/plan.dart`

- [ ] **Step 1: Write the failing tests**

Replace `test/tool/generate_test.dart` with:

```dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/generate.dart';
import '../../tool/generator/wiring.dart';

final templates = Directory('tool/templates');
const arbs = ['lib/l10n/app_en.arb', 'lib/l10n/app_ms.arb', 'lib/l10n/app_zh.arb'];

/// A temp project with package `my_app` holding copies of the real files the
/// generator edits.
Directory fakeProject({bool crlf = false}) {
  final root = Directory.systemTemp.createTempSync('bedrock-generate-test-');
  addTearDown(() => root.deleteSync(recursive: true));
  File('${root.path}/pubspec.yaml').writeAsStringSync('name: my_app\n');
  for (final path in [routesFile, routerFile, ...arbs]) {
    var content = File(path).readAsStringSync().replaceAll('\r\n', '\n');
    if (crlf) content = content.replaceAll('\n', '\r\n');
    File('${root.path}/$path')
      ..createSync(recursive: true)
      ..writeAsStringSync(content);
  }
  return root;
}

Map<String, String> snapshot(Directory root) => {
  for (final file in root.listSync(recursive: true).whereType<File>())
    file.path: file.readAsStringSync(),
};

void editFile(Directory root, String path, String Function(String) edit) {
  final file = File('${root.path}/$path');
  file.writeAsStringSync(edit(file.readAsStringSync()));
}

void expectRefusal(Directory root, void Function() generate) {
  final before = snapshot(root);
  expect(generate, throwsA(isA<GeneratorException>()));
  expect(snapshot(root), before);
}

void main() {
  test('feature renders every template with the package and no placeholders', () {
    final plan = generateFeature(
      fakeProject(),
      'purchase_orders',
      'purchase_order',
      templates: templates,
    );
    expect(plan.created.keys.toSet(), {
      'lib/features/purchase_orders/domain/purchase_order.dart',
      'lib/features/purchase_orders/domain/purchase_orders_repository.dart',
      'lib/features/purchase_orders/data/sample_purchase_orders_repository.dart',
      'lib/features/purchase_orders/presentation/purchase_orders_controller.dart',
      'lib/features/purchase_orders/presentation/purchase_orders_screen.dart',
      'test/features/purchase_orders/purchase_orders_repository_test.dart',
      'test/features/purchase_orders/purchase_orders_screen_test.dart',
    });
    final all = plan.created.values.join('\n');
    expect(all, isNot(contains('{{')));
    expect(all, contains('package:my_app/'));
    expect(all, isNot(contains('package:flutter_bedrock')));
    expect(RegExp(r'(?<!App)ListTile\(').hasMatch(all), isFalse);
  });

  test('feature wires route constants, GoRoute, import and ARB keys', () {
    final plan = generateFeature(
      fakeProject(),
      'purchase_orders',
      'purchase_order',
      templates: templates,
    );
    final routes = plan.modified[routesFile]!;
    expect(routes, contains("static const purchaseOrders = '/purchase-orders';"));
    expect(routes, contains("static const purchaseOrdersName = 'purchase-orders';"));
    expect(
      routes.indexOf('purchaseOrdersName'),
      lessThan(routes.indexOf(routeConstantsAnchor)),
    );

    final router = plan.modified[routerFile]!;
    expect(router, contains('path: Routes.purchaseOrders,'));
    expect(router, contains('builder: (_, _) => const PurchaseOrdersScreen(),'));
    expect(
      router,
      contains(
        "import 'package:my_app/features/purchase_orders/presentation/purchase_orders_screen.dart';",
      ),
    );
    final packageImports = router
        .split('\n')
        .where((line) => line.startsWith("import 'package:"))
        .toList();
    expect(packageImports, [...packageImports]..sort());

    final keySets = <Set<String>>[];
    for (final arb in arbs) {
      final decoded = jsonDecode(plan.modified[arb]!) as Map<String, dynamic>;
      expect(decoded['purchaseOrdersTitle'], 'Purchase orders');
      expect(decoded['purchaseOrdersEmpty'], 'No purchase orders yet');
      keySets.add(decoded.keys.where((key) => !key.startsWith('@')).toSet());
    }
    expect(keySets[1], keySets[0]);
    expect(keySets[2], keySets[0]);
    expect(plan.nextSteps.first, contains('app_ms.arb'));
    expect(plan.nextSteps, contains(contains('context.pushNamed(Routes.purchaseOrdersName)')));
  });

  test('CRLF files stay CRLF', () {
    final plan = generateFeature(
      fakeProject(crlf: true),
      'notes',
      'note',
      templates: templates,
    );
    for (final content in plan.modified.values) {
      expect(content.replaceAll('\r\n', ''), isNot(contains('\n')));
    }
  });

  test('writing the plan then generating again is refused', () {
    final root = fakeProject();
    writePlan(root, generateFeature(root, 'notes', 'note', templates: templates));
    expect(File('${root.path}/lib/features/notes/domain/note.dart').existsSync(), isTrue);
    expectRefusal(root, () => generateFeature(root, 'notes', 'note', templates: templates));
  });

  test('an existing route constant is refused and nothing changes', () {
    final root = fakeProject();
    editFile(
      root,
      routesFile,
      (s) => s.replaceFirst(routeConstantsAnchor, "static const notes = '/x';\n  $routeConstantsAnchor"),
    );
    expectRefusal(root, () => generateFeature(root, 'notes', 'note', templates: templates));
  });

  test('an existing ARB key is refused and nothing changes', () {
    final root = fakeProject();
    editFile(root, 'lib/l10n/app_ms.arb', (s) => s.replaceFirst('{', '{\n  "notesTitle": "x",'));
    expectRefusal(root, () => generateFeature(root, 'notes', 'note', templates: templates));
  });

  test('a missing anchor is refused and nothing changes', () {
    final root = fakeProject();
    editFile(root, routerFile, (s) => s.replaceFirst(routesAnchor, ''));
    expectRefusal(root, () => generateFeature(root, 'notes', 'note', templates: templates));
  });

  test('a duplicated anchor is refused and nothing changes', () {
    final root = fakeProject();
    editFile(root, routesFile, (s) => s.replaceFirst(routeConstantsAnchor, '$routeConstantsAnchor\n  $routeConstantsAnchor'));
    expectRefusal(root, () => generateFeature(root, 'notes', 'note', templates: templates));
  });

  test('invalid names are refused', () {
    final root = fakeProject();
    for (final (plural, singular) in [('../escape', 'note'), ('switch', 'class'), ('notes', 'notes')]) {
      expect(
        () => generateFeature(root, plural, singular, templates: templates),
        throwsFormatException,
      );
    }
  });

  test('component wraps AppCard and edits nothing', () {
    final plan = generateComponent(fakeProject(), 'status_pill', templates: templates);
    expect(plan.modified, isEmpty);
    expect(
      plan.created['lib/shared/widgets/status_pill/status_pill.dart'],
      allOf(
        contains('class StatusPill extends StatelessWidget'),
        contains('AppCard(child: child)'),
        contains("import 'package:my_app/shared/widgets/app_card/app_card.dart';"),
      ),
    );
  });
}
```

- [ ] **Step 2: Run them to see them fail**

Run: `flutter test test/tool/generate_test.dart`
Expected: FAIL to compile (`generateFeature` has the old signature and returns `Map`).

- [ ] **Step 3: Create the feature templates**

`tool/templates/feature/lib/features/__plural__/domain/__singular__.dart.tmpl`:

```dart
/// A {{singularWords}}. Add the fields your API returns.
class {{Singular}} {
  const {{Singular}}({required this.id, required this.name});

  final String id;
  final String name;
}
```

`tool/templates/feature/lib/features/__plural__/domain/__plural___repository.dart.tmpl`:

```dart
import 'package:{{package}}/core/utils/typedefs.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

/// Data access for {{pluralWords}}. Implementations return a Result and never
/// throw.
abstract interface class {{Plural}}Repository {
  FutureResult<List<{{Singular}}>> getAll();

  FutureResult<{{Singular}}> getById(String id);
}
```

`tool/templates/feature/lib/features/__plural__/data/sample___plural___repository.dart.tmpl`:

```dart
import 'package:{{package}}/core/error/app_exception.dart';
import 'package:{{package}}/core/result/result.dart';
import 'package:{{package}}/core/utils/typedefs.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

/// In-memory sample data so the screen works on first run.
///
/// Replace it with a repository backed by `BaseApi` (see
/// `lib/features/items/data/item_repository_impl.dart`) and return that from
/// `{{pluralCamel}}RepositoryProvider`.
class Sample{{Plural}}Repository implements {{Plural}}Repository {
  static const _items = [
    {{Singular}}(id: '1', name: 'Sample {{singularWords}} 1'),
    {{Singular}}(id: '2', name: 'Sample {{singularWords}} 2'),
    {{Singular}}(id: '3', name: 'Sample {{singularWords}} 3'),
  ];

  @override
  FutureResult<List<{{Singular}}>> getAll() async => const Success(_items);

  @override
  FutureResult<{{Singular}}> getById(String id) async {
    for (final item in _items) {
      if (item.id == id) return Success(item);
    }
    return Failure(NotFoundException('No {{singularWords}} with id $id'));
  }
}
```

`tool/templates/feature/lib/features/__plural__/presentation/__plural___controller.dart.tmpl`:

```dart
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:{{package}}/core/error/app_exception.dart';
import 'package:{{package}}/core/result/result.dart';
import 'package:{{package}}/features/{{plural}}/data/sample_{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';

final {{pluralCamel}}RepositoryProvider = Provider<{{Plural}}Repository>(
  (ref) => Sample{{Plural}}Repository(),
);

final {{pluralCamel}}ControllerProvider =
    AsyncNotifierProvider<{{Plural}}Controller, List<{{Singular}}>>(
      {{Plural}}Controller.new,
      // The screen offers an explicit retry; Riverpod's automatic retry would
      // hide the error state behind repeated loading.
      retry: (_, _) => null,
    );

class {{Plural}}Controller extends AsyncNotifier<List<{{Singular}}>> {
  @override
  Future<List<{{Singular}}>> build() async {
    final result = await ref.watch({{pluralCamel}}RepositoryProvider).getAll();
    return switch (result) {
      Success(:final value) => value,
      Failure(:final error) => throw error,
    };
  }

  /// Reloads the list. A failure is shown through the provider's error state,
  /// so it is not rethrown to pull-to-refresh or the retry button.
  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } on AppException {
      // Already surfaced as the provider's AsyncError.
    }
  }
}
```

`tool/templates/feature/lib/features/__plural__/presentation/__plural___screen.dart.tmpl`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';
import 'package:{{package}}/features/{{plural}}/presentation/{{plural}}_controller.dart';
import 'package:{{package}}/shared/extensions/context_x.dart';
import 'package:{{package}}/shared/widgets/app_card/app_card.dart';
import 'package:{{package}}/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:{{package}}/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:{{package}}/shared/widgets/lists/app_async_view.dart';
import 'package:{{package}}/shared/widgets/lists/app_list_view.dart';
import 'package:{{package}}/shared/widgets/states/app_empty_state.dart';

class {{Plural}}Screen extends ConsumerWidget {
  const {{Plural}}Screen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final controller = ref.read({{pluralCamel}}ControllerProvider.notifier);
    return AppScaffold(
      title: l10n.{{pluralCamel}}Title,
      body: AppAsyncView<List<{{Singular}}>>(
        value: ref.watch({{pluralCamel}}ControllerProvider),
        onRetry: controller.refresh,
        onRefresh: controller.refresh,
        isEmpty: (items) => items.isEmpty,
        emptyBuilder: (context) =>
            AppEmptyState(title: l10n.{{pluralCamel}}Empty),
        // AppAsyncView refreshes only the empty state; the list wraps its own.
        data: (items) => RefreshIndicator(
          onRefresh: controller.refresh,
          child: AppListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: items.length,
            itemBuilder: (context, index) => AppCard(
              padding: EdgeInsets.zero,
              child: AppListTile(title: items[index].name),
            ),
          ),
        ),
      ),
    );
  }
}
```

`tool/templates/feature/test/features/__plural__/__plural___repository_test.dart.tmpl`:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:{{package}}/core/error/app_exception.dart';
import 'package:{{package}}/core/result/result.dart';
import 'package:{{package}}/features/{{plural}}/data/sample_{{plural}}_repository.dart';

void main() {
  final repository = Sample{{Plural}}Repository();

  test('getAll returns the seeded sample data', () async {
    expect((await repository.getAll()).valueOrNull, hasLength(3));
  });

  test('getById returns a known {{singularWords}}', () async {
    expect((await repository.getById('1')).valueOrNull?.id, '1');
  });

  test('getById fails with NotFoundException for an unknown id', () async {
    expect(
      (await repository.getById('missing')).errorOrNull,
      isA<NotFoundException>(),
    );
  });
}
```

`tool/templates/feature/test/features/__plural__/__plural___screen_test.dart.tmpl`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:{{package}}/core/error/app_exception.dart';
import 'package:{{package}}/core/result/result.dart';
import 'package:{{package}}/core/utils/typedefs.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{plural}}_repository.dart';
import 'package:{{package}}/features/{{plural}}/domain/{{singular}}.dart';
import 'package:{{package}}/features/{{plural}}/presentation/{{plural}}_controller.dart';
import 'package:{{package}}/features/{{plural}}/presentation/{{plural}}_screen.dart';
import 'package:{{package}}/l10n/generated/app_localizations.dart';
import 'package:{{package}}/shared/widgets/states/app_error_view.dart';

import '../../support/pump_app.dart';

/// Returns [_responses] in order, repeating the last one.
class _Fake{{Plural}}Repository implements {{Plural}}Repository {
  _Fake{{Plural}}Repository(this._responses);

  final List<Result<List<{{Singular}}>>> _responses;

  @override
  FutureResult<List<{{Singular}}>> getAll() async =>
      _responses.length > 1 ? _responses.removeAt(0) : _responses.single;

  @override
  FutureResult<{{Singular}}> getById(String id) async =>
      const Failure(NotFoundException('Not used by these tests'));
}

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  Future<void> pumpScreen(
    WidgetTester tester,
    List<Result<List<{{Singular}}>>> responses,
  ) => pumpApp(
    tester,
    const {{Plural}}Screen(),
    overrides: [
      {{pluralCamel}}RepositoryProvider.overrideWithValue(
        _Fake{{Plural}}Repository(responses),
      ),
    ],
  );

  testWidgets('shows each {{singularWords}}', (tester) async {
    await pumpScreen(tester, [
      const Success([
        {{Singular}}(id: '1', name: 'Alpha'),
        {{Singular}}(id: '2', name: 'Beta'),
      ]),
    ]);
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
  });

  testWidgets('shows the empty state when there are no {{pluralWords}}', (
    tester,
  ) async {
    await pumpScreen(tester, [const Success(<{{Singular}}>[])]);
    expect(find.text(l10n.{{pluralCamel}}Empty), findsOneWidget);
  });

  testWidgets('shows the error state and recovers on retry', (tester) async {
    await pumpScreen(tester, [
      const Failure(NetworkException('offline')),
      const Success([{{Singular}}(id: '1', name: 'Alpha')]),
    ]);
    expect(find.byType(AppErrorView), findsOneWidget);
    await tester.tap(find.text(l10n.actionRetry));
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsOneWidget);
  });
}
```

- [ ] **Step 4: Create the component template**

`tool/templates/component/lib/shared/widgets/__name__/__name__.dart.tmpl`:

```dart
import 'package:flutter/material.dart';
import 'package:{{package}}/shared/widgets/app_card/app_card.dart';

/// Thin themed composition; pass localized content from the feature.
class {{Name}} extends StatelessWidget {
  const {{Name}}({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(child: child);
}
```

- [ ] **Step 5: Rewrite `tool/generate.dart`**

```dart
import 'dart:io';

import 'generator/names.dart';
import 'generator/plan.dart';
import 'generator/templates.dart';
import 'generator/wiring.dart';

export 'generator/plan.dart';

const usage =
    'Usage: dart run tool/generate.dart feature <plural> <singular> | '
    'component <name>';

Directory _templateRoot(Directory root, Directory? templates) =>
    templates ?? Directory('${root.path}/tool/templates');

String _read(Directory root, String path) {
  final file = File('${root.path}/$path');
  if (!file.existsSync()) throw GeneratorException('Expected $path to exist.');
  return file.readAsStringSync();
}

/// The ARB files in `lib/l10n`, relative and sorted.
List<String> arbFiles(Directory root) {
  final dir = Directory('${root.path}/lib/l10n');
  final files = [
    if (dir.existsSync())
      for (final file in dir.listSync().whereType<File>())
        if (file.path.endsWith('.arb')) 'lib/l10n/${file.uri.pathSegments.last}',
  ]..sort();
  if (files.isEmpty) throw const GeneratorException('No ARB files in lib/l10n.');
  return files;
}

/// A wired list slice: templates, route constant, GoRoute, import, ARB keys.
GenerationPlan generateFeature(
  Directory root,
  String plural,
  String singular, {
  Directory? templates,
}) {
  final values = featurePlaceholders(
    package: packageName(root),
    plural: plural,
    singular: singular,
  );
  final camel = values['pluralCamel']!;
  final pascal = values['Plural']!;
  final kebab = values['pluralKebab']!;
  final pluralWords = values['pluralWords']!;

  if (Directory('${root.path}/lib/features/$plural').existsSync()) {
    throw GeneratorException('lib/features/$plural already exists.');
  }
  final created = renderTemplates(
    Directory('${_templateRoot(root, templates).path}/feature'),
    values,
  );
  checkCreateTargets(root, created.keys);

  final routes = _read(root, routesFile);
  final router = _read(root, routerFile);
  if (RegExp('static const ${RegExp.escape(camel)}\\b').hasMatch(routes) ||
      routes.contains("'/$kebab'") ||
      router.contains("'/$kebab'")) {
    throw GeneratorException('A $camel route or the /$kebab path already exists.');
  }
  final modified = <String, String>{
    routesFile: insertAtAnchor(
      routes,
      anchor: routeConstantsAnchor,
      file: routesFile,
      snippet:
          "static const $camel = '/$kebab';\n"
          "static const ${camel}Name = '$kebab';",
    ),
    routerFile: addImport(
      insertAtAnchor(
        router,
        anchor: routesAnchor,
        file: routerFile,
        snippet:
            'GoRoute(\n'
            '  path: Routes.$camel,\n'
            '  name: Routes.${camel}Name,\n'
            '  builder: (_, _) => const ${pascal}Screen(),\n'
            '),',
      ),
      "import 'package:${values['package']}/features/$plural/presentation/${plural}_screen.dart';",
    ),
  };

  final entries = {
    '${camel}Title': sentenceCase(pluralWords),
    '${camel}Empty': 'No $pluralWords yet',
  };
  final arbs = arbFiles(root);
  for (final arb in arbs) {
    modified[arb] = insertArbEntries(_read(root, arb), entries, file: arb);
  }

  final untranslated = arbs.where((arb) => !arb.endsWith('_en.arb')).join(', ');
  return GenerationPlan(
    created: created,
    modified: modified,
    nextSteps: [
      'Translate ${entries.keys.join(', ')} in $untranslated (they contain English).',
      'Link to the screen: context.pushNamed(Routes.${camel}Name)',
      'Optional bottom-nav tab: move the GoRoute into a new StatefulShellBranch '
          'in $routerFile and add AppBottomNavItem(icon: AppIcons.<icon>, '
          'label: l10n.${camel}Title) to lib/app/shell/main_shell.dart '
          '(docs/generators.md).',
      'Replace Sample${pascal}Repository with a BaseApi-backed repository '
          '(see lib/features/items/data/item_repository_impl.dart).',
      'With auth enabled, /$kebab is public like the Items list; protect it in '
          'lib/app/router/route_guards.dart if it must be.',
    ],
  );
}

/// A shared widget wrapping AppCard. Edits no existing file.
GenerationPlan generateComponent(
  Directory root,
  String name, {
  Directory? templates,
}) {
  final values = componentPlaceholders(package: packageName(root), name: name);
  final created = renderTemplates(
    Directory('${_templateRoot(root, templates).path}/component'),
    values,
  );
  checkCreateTargets(root, created.keys);
  return GenerationPlan(
    created: created,
    modified: const {},
    nextSteps: [
      'Give ${values['Name']} its real API; pass localized content from features.',
      'If it is reusable, add it to the catalog (lib/catalog) and '
          'docs/component-inventory.md.',
    ],
  );
}

Future<void> main(List<String> args) async {
  final root = Directory.current;
  final GenerationPlan plan;
  try {
    plan = switch (args) {
      ['feature', final plural, final singular] => generateFeature(
        root,
        plural,
        singular,
      ),
      ['component', final name] => generateComponent(root, name),
      _ => throw const FormatException(usage),
    };
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    exitCode = 64;
    return;
  } on GeneratorException catch (error) {
    stderr.writeln('Nothing was written: ${error.message}');
    exitCode = 1;
    return;
  }

  writePlan(root, plan);
  for (final path in plan.created.keys) {
    stdout.writeln('created   $path');
  }
  for (final path in plan.modified.keys) {
    stdout.writeln('modified  $path');
  }
  var ok = await _run('dart', ['format', ...plan.dartFiles]);
  if (plan.modified.keys.any((path) => path.endsWith('.arb'))) {
    ok = await _run('flutter', ['gen-l10n']) && ok;
  }
  stdout.writeln('\nNext steps:');
  for (final (index, step) in plan.nextSteps.indexed) {
    stdout.writeln('${index + 1}. $step');
  }
  if (!ok) exitCode = 1;
}

/// Runs a follow-up command. Returns false only when it ran and failed.
Future<bool> _run(String executable, List<String> arguments) async {
  final command = [executable, ...arguments].join(' ');
  final ProcessResult result;
  try {
    result = await Process.run(executable, arguments, runInShell: true);
  } on ProcessException {
    stdout.writeln('Could not start $executable. Run it yourself: $command');
    return true;
  }
  // 127 (POSIX shells) and 9009 (cmd.exe) mean "command not found".
  if (result.exitCode == 127 || result.exitCode == 9009) {
    stdout.writeln('$executable is not on PATH. Run it yourself: $command');
    return true;
  }
  if (result.exitCode != 0) {
    stderr
      ..writeln('"$command" failed; the generated files were already written.')
      ..write(result.stdout)
      ..write(result.stderr);
    return false;
  }
  return true;
}
```

- [ ] **Step 6: Run the generator tests**

Run: `flutter test test/tool/generate_test.dart test/tool/generator_helpers_test.dart test/tool/generator_wiring_test.dart test/tool/generator_anchors_test.dart`
Expected: PASS.

- [ ] **Step 7: Format, analyze, commit**

```bash
dart format tool test/tool
flutter analyze --fatal-infos --fatal-warnings
git add tool/generate.dart tool/templates test/tool/generate_test.dart
git commit -m "feat: generate wired feature slices and AppCard components from templates

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

`flutter analyze` does not read `.tmpl` files; Task 8 compiles and tests their output.

---

### Task 8: End-to-end verification command and CI job

**Files:**
- Create: `tool/verify_generators.dart`
- Modify: `.github/workflows/ci.yml` (new `generators` job)

**Interfaces:**
- Consumes: the generator CLI (Task 7), `tool/check_architecture.dart`, `tool/check_design_tokens.dart`.
- Produces: `dart run tool/verify_generators.dart [--keep]`, which exits 0 only if every step passes.

- [ ] **Step 1: Implement the command**

`tool/verify_generators.dart`:

```dart
import 'dart:io';

// Proves the generators end to end: copies the project to a temp directory,
// generates a feature and a component there, then runs format, analyze, the
// guards and the full test suite. The working tree is never touched.
// Pass `--keep` to leave the temp copy for inspection.

const _skippedDirectories = {
  '.dart_tool',
  '.git',
  '.gradle',
  '.idea',
  'build',
  'coverage',
  'Pods',
};

const _steps = [
  ['flutter', 'pub', 'get'],
  ['dart', 'run', 'tool/generate.dart', 'feature', 'purchase_orders', 'purchase_order'],
  ['dart', 'run', 'tool/generate.dart', 'component', 'status_pill'],
  ['dart', 'format', '--output=none', '--set-exit-if-changed', 'lib', 'test'],
  ['flutter', 'analyze', '--fatal-infos', '--fatal-warnings'],
  ['dart', 'run', 'tool/check_architecture.dart'],
  ['dart', 'run', 'tool/check_design_tokens.dart'],
  ['flutter', 'test'],
];

/// Copies [from] into [to], skipping [_skippedDirectories] and symlinks.
void copyProject(Directory from, Directory to) {
  for (final entity in from.listSync(followLinks: false)) {
    final name = entity.uri.pathSegments.lastWhere((s) => s.isNotEmpty);
    final target = '${to.path}${Platform.pathSeparator}$name';
    if (entity is Directory) {
      if (_skippedDirectories.contains(name)) continue;
      copyProject(entity, Directory(target)..createSync());
    } else if (entity is File) {
      entity.copySync(target);
    }
  }
}

Future<void> main(List<String> args) async {
  final keep = args.contains('--keep');
  final temp = Directory.systemTemp.createTempSync('bedrock-verify-');
  stdout.writeln('Copying the project to ${temp.path}');
  copyProject(Directory.current, temp);

  String? failed;
  for (final step in _steps) {
    final command = step.join(' ');
    stdout.writeln('\n> $command');
    final process = await Process.start(
      step.first,
      step.sublist(1),
      workingDirectory: temp.path,
      runInShell: true,
      mode: ProcessStartMode.inheritStdio,
    );
    if (await process.exitCode != 0) {
      failed = command;
      break;
    }
  }

  if (keep) {
    stdout.writeln('\nKept ${temp.path}');
  } else {
    try {
      temp.deleteSync(recursive: true);
    } on FileSystemException catch (error) {
      stderr.writeln('Could not delete ${temp.path}: ${error.message}');
    }
  }
  if (failed != null) {
    stderr.writeln('\nGenerator verification FAILED at: $failed');
    exitCode = 1;
  } else {
    stdout.writeln('\nGenerators verified: generated code passes every check.');
  }
}
```

- [ ] **Step 2: Run it**

Run: `dart run tool/verify_generators.dart --keep` (takes several minutes; run in the background if your harness allows).
Expected: ends with `Generators verified`. Record the duration and the test count in the Ledger, then delete the kept directory.

If a step fails, fix the template (Task 7 files), never the copy. Then re-run Task 7's tests and this command. Known pitfalls:
- **Analyzer lint in generated code:** fix the template so it renders lint-clean.
- **Screen test times out in `pumpAndSettle`:** the skeleton or transition kept animating. In the screen test template, pass `settle: false` to `pumpApp` and add `await tester.pumpAndSettle(const Duration(milliseconds: 100));` after it. Record which you used.
- **Retry test does not show data:** confirm `refresh()` calls `ref.invalidateSelf()` before `await future`. If Riverpod 3.2.1 does not rebuild, replace the whole body with `state = const AsyncLoading(); state = await AsyncValue.guard(build);`. `AsyncValue.guard` captures the error itself, so drop the `try`/`on AppException` and the now-unused import. Record it.

- [ ] **Step 3: Add the CI job**

In `.github/workflows/ci.yml`, insert this job directly after the `guards` job (before the `changelog` job's comment banner):

```yaml
  # ---------------------------------------------------------------------------
  # Generators produce code that passes every check, with no manual edits
  # (docs/generators.md). Runs in a temp copy, so the checkout stays clean.
  # ---------------------------------------------------------------------------
  generators:
    name: Generators produce clean code
    runs-on: ubuntu-latest
    timeout-minutes: 30
    steps:
      - uses: actions/checkout@fbc6f3992d24b796d5a048ff273f7fcc4a7b6c09 # v5
      - uses: ./.github/actions/setup-flutter

      - name: Generate a feature and a component, then analyze and test them
        run: dart run tool/verify_generators.dart
```

- [ ] **Step 4: Check the workflow parses**

Run: `python -c "import yaml,sys; yaml.safe_load(open('.github/workflows/ci.yml'))" && echo ok` (or any YAML linter available).
Expected: `ok`. If Python/PyYAML is unavailable, note it in the Ledger and rely on careful indentation review.

- [ ] **Step 5: Format, analyze, commit**

```bash
dart format tool/verify_generators.dart
flutter analyze --fatal-infos --fatal-warnings
git add tool/verify_generators.dart .github/workflows/ci.yml
git commit -m "ci: verify generated features and components end to end

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

Also stage any template files fixed in Step 2.

---

### Task 9: Documentation

**Files:**
- Create: `docs/generators.md`
- Modify: `docs/ui-conventions.md`, `docs/README.md`, `docs/ci-cd.md`, `docs/react-bedrock-parity.md`, `README.md`, `CLAUDE.md`, `.github/pull_request_template.md`, `CHANGELOG.md`, `docs/superpowers/2026-12-01-react-gap-roadmap.md`

- [ ] **Step 1: Write `docs/generators.md`**

~~~markdown
# Generators

`tool/generate.dart` scaffolds code that compiles, follows every repository rule and passes every check without manual edits. CI proves it on every pull request (`generators` job).

```sh
dart run tool/generate.dart feature <plural> <singular>
dart run tool/generate.dart component <name>
```

Names are `lower_snake_case`; reserved Dart words are refused, and `<plural>` must differ from `<singular>`.

## Feature

`dart run tool/generate.dart feature purchase_orders purchase_order` creates a list slice:

| File | Contents |
| --- | --- |
| `lib/features/purchase_orders/domain/purchase_order.dart` | Entity with `id` and `name` |
| `.../domain/purchase_orders_repository.dart` | Repository interface returning `Result` |
| `.../data/sample_purchase_orders_repository.dart` | Three in-memory sample records; replace with a `BaseApi` repository |
| `.../presentation/purchase_orders_controller.dart` | Repository provider and an `AsyncNotifier` with `refresh()` |
| `.../presentation/purchase_orders_screen.dart` | `AppScaffold` + `AppAsyncView`: skeleton loading, error with retry, empty state, pull-to-refresh |
| `test/features/purchase_orders/*_test.dart` | Repository contract and screen loading/data/empty/error-retry tests |

It also edits existing files:

| File | Edit |
| --- | --- |
| `lib/app/router/routes.dart` | `Routes.purchaseOrders = '/purchase-orders'` and `Routes.purchaseOrdersName` |
| `lib/app/router/app_router.dart` | A `GoRoute` pushed over the shell, plus its import |
| `lib/l10n/app_*.arb` | `purchaseOrdersTitle` and `purchaseOrdersEmpty` in every locale (English text in all of them) |

Then it runs `dart format` on the touched Dart files and `flutter gen-l10n`.

| Derived name | Example |
| --- | --- |
| Classes | `PurchaseOrder`, `PurchaseOrdersRepository`, `PurchaseOrdersController`, `PurchaseOrdersScreen` |
| Providers | `purchaseOrdersRepositoryProvider`, `purchaseOrdersControllerProvider` |
| Route | path `/purchase-orders`, name `purchase-orders` |
| l10n keys | `purchaseOrdersTitle`, `purchaseOrdersEmpty` |

### After generating

The generator prints these steps:

1. Translate the new keys in `app_ms.arb` and `app_zh.arb`.
2. Link to the screen, for example `context.pushNamed(Routes.purchaseOrdersName)`.
3. Optional tab: move the `GoRoute` into a new `StatefulShellBranch` and add an `AppBottomNavItem` in `lib/app/shell/main_shell.dart`.
4. Replace the sample repository with a `BaseApi`-backed one (see `lib/features/items/data/item_repository_impl.dart`).
5. With auth enabled the route is public, like the Items list; protect it in `lib/app/router/route_guards.dart` if needed.

## Component

`dart run tool/generate.dart component status_pill` creates `lib/shared/widgets/status_pill/status_pill.dart`, a `StatelessWidget` that wraps `AppCard`. It edits nothing else.

## Anchors

The generator inserts code directly above these markers:

| File | Marker |
| --- | --- |
| `lib/app/router/routes.dart` | `// bedrock:anchor route-constants` |
| `lib/app/router/app_router.dart` | `// bedrock:anchor routes` |

Do not delete, rename or duplicate them. `test/tool/generator_anchors_test.dart` fails if one is missing, and the generator refuses to run.

## Refusals

The generator computes every file and edit first, and writes nothing when:

- the feature directory or a target file already exists, or a target goes through a symlink;
- an anchor is missing or appears more than once;
- the route constant, the path or an l10n key already exists.

If `dart` or `flutter` is not on `PATH`, files are still written and the command to run is printed.

## Verifying the generators

```sh
dart run tool/verify_generators.dart        # add --keep to inspect the copy
```

It copies the project to a temp directory, generates `purchase_orders` and `status_pill`, then runs format, `flutter analyze --fatal-infos`, the architecture and design-token checks, and the full test suite. Your working tree is never touched.

## Changing the templates

Templates live in `tool/templates/feature/` and `tool/templates/component/`, mirroring their output paths. `__plural__`, `__singular__` and `__name__` in paths, and `{{package}}`, `{{plural}}`, `{{singular}}`, `{{Plural}}`, `{{Singular}}`, `{{pluralCamel}}`, `{{pluralKebab}}`, `{{pluralWords}}`, `{{singularWords}}`, `{{name}}`, `{{Name}}` in content, are replaced. A leftover placeholder fails generation. Run `verify_generators` after every template change.
~~~

- [ ] **Step 2: Add the token rules to `docs/ui-conventions.md`**

Append a new section after `## Styling` (before `## Add a control`):

~~~markdown
## Design tokens (enforced)

`dart run tool/check_design_tokens.dart` fails CI when code in `lib/` (outside `lib/shared/theme`, generated and l10n output) uses:

- a numeric literal for spacing in `SizedBox(width/height/dimension/size)`, `EdgeInsets.*` or `EdgeInsetsDirectional.*`: use `AppSpacing`;
- a numeric literal in `BorderRadius.circular`, `Radius.circular` or `Radius.elliptical`: use `AppRadius`;
- `Color(...)`, `Color.fromARGB/fromRGBO` or any `Colors.*` except `Colors.transparent`: use `context.appColors`.

`0` is allowed. Literals inside comments and strings are ignored.

Incorrect:

```dart
const SizedBox(height: 16);
padding: const EdgeInsets.symmetric(vertical: 8),
color: Colors.grey,
```

Correct:

```dart
const SizedBox(height: AppSpacing.md);
padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
color: context.appColors.textSecondary,
```

When a value is deliberately off the scale or theme-independent, put `// token-ok: <reason>` on the same line or the line directly above the value. A marker without a reason is itself a violation. Prefer adding a token when the value will be reused.
~~~

- [ ] **Step 3: Update the indexes and guides**

- `docs/README.md`: under `## Getting started`, after `- [Developer guide](developer-guide.md)`, add `- [Generators](generators.md)`.
- `README.md`:
  - In the "Everyday commands" block, after `dart run tool/check_material_icons.dart`, add two lines: `dart run tool/check_design_tokens.dart` and `dart run tool/verify_generators.dart`.
  - In the concerns table, change the Development row to `| Development | Safe app rename, wired feature/component generators, architecture and design-token checks |`.
- `docs/ci-cd.md`:
  - In the pipeline map, append ` · design tokens` to the `guards` line, and add a line `├─ generators  generate a feature + component, then analyze & test them` directly below it, matching the surrounding box-drawing style.
  - In `### guards`, add a bullet: `Design tokens: dart run tool/check_design_tokens.dart (docs/ui-conventions.md).`
  - Add a section after `### guards`:

    ```markdown
    ### `generators` — generated code passes every check

    Runs `dart run tool/verify_generators.dart`: copies the checkout, generates a feature and a component, then runs format, analyze, the architecture and design-token checks and the full test suite on the copy. See [Generators](generators.md).
    ```

  - Add `dart run tool/check_design_tokens.dart` and `dart run tool/verify_generators.dart` to the command list in `## Running every CI check locally`.
- `docs/react-bedrock-parity.md`:
  - Change the row `| Scaffolding and project rename | Validated Dart CLI tools | 9 |` to `| Scaffolding and project rename | Validated Dart CLI tools; generators wire routes and l10n and are verified in CI ([Generators](generators.md)) | 9 |`.
  - Append the line `Remaining gaps and their order: [React gap roadmap](superpowers/2026-12-01-react-gap-roadmap.md).` at the end of the file.

- [ ] **Step 4: Update `CLAUDE.md`**

Replace the line:
```
- Update CHANGELOG.md with Kuala Lumpur date/time. Run format, analyze, tests, architecture/native/icon checks and relevant generation drift checks.
```
with:
```
- Update CHANGELOG.md with Kuala Lumpur date/time. Run format, analyze, tests, architecture/native/icon/design-token checks (dart run tool/check_design_tokens.dart) and relevant generation drift checks. After changing tool/generate.dart or tool/templates, run dart run tool/verify_generators.dart.
- Never delete or rename the `// bedrock:anchor` markers in lib/app/router; the generator inserts code above them (docs/generators.md).
```

- [ ] **Step 5: Update `.github/pull_request_template.md`**

Replace the block from `These mirror \`CLAUDE.md\`.` down to and including `- [ ] \`docs/\` updated if this changes architecture or conventions` with:

```markdown
These mirror `CLAUDE.md`. Items marked **(CI)** fail a CI check when broken;
the rest are checked in review.

- [ ] **(CI)** `CHANGELOG.md` has a dated entry for this change
- [ ] Every user-facing string is localized (`.arb` + `context.l10n.x`), and
      `flutter gen-l10n` has been run (**CI** checks key parity across ARBs)
- [ ] **(CI)** Icons go through `AppIcon` + `AppIcons`/`AppImages` (no raw
      `HugeIcons.*`, no Material `Icon`)
- [ ] **(CI)** `flutter analyze` is clean, and codegen was re-run after any
      `@freezed`/`@JsonSerializable`/`@riverpod`/Drift change
- [ ] **(CI)** Shared controls are used where one exists (`AppButton`,
      `AppScaffold`, `AppListTile`, ...); see `test/tool/shared_widget_usage_test.dart`
- [ ] **(CI)** Theme tokens only: `dart run tool/check_design_tokens.dart` is
      clean (no raw spacing, radius or colours)
- [ ] **(CI)** No cross-feature `data/`/`domain/` imports
- [ ] Loading states render the real widget under `Skeletonizer`, not a
      hand-drawn placeholder
- [ ] `docs/` updated if this changes architecture or conventions
```

- [ ] **Step 6: Add the CHANGELOG entry**

Get the date: `TZ=Asia/Kuala_Lumpur date +%F`. Insert below the intro paragraph, above the newest entry:

```markdown
## <date> — Trustworthy generators and design-token guard

- The feature generator now emits a wired list slice (entity, Result repository with sample data, AsyncNotifier, AppAsyncView screen, tests) and registers its route and localized strings automatically; the component generator wraps AppCard.
- Added `tool/verify_generators.dart` and a CI `generators` job proving generated code passes format, analyze, the guards and the full test suite.
- Added a design-token guard (`tool/check_design_tokens.dart`) for raw spacing, radius and colour values, with a reasoned `// token-ok:` escape hatch, and fixed existing violations.
- Added an ARB key-parity test; removed unused route constants, `_template` references and four unused strings.
```

- [ ] **Step 7: Update the roadmap**

In `docs/superpowers/2026-12-01-react-gap-roadmap.md`:
- Status line: `Status: **sub-project 1 done (<date>). Sub-projects 2-4 not started.**`
- Status log row 1: `| 1 | Trustworthy foundations | Done | [spec](specs/2026-12-01-trustworthy-foundations-design.md) | [plan](plans/2026-12-01-trustworthy-foundations.md) | <date> |`
- Replace `- _(none yet)_` under Carry-forward notes with:

```markdown
- **Sub-project 1 (<date>):**
  - **Generators.** They live in `tool/generator/` and `tool/templates/`, and `tool/verify_generators.dart` must pass after any template change. The feature template uses `AsyncNotifier` (with `retry: (_, _) => null`) + `AppAsyncView` + `RefreshIndicator`/`AppListView.separated`; sub-project 3 should adopt or replace this pattern there and migrate Items to it.
  - **Anchors.** `// bedrock:anchor route-constants` (routes.dart) and `// bedrock:anchor routes` (app_router.dart). New anchored files need an entry in `anchors` in `tool/generator/wiring.dart`.
  - **Token guard.** `tool/check_design_tokens.dart` covers spacing, radius and colours; font sizes, icon sizes and durations are not covered yet (sub-project 4 candidate). Exceptions are recorded with `// token-ok:`; grep for them before tightening rules.
  - **ARB parity** is tested in `test/l10n_test.dart`; an unused-key sweep is still open (sub-project 4).
  - **Auth on generated routes.** They are public under auth; `route_guards.dart` still hard-codes Items paths (sub-project 3).
```

Add any deviations recorded in the Ledger as further bullets.

- [ ] **Step 8: Commit**

```bash
git add docs/generators.md docs/ui-conventions.md docs/README.md docs/ci-cd.md docs/react-bedrock-parity.md README.md CLAUDE.md .github/pull_request_template.md CHANGELOG.md docs/superpowers/2026-12-01-react-gap-roadmap.md
git commit -m "docs: document generators, design-token guard and CI checks

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 10: Final verification

- [ ] **Step 1: Run every CI check locally**

```bash
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
git status --short            # expect only the pre-existing pubspec.lock change
dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver
dart run tool/check_architecture.dart
dart run tool/api_codegen.dart --check
flutter analyze --fatal-infos --fatal-warnings
flutter test --coverage
dart run tool/check_material_icons.dart
dart run tool/check_design_tokens.dart
dart run tool/check_native_config.dart
dart run tool/doctor.dart
dart run tool/verify_generators.dart
```

Expected: every command succeeds, and `git status` shows nothing new after regeneration. Record each result in the Ledger. If `api_codegen --check` needs Java and it is unavailable, record "not run: Java unavailable". iOS build/simulator checks are not run on Windows; record that.

- [ ] **Step 2: Spec checklist**

Tick each against the spec's Definition of done:
- `verify_generators` passes;
- the token guard reports zero violations and is in CI;
- all existing checks pass;
- docs and CHANGELOG are updated;
- the roadmap is updated;
- unavailable checks are reported.

- [ ] **Step 3: Hand off**

Do not push. Report the branch name, the commit list (`git log --oneline main..HEAD`) and the Ledger to the user, who decides on pushing and opening a PR.

---

## Ledger

Record evidence here while executing: command, result, deviations from the plan and why.

| Task | Evidence | Deviations |
| --- | --- | --- |
| 0 | | |
| 1 | | |
| 2 | | |
| 3 | | |
| 4 | | |
| 5 | | |
| 6 | | |
| 7 | | |
| 8 | | |
| 9 | | |
| 10 | | |
