# Native flavors Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** dev, staging and prod install side by side on Android and iOS, each with its own app id, name, icon and deep links, selected by the native `--flavor` alone.

**Architecture:** Android gets Gradle `productFlavors`; iOS gets nine `<Config>-<flavor>` build configurations, three shared schemes and nine small xcconfig files. `lib/main.dart` maps Flutter's `appFlavor` to the existing `Flavor` enum; the three `main_<flavor>.dart` entry points are deleted. `tool/native_contract.json` holds every per-flavor value and `tool/check_native_config.dart` enforces them on every commit and in CI.

**Tech Stack:** Flutter 3.44.6 / Dart 3.12.2, AGP 8.11.1 Kotlin DSL, Xcode project (no Podfile; Swift Package Manager), `flutter_launcher_icons` 0.14.4, GitHub Actions. Throwaway Python 3.12 + Pillow scripts (already installed) for the icon images and the one-off Xcode project conversion.

**Spec:** [docs/superpowers/specs/2026-12-07-native-flavors-design.md](../specs/2026-12-07-native-flavors-design.md), including its "Amendments made while planning" section.

## Global Constraints

- Flavor names: `dev`, `staging`, `prod` everywhere (`--flavor`, `Flavor` enum, Android source sets, iOS schemes, `ios/config/<flavor>/`, icon config file names).
- Identity: dev `com.example.flutterbedrock.dev` "Bedrock Dev"; staging `com.example.flutterbedrock.stg` "Bedrock Stg"; prod `com.example.flutterbedrock` (no suffix) "Flutter Bedrock".
- Deep links: dev `bedrockdev` + `dev.links.example.com`; staging `bedrockstg` + `stg.links.example.com`; prod `bedrock` + `links.example.com`.
- iOS icon sets: `AppIcon-dev`, `AppIcon-staging`, `AppIcon-prod`.
- A missing or unknown `appFlavor` throws; it never falls back to dev.
- pubspec `default-flavor: dev`; a plain `flutter run` runs dev.
- No new pub dependency. Pin anything native you touch in `tool/native_contract.json`.
- Never delete or rename `// bedrock:anchor` markers. Generated code is committed, never hand-edited.
- Every commit message is a Conventional Commit and ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Work on branch `feat/native-flavors`. Do not push or open a PR without the owner's explicit go-ahead.
- This machine is Windows with `core.autocrlf=true`: text files have CRLF in the working tree. Dart regexes must not depend on `\n` alone; Python `read_text`/`write_text` handle the conversion.
- No macOS here: iOS changes are verified only by `check_native_config` and the CI Build iOS job on the PR. Say so in reports.

## File map

| File | Change | Task |
| --- | --- | --- |
| `tool/check_native_config.dart` | `allowed`/`count` options; per-flavor Android, icon and iOS checks | 1, 2, 4, 5 |
| `test/tool/native_config_test.dart` | engine tests, per-flavor tests | 1, 2, 4, 5 |
| `tool/native_contract.json` | `deepLinks` → `flavors` | 2 |
| `android/app/build.gradle.kts` | `productFlavors` | 2 |
| `android/app/src/main/AndroidManifest.xml` | label and link placeholders | 2 |
| `pubspec.yaml` | `default-flavor: dev`; icon block removed | 2, 4 |
| `lib/core/config/flavor.dart`, `lib/main.dart` | `Flavor.fromAppFlavor`, flavor-driven entry point | 3 |
| `lib/main_dev.dart`, `lib/main_staging.dart`, `lib/main_prod.dart` | deleted | 3 |
| `test/core/config/flavor_test.dart` | new | 3 |
| `tool/find_unused_dart.dart`, `.github/ISSUE_TEMPLATE/bug_report.md` | entry-point references | 3 |
| `assets/logo/app-logo-{dev,stg}.png`, `app-logo-{dev,stg}-foreground.png` | new ribbon images | 4 |
| `flutter_launcher_icons-{dev,staging,prod}.yaml` | new icon configs | 4 |
| `android/app/src/{dev,staging,prod}/res/**` | generated icons | 4 |
| `android/app/src/main/res/mipmap-*` | deleted | 4 |
| `ios/Runner/Assets.xcassets/AppIcon-{dev,staging,prod}.appiconset` | generated icons | 4 |
| `ios/Runner.xcodeproj/project.pbxproj` | nine configurations, Firebase phase | 5 |
| `ios/Flutter/{Debug,Release,Profile}-{dev,staging,prod}.xcconfig` | new | 5 |
| `ios/Runner.xcodeproj/xcshareddata/xcschemes/{dev,staging,prod}.xcscheme` | new; `Runner.xcscheme` deleted | 5 |
| `ios/Runner/Info.plist` | display name and URL scheme variables | 5 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset` | deleted | 5 |
| `ios/config/README.md`, `ios/config/{dev,staging,prod}/.gitkeep` | new Firebase slots | 5 |
| `tool/setup_project.dart`, `test/tool/setup_project_test.dart` | per-flavor rename | 6 |
| `tool/check_release_readiness.dart` | prod Firebase paths | 7 |
| `.github/workflows/ci.yml`, `.github/workflows/release.yml` | `--flavor` builds | 7 |
| `docs/deployment.md`, `docs/deep-links.md`, `docs/ci-cd.md`, `README.md`, `docs/component-catalog.md`, `docs/customization.md`, `docs/starting-a-project.md`, `CHANGELOG.md` | docs | 8 |
| `docs/superpowers/2026-12-07-production-readiness-roadmap.md` | status, carry-forward | 9 |

## Shared reference: `nativeChecks` helpers

Tasks 2, 4 and 5 add checks to `nativeChecks(contract)` in `tool/check_native_config.dart`. They share these two private helpers, added in Task 2:

```dart
/// The contract's `flavors` map, in declaration order.
Map<String, Map<String, dynamic>> _flavors(Map<String, dynamic> contract) =>
    (contract['flavors']! as Map<String, dynamic>).map(
      (name, value) => MapEntry(name, value as Map<String, dynamic>),
    );

/// The start of [flavor]'s `create("<flavor>") { ... }` Gradle block, up to
/// (lazily) the setting that follows. `[^}]` keeps a match inside one block.
String _gradleBlock(String flavor) =>
    'create\\("${RegExp.escape(flavor)}"\\)\\s*\\{[^}]*?';
```

---

### Task 1: Checker engine — `allowed`, `count`, optional groups

**Files:**
- Modify: `tool/check_native_config.dart` (`NativeCheck`, `evaluateNativeChecks`)
- Test: `test/tool/native_config_test.dart`

**Interfaces:**
- Produces: `NativeCheck({..., Set<String>? allowed, int? count})`. With `allowed`, every match's group 1 must be in the set (`expected` is only the text shown in the report). With `count`, the pattern must match exactly that many times, otherwise one failure with `actual == '<n> matches (expected <count>)'`. An unmatched optional group 1 reads as `''`.

- [ ] **Step 1: Write the failing tests**

Add to the end of `main()` in `test/tool/native_config_test.dart`:

```dart
  group('evaluateNativeChecks', () {
    NativeReport run(NativeCheck check, String text) =>
        evaluateNativeChecks([check], read: (_) => text);

    NativeCheck check(
      String pattern, {
      String expected = 'a',
      Set<String>? allowed,
      int? count,
    }) => NativeCheck(
      file: 'fixture',
      label: 'fixture value',
      pattern: RegExp(pattern),
      expected: expected,
      fix: 'fix it',
      allowed: allowed,
      count: count,
    );

    test('an unmatched optional group reads as empty', () {
      final optional = check(r'k(?:=(\w+))?;', expected: '');
      expect(run(optional, 'k;').failures, isEmpty);
      expect(run(optional, 'k=v;').failures.single.actual, 'v');
    });

    test('allowed accepts every listed value and rejects others', () {
      final listed = check(r'v=(\w+)', allowed: {'a', 'b'});
      expect(run(listed, 'v=a v=b').failures, isEmpty);
      expect(run(listed, 'v=a v=c').failures.single.actual, 'c');
    });

    test('count fails when the number of matches differs', () {
      final twice = check(r'v=(\w+)', count: 2);
      expect(run(twice, 'v=a v=a').failures, isEmpty);
      final failure = run(twice, 'v=a').failures.single;
      expect(failure.actual, '1 matches (expected 2)');
      expect(failure.line, 1);
      expect(
        run(twice, 'nothing').failures.single.actual,
        '0 matches (expected 2)',
      );
    });
  });
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `flutter test test/tool/native_config_test.dart`
Expected: compile error, "No named parameter with the name 'allowed'".

- [ ] **Step 3: Implement**

In `NativeCheck`, add the two constructor parameters `this.allowed,` and `this.count,` after `this.optional = false,`, and these fields after `optional`:

```dart
  /// When set, every match must be one of these values; [expected] is then
  /// only the text the report shows.
  final Set<String>? allowed;

  /// When set, the pattern must match exactly this many times.
  final int? count;
```

In `evaluateNativeChecks`, replace the body of the `for (final check in checks)` loop after the `text == null` block with:

```dart
    final matches = check.pattern.allMatches(text).toList();
    final count = check.count;
    if (count != null && matches.length != count) {
      failures.add(
        NativeFailure(
          check,
          '${matches.length} matches (expected $count)',
          matches.isEmpty ? 0 : _lineOf(text, matches.first.start),
        ),
      );
      continue;
    }
    if (matches.isEmpty) {
      if (check.optional) continue;
      failures.add(NativeFailure(check, null, 0));
      continue;
    }
    for (final match in matches) {
      // An optional group that did not take part reads as empty: prod's
      // absent applicationIdSuffix is the empty suffix.
      final actual = match.group(1) ?? '';
      final allowed = check.allowed;
      final ok = allowed == null
          ? actual == check.expected
          : allowed.contains(actual);
      if (!ok) {
        failures.add(NativeFailure(check, actual, _lineOf(text, match.start)));
      }
    }
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `flutter test test/tool/native_config_test.dart`
Expected: all tests pass, including the existing four.

- [ ] **Step 5: Commit**

```bash
git add tool/check_native_config.dart test/tool/native_config_test.dart
git commit -m "feat(tool): native checks can require a value set or a match count

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Android flavors and the per-flavor contract

**Files:**
- Modify: `tool/native_contract.json` (whole file)
- Modify: `tool/check_native_config.dart` (`nativeChecks`, `_loadContract`, header comment)
- Modify: `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `pubspec.yaml`
- Test: `test/tool/native_config_test.dart`

**Interfaces:**
- Consumes: `NativeCheck.allowed`/`count` (Task 1).
- Produces: contract key `flavors` → `{dev|staging|prod: {idSuffix, displayName, appIcon, deepLinkScheme, linkHost}}` (the top-level `deepLinks` key is gone); helpers `_flavors(contract)` and `_gradleBlock(flavor)`; check labels `<flavor> applicationIdSuffix`, `<flavor> app_name`, `<flavor> deep-link scheme`, `<flavor> App Links host`, `Android app label`, `Android deep-link scheme`, `Android App Links host`.

- [ ] **Step 1: Replace the contract**

Write `tool/native_contract.json` with exactly this content (two-space JSON, no blank lines, so that `setup_project` in Task 6 can re-encode it without reformatting):

```json
{
  "_comment": [
    "Single source of truth for every pinned native value.",
    "`tool/check_native_config.dart` asserts each entry against the file it",
    "names, so a drifting Gradle/AGP/Kotlin/iOS setting or a per-flavor",
    "identity value fails CI with the file, the expected value and the",
    "actual one. On a DELIBERATE change, edit this file and the native file",
    "it points at together, in one commit. The Flutter SDK version lives in",
    "`.flutter-version` instead (CI reads that file directly); it is mirrored",
    "here only so one file describes the whole contract."
  ],
  "flutter": "3.44.6",
  "dart": "3.12.2",
  "jdkMajor": 17,
  "android": {
    "gradleWrapper": "8.14",
    "androidGradlePlugin": "8.11.1",
    "kotlin": "2.2.20",
    "minSdk": 24,
    "javaVersion": "17",
    "desugarJdkLibs": "2.1.4"
  },
  "ios": {
    "deploymentTarget": "15.0",
    "swiftVersion": "5.0"
  },
  "flavors": {
    "dev": {
      "idSuffix": ".dev",
      "displayName": "Bedrock Dev",
      "appIcon": "AppIcon-dev",
      "deepLinkScheme": "bedrockdev",
      "linkHost": "dev.links.example.com"
    },
    "staging": {
      "idSuffix": ".stg",
      "displayName": "Bedrock Stg",
      "appIcon": "AppIcon-staging",
      "deepLinkScheme": "bedrockstg",
      "linkHost": "stg.links.example.com"
    },
    "prod": {
      "idSuffix": "",
      "displayName": "Flutter Bedrock",
      "appIcon": "AppIcon-prod",
      "deepLinkScheme": "bedrock",
      "linkHost": "links.example.com"
    }
  }
}
```

- [ ] **Step 2: Write the failing tests**

In `test/tool/native_config_test.dart`, replace the setup lines at the top of `main()` (from `final contract =` through `const entitlements = ...;` and `readRepo`) with:

```dart
  final contract =
      jsonDecode(File('tool/native_contract.json').readAsStringSync())
          as Map<String, dynamic>;
  final checks = nativeChecks(contract);
  const gradle = 'android/app/build.gradle.kts';
  const manifest = 'android/app/src/main/AndroidManifest.xml';
  const entitlements = 'ios/Runner/Runner.entitlements';

  String? readRepo(String path) {
    final file = File(path);
    return file.existsSync() ? file.readAsStringSync() : null;
  }

  /// The repository, with [path]'s text passed through [edit].
  String? Function(String) editing(
    String path,
    String Function(String text) edit,
  ) => (p) {
    final text = readRepo(p);
    return p == path && text != null ? edit(text) : text;
  };
```

Delete the test `'a drifted deep-link scheme fails with its line'` and add these tests after `'the repository matches the contract'`:

```dart
  test('a drifted flavor deep-link scheme fails with its line', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(gradle, (t) => t.replaceFirst('"bedrockdev"', '"other"')),
    );
    final failure = report.failures.single;
    expect(failure.check.label, 'dev deep-link scheme');
    expect(failure.actual, 'other');
    expect(failure.line, greaterThan(0));
  });

  test('prod has no applicationIdSuffix, and gaining one fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        gradle,
        (t) => t.replaceFirst(
          RegExp(r'create\("prod"\)\s*\{'),
          'create("prod") {\n            applicationIdSuffix = ".prod"\n',
        ),
      ),
    );
    final failure = report.failures.single;
    expect(failure.check.label, 'prod applicationIdSuffix');
    expect(failure.actual, '.prod');
  });

  test('a missing flavor block fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(gradle, (t) => t.replaceFirst('create("staging")', 'x')),
    );
    expect(
      report.failures.map((f) => '${f.check.label}: ${f.actual}'),
      contains('staging app_name: 0 matches (expected 1)'),
    );
  });

  test('a literal label in the manifest fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        manifest,
        (t) => t.replaceFirst(
          'android:label="@string/app_name"',
          'android:label="Bedrock"',
        ),
      ),
    );
    expect(report.failures.single.check.label, 'Android app label');
    expect(report.failures.single.actual, 'Bedrock');
  });
```

The two entitlements tests stay as they are in this task (the expected host now comes from the contract's prod flavor through `nativeChecks`).

- [ ] **Step 3: Run the tests to verify they fail**

Run: `flutter test test/tool/native_config_test.dart`
Expected: FAIL. `nativeChecks` throws a null-check error reading `contract['deepLinks']`.

- [ ] **Step 4: Update the checker**

In `tool/check_native_config.dart`:

1. Add the two helpers from "Shared reference: `nativeChecks` helpers" above `/// What [checks] find in the files`.
2. In `nativeChecks`, replace `final deepLinks = contract['deepLinks']! as Map<String, dynamic>;` with:

```dart
  final flavors = _flavors(contract);
  final prod = flavors['prod']!;
  const gradle = 'android/app/build.gradle.kts';
  const manifest = 'android/app/src/main/AndroidManifest.xml';
```

3. Replace the whole `// --- Deep links (docs/deep-links.md) ---` group (the six checks from `'Android deep-link scheme'` through `'iOS Universal Links host'`) with:

```dart
    // --- Android flavors (docs/deployment.md#flavors) ------------------------
    for (final MapEntry(key: flavor, value: v) in flavors.entries) ...[
      NativeCheck(
        file: gradle,
        label: '$flavor applicationIdSuffix',
        // The optional group is empty when the block has no suffix (prod).
        // applicationIdSuffix must come before resValue in each block.
        pattern: RegExp(
          '${_gradleBlock(flavor)}'
          r'(?:applicationIdSuffix\s*=\s*"([^"]*)"[^}]*?)?resValue\(',
        ),
        expected: v['idSuffix'] as String,
        fix:
            'Set applicationIdSuffix in productFlavors create("$flavor") '
            '(omit it for an empty suffix), before resValue.',
        count: 1,
      ),
      NativeCheck(
        file: gradle,
        label: '$flavor app_name',
        pattern: RegExp(
          '${_gradleBlock(flavor)}'
          r'resValue\("string",\s*"app_name",\s*"([^"]*)"\)',
        ),
        expected: v['displayName'] as String,
        fix: 'The home-screen name of the $flavor install.',
        count: 1,
      ),
      NativeCheck(
        file: gradle,
        label: '$flavor deep-link scheme',
        pattern: RegExp(
          '${_gradleBlock(flavor)}'
          r'manifestPlaceholders\["deepLinkScheme"\]\s*=\s*"([^"]*)"',
        ),
        expected: v['deepLinkScheme'] as String,
        fix:
            'Each flavor needs its own scheme so a link opens exactly one '
            'install (docs/deep-links.md).',
        count: 1,
      ),
      NativeCheck(
        file: gradle,
        label: '$flavor App Links host',
        pattern: RegExp(
          '${_gradleBlock(flavor)}'
          r'manifestPlaceholders\["linkHost"\]\s*=\s*"([^"]*)"',
        ),
        expected: v['linkHost'] as String,
        fix: 'Host assetlinks.json on it (docs/deep-links.md).',
        count: 1,
      ),
    ],
    NativeCheck(
      file: manifest,
      label: 'Android app label',
      pattern: RegExp(r'android:label="([^"]+)"'),
      expected: '@string/app_name',
      fix: 'The label comes from each flavor\'s resValue app_name.',
    ),
    NativeCheck(
      file: manifest,
      label: 'Android deep-link scheme',
      pattern: RegExp(r'<data android:scheme="(?!https")([^"]+)"\s*/>'),
      expected: r'${deepLinkScheme}',
      fix: 'The scheme comes from each flavor\'s manifestPlaceholders.',
    ),
    NativeCheck(
      file: manifest,
      label: 'Android App Links host',
      pattern: RegExp(
        r'<data android:scheme="https" android:host="([^"]+)"\s*/>',
      ),
      expected: r'${linkHost}',
      fix: 'The host comes from each flavor\'s manifestPlaceholders.',
    ),
    NativeCheck(
      file: manifest,
      label: 'flutter_deeplinking_enabled',
      pattern: RegExp(
        '<meta-data android:name="flutter_deeplinking_enabled" '
        'android:value="([^"]+)"',
      ),
      expected: 'true',
      fix:
          'go_router receives links only through Flutter deep linking. Set '
          'it to false only when a links plugin takes over.',
    ),

    // --- iOS deep links (still literal until the iOS flavors land) ---------
    NativeCheck(
      file: 'ios/Runner/Info.plist',
      label: 'iOS URL scheme',
      pattern: RegExp(
        r'<key>CFBundleURLSchemes</key>\s*<array>\s*<string>([^<]+)</string>',
      ),
      expected: prod['deepLinkScheme'] as String,
      fix: 'Keep CFBundleURLSchemes and the contract in step.',
    ),
    NativeCheck(
      file: 'ios/Runner/Info.plist',
      label: 'FlutterDeepLinkingEnabled',
      pattern: RegExp(
        r'<key>FlutterDeepLinkingEnabled</key>\s*<(true|false)/>',
      ),
      expected: 'true',
      fix: 'go_router receives links only through Flutter deep linking.',
    ),
    NativeCheck(
      file: 'ios/Runner/Runner.entitlements',
      label: 'iOS Universal Links host',
      pattern: RegExp('<string>applinks:([^<]+)</string>'),
      expected: prod['linkHost'] as String,
      fix:
          'Universal Links are opt-in (docs/deep-links.md); the host must '
          'match the Android App Links host.',
      optional: true,
    ),
```

4. In `_loadContract`, change `for (final key in const ['android', 'ios', 'deepLinks'])` to `for (final key in const ['android', 'ios', 'flavors'])`.
5. In the header comment, replace the AndroidManifest lines with:

```
//   * android/app/build.gradle.kts (productFlavors)     — per-flavor id
//                                                         suffix, app name,
//                                                         deep-link scheme and
//                                                         App Links host
//   * android/app/src/main/AndroidManifest.xml          — label and link
//                                                         placeholders, Flutter
//                                                         deep linking flag
```

- [ ] **Step 5: Add the Gradle flavors**

In `android/app/build.gradle.kts`, insert after the closing `}` of `defaultConfig { ... }`:

```kotlin
    // Native flavors (docs/deployment.md#flavors). Run with
    // `flutter run --flavor <dev|staging|prod>`; a plain `flutter run` is dev
    // (pubspec `default-flavor`). tool/native_contract.json pins every value
    // below and tool/check_native_config.dart enforces it. Keep
    // applicationIdSuffix before resValue in each block: the check relies on
    // the order. prod has no suffix: its id is the one you publish.
    flavorDimensions += "env"
    productFlavors {
        create("dev") {
            dimension = "env"
            applicationIdSuffix = ".dev"
            resValue("string", "app_name", "Bedrock Dev")
            manifestPlaceholders["deepLinkScheme"] = "bedrockdev"
            manifestPlaceholders["linkHost"] = "dev.links.example.com"
        }
        create("staging") {
            dimension = "env"
            applicationIdSuffix = ".stg"
            resValue("string", "app_name", "Bedrock Stg")
            manifestPlaceholders["deepLinkScheme"] = "bedrockstg"
            manifestPlaceholders["linkHost"] = "stg.links.example.com"
        }
        create("prod") {
            dimension = "env"
            resValue("string", "app_name", "Flutter Bedrock")
            manifestPlaceholders["deepLinkScheme"] = "bedrock"
            manifestPlaceholders["linkHost"] = "links.example.com"
        }
    }
```

In the same file, replace the push comment line `//  1. Add your own \`google-services.json\` under android/app/.` with:

```kotlin
    //  1. Add each flavor's `google-services.json` under
    //     android/app/src/<dev|staging|prod>/ (one Firebase app per id).
```

- [ ] **Step 6: Use the placeholders in the manifest**

In `android/app/src/main/AndroidManifest.xml`, make exactly these three replacements:
- `android:label="Flutter Bedrock"` → `android:label="@string/app_name"`
- `<data android:scheme="bedrock" />` → `<data android:scheme="${deepLinkScheme}" />`
- `<data android:scheme="https" android:host="links.example.com" />` → `<data android:scheme="https" android:host="${linkHost}" />`

- [ ] **Step 7: Set the default flavor**

In `pubspec.yaml`, inside the `flutter:` section, add after `uses-material-design: true`:

```yaml

  # A plain `flutter run` / `flutter build` / `flutter test integration_test`
  # selects this flavor (docs/deployment.md#flavors).
  default-flavor: dev
```

- [ ] **Step 8: Run the tests and the checker**

Run: `flutter test test/tool/native_config_test.dart`
Expected: all pass.
Run: `dart run tool/check_native_config.dart`
Expected: `check_native_config: OK — <n> native settings match tool/native_contract.json.`

- [ ] **Step 9: Build each flavor and read its identity**

Run (each takes a few minutes the first time):

```bash
flutter build apk --debug
flutter build apk --debug --flavor staging
flutter build apk --debug --flavor prod
AAPT="${ANDROID_HOME:-$LOCALAPPDATA/Android/Sdk}/build-tools/35.0.0/aapt"
for f in dev staging prod; do "$AAPT" dump badging "build/app/outputs/flutter-apk/app-$f-debug.apk" | grep -E "^package:|^application-label:"; done
```

Expected (the plain build is dev):
```
package: name='com.example.flutterbedrock.dev' ...
application-label:'Bedrock Dev'
package: name='com.example.flutterbedrock.stg' ...
application-label:'Bedrock Stg'
package: name='com.example.flutterbedrock' ...
application-label:'Flutter Bedrock'
```

Also confirm the merged manifest has the flavor scheme:
Run: `"$AAPT" dump xmltree build/app/outputs/flutter-apk/app-staging-debug.apk AndroidManifest.xml | grep -A1 "android:scheme"`
Expected: a `bedrockstg` scheme and `stg.links.example.com` host.

- [ ] **Step 10: Commit**

```bash
git add tool/native_contract.json tool/check_native_config.dart test/tool/native_config_test.dart android/app/build.gradle.kts android/app/src/main/AndroidManifest.xml pubspec.yaml
git commit -m "feat(android): dev, staging and prod product flavors

Each flavor has its own application id, home-screen name, deep-link
scheme and App Links host, pinned in native_contract.json and checked
by check_native_config. pubspec default-flavor keeps a plain flutter
run on dev.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: The native flavor selects the Dart flavor

**Files:**
- Modify: `lib/core/config/flavor.dart`, `lib/main.dart`
- Delete: `lib/main_dev.dart`, `lib/main_staging.dart`, `lib/main_prod.dart`
- Modify: `tool/find_unused_dart.dart:24-30`, `.github/ISSUE_TEMPLATE/bug_report.md:29`
- Test: create `test/core/config/flavor_test.dart`

**Interfaces:**
- Produces: `static Flavor Flavor.fromAppFlavor(String? name)`; throws `StateError` on null or an unknown name.

- [ ] **Step 1: Write the failing test**

Create `test/core/config/flavor_test.dart`:

```dart
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Flavor.fromAppFlavor', () {
    test('maps each native flavor name', () {
      expect(Flavor.fromAppFlavor('dev'), Flavor.dev);
      expect(Flavor.fromAppFlavor('staging'), Flavor.staging);
      expect(Flavor.fromAppFlavor('prod'), Flavor.prod);
    });

    test('refuses a build without a flavor instead of guessing dev', () {
      expect(
        () => Flavor.fromAppFlavor(null),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(contains('(none)'), contains('--flavor')),
          ),
        ),
      );
    });

    test('refuses an unknown flavor name', () {
      expect(
        () => Flavor.fromAppFlavor('stg'),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('"stg"'),
          ),
        ),
      );
    });
  });
}
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `flutter test test/core/config/flavor_test.dart`
Expected: compile error, "Member not found: 'fromAppFlavor'".

- [ ] **Step 3: Implement**

In `lib/core/config/flavor.dart`, replace the doc comment above `enum Flavor` with:

```dart
/// The build/runtime environment the app is running against.
///
/// Selected by the native flavor (`flutter run --flavor <dev|staging|prod>`,
/// read through Flutter's `appFlavor`) and used to choose which `.env` file
/// to load and to gate environment-specific behaviour (e.g. verbose logging,
/// debug banners). See docs/deployment.md#flavors.
```

and add after `bool get isProd => this == Flavor.prod;`:

```dart

  /// The flavor Flutter's `--flavor` selected ([name] is `appFlavor`).
  ///
  /// Throws rather than guessing: a prod-id build running dev settings would
  /// ship mocks and dev endpoints to users.
  static Flavor fromAppFlavor(String? name) {
    for (final flavor in Flavor.values) {
      if (flavor.name == name) return flavor;
    }
    throw StateError(
      'Unknown build flavor ${name == null ? '(none)' : '"$name"'}. Build '
      'with flutter run --flavor <dev|staging|prod> (docs/deployment.md).',
    );
  }
```

Replace `lib/main.dart` with:

```dart
import 'package:flutter/services.dart';
import 'package:flutter_bedrock/bootstrap.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';

/// The app's only entry point. The native flavor selects the environment:
///   flutter run                          (dev, the pubspec default-flavor)
///   flutter run --flavor staging
///   flutter run --flavor prod --release
/// See docs/deployment.md#flavors.
void main() => bootstrap(Flavor.fromAppFlavor(appFlavor));
```

Delete the three entry points:

```bash
git rm lib/main_dev.dart lib/main_staging.dart lib/main_prod.dart
```

- [ ] **Step 4: Update the two references**

In `tool/find_unused_dart.dart`, remove the three lines `'lib/main_dev.dart',`, `'lib/main_staging.dart',`, `'lib/main_prod.dart',` from `_roots`.

In `.github/ISSUE_TEMPLATE/bug_report.md`, replace
`- Flavor entrypoint: <!-- lib/main_dev.dart, main_staging.dart, main_prod.dart -->`
with
`- Flavor: <!-- dev, staging or prod (the --flavor you ran) -->`

- [ ] **Step 5: Run the tests and checks**

Run: `flutter test test/core/config/flavor_test.dart`
Expected: 3 tests pass.
Run: `flutter analyze --fatal-infos --fatal-warnings`
Expected: `No issues found!`
Run: `dart run tool/find_unused_dart.dart`
Expected: the same report as before this task (it is report-only); no `lib/main.dart` or `lib/bootstrap.dart` in it.
Run: `git grep -n "main_dev\|main_staging\|main_prod" -- lib test integration_test tool .github/ISSUE_TEMPLATE`
Expected: no output.

- [ ] **Step 6: Run the app on the emulator**

Start the Pixel_9 emulator if it is not running (`flutter emulators --launch Pixel_9`), then:

Run: `flutter run --flavor staging -d emulator-5554` and wait for the first frame.
Expected: the app reaches its first screen with no startup error (a missing or wrong flavor would throw the `Unknown build flavor` StateError in the log), and the launcher shows "Bedrock Stg". Quit with `q`.

- [ ] **Step 7: Commit**

```bash
git add lib/core/config/flavor.dart lib/main.dart test/core/config/flavor_test.dart tool/find_unused_dart.dart .github/ISSUE_TEMPLATE/bug_report.md
git commit -m "feat(config): the native flavor selects the Dart flavor

lib/main.dart maps Flutter's appFlavor to Flavor and refuses a missing
or unknown name. The main_dev, main_staging and main_prod entry points
are removed.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Flavor icons with a corner ribbon

**Files:**
- Create: `assets/logo/app-logo-dev.png`, `assets/logo/app-logo-stg.png`, `assets/logo/app-logo-dev-foreground.png`, `assets/logo/app-logo-stg-foreground.png`
- Create: `flutter_launcher_icons-dev.yaml`, `flutter_launcher_icons-staging.yaml`, `flutter_launcher_icons-prod.yaml`
- Modify: `pubspec.yaml` (remove the `flutter_launcher_icons:` block)
- Generated: `android/app/src/{dev,staging,prod}/res/**`, `ios/Runner/Assets.xcassets/AppIcon-{dev,staging,prod}.appiconset/**`
- Delete: `android/app/src/main/res/mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png`
- Modify: `tool/check_native_config.dart`, `test/tool/native_config_test.dart`

**Interfaces:**
- Consumes: `_flavors(contract)` (Task 2), contract `appIcon`.
- Produces: check labels `<flavor> launcher icon config`, `<flavor> Android adaptive icon`, `<flavor> iOS icon set`.

- [ ] **Step 1: Write the failing test**

Add to `test/tool/native_config_test.dart`:

```dart
  test('every flavor has an icon config and generated icon sets', () {
    final labels = checks.map((c) => c.label).toSet();
    for (final flavor in ['dev', 'staging', 'prod']) {
      expect(labels, contains('$flavor launcher icon config'));
      expect(labels, contains('$flavor Android adaptive icon'));
      expect(labels, contains('$flavor iOS icon set'));
    }
    final report = evaluateNativeChecks(
      checks,
      read: (path) =>
          path == 'flutter_launcher_icons-staging.yaml' ? null : readRepo(path),
    );
    expect(report.missingFiles, ['flutter_launcher_icons-staging.yaml']);
  });
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `flutter test test/tool/native_config_test.dart`
Expected: FAIL on `contains('dev launcher icon config')`.

- [ ] **Step 3: Add the icon checks**

In `nativeChecks`, add after the Android flavors loop (before `NativeCheck(file: manifest, label: 'Android app label'`):

```dart
    // --- Launcher icons (flutter_launcher_icons-<flavor>.yaml) --------------
    for (final MapEntry(key: flavor, value: v) in flavors.entries) ...[
      NativeCheck(
        file: 'flutter_launcher_icons-$flavor.yaml',
        label: '$flavor launcher icon config',
        pattern: RegExp(r'^(flutter_launcher_icons):', multiLine: true),
        expected: 'flutter_launcher_icons',
        fix:
            'Each flavor needs its own icon config; run '
            'dart run flutter_launcher_icons after changing one.',
      ),
      NativeCheck(
        file: 'android/app/src/$flavor/res/mipmap-anydpi-v26/ic_launcher.xml',
        label: '$flavor Android adaptive icon',
        pattern: RegExp('<(adaptive-icon)'),
        expected: 'adaptive-icon',
        fix: 'Run dart run flutter_launcher_icons.',
      ),
      NativeCheck(
        file:
            'ios/Runner/Assets.xcassets/${v['appIcon']}.appiconset/'
            'Contents.json',
        label: '$flavor iOS icon set',
        pattern: RegExp('"(images)"'),
        expected: 'images',
        fix:
            'Run dart run flutter_launcher_icons; the set name must match '
            'the contract appIcon.',
      ),
    ],
```

- [ ] **Step 4: Make the ribbon images (throwaway script, not committed)**

Save this as `make_ribbons.py` in your scratchpad directory (never in the repo):

```python
"""Throwaway: draw a corner ribbon on the placeholder logo.
python -I make_ribbons.py <src.png> <out.png> <LABEL> <#rrggbb> <cx> <cy>
cx, cy: the ribbon's centre as fractions of the width and height.
"""
import sys
from PIL import Image, ImageDraw, ImageFont

src, out, label, color, cx, cy = sys.argv[1:7]
img = Image.open(src).convert('RGBA')
w, h = img.size
band = Image.new('RGBA', (int(w * 1.2), int(h * 0.15)), color)
draw = ImageDraw.Draw(band)
try:
    font = ImageFont.truetype('arialbd.ttf', int(h * 0.10))
except OSError:
    font = ImageFont.load_default(size=int(h * 0.10))
left, top, right, bottom = draw.textbbox((0, 0), label, font=font)
draw.text(
    ((band.width - (right - left)) / 2 - left,
     (band.height - (bottom - top)) / 2 - top),
    label, font=font, fill='white')
band = band.rotate(-45, expand=True, resample=Image.BICUBIC)
overlay = Image.new('RGBA', img.size, (0, 0, 0, 0))
x = int(w * float(cx)) - band.width // 2
y = int(h * float(cy)) - band.height // 2
overlay.paste(band, (x, y), band)
Image.alpha_composite(img, overlay).save(out)
print('wrote', out)
```

Run from the repo root (`$SCRATCH` is your scratchpad directory):

```bash
python -I "$SCRATCH/make_ribbons.py" assets/logo/app-logo.png assets/logo/app-logo-dev.png DEV "#d9480f" 0.80 0.20
python -I "$SCRATCH/make_ribbons.py" assets/logo/app-logo.png assets/logo/app-logo-stg.png STG "#1864ab" 0.80 0.20
python -I "$SCRATCH/make_ribbons.py" assets/logo/app-logo.png assets/logo/app-logo-dev-foreground.png DEV "#d9480f" 0.68 0.32
python -I "$SCRATCH/make_ribbons.py" assets/logo/app-logo.png assets/logo/app-logo-stg-foreground.png STG "#1864ab" 0.68 0.32
```

The `-foreground` images put the ribbon inside the adaptive-icon safe zone (the mask crops the outer third). Open all four PNGs with the Read tool and confirm the label is legible and the ribbon crosses the top-right corner (the foreground ones nearer the centre).

- [ ] **Step 5: Write the three icon configs**

Create `flutter_launcher_icons-dev.yaml`:

```yaml
# Launcher icon for the dev flavor. `dart run flutter_launcher_icons`
# regenerates every flavor at once (docs/deployment.md#flavors).
flutter_launcher_icons:
  image_path: "assets/logo/app-logo-dev.png"
  android: "ic_launcher"
  ios: true
  remove_alpha_ios: true
  background_color_ios: "#ffffff"
  min_sdk_android: 24
  # Android adaptive icon: the mask crops the corners, so the foreground has
  # the ribbon inside the safe zone.
  adaptive_icon_background: "#ffffff"
  adaptive_icon_foreground: "assets/logo/app-logo-dev-foreground.png"
```

Create `flutter_launcher_icons-staging.yaml`:

```yaml
# Launcher icon for the staging flavor. `dart run flutter_launcher_icons`
# regenerates every flavor at once (docs/deployment.md#flavors).
flutter_launcher_icons:
  image_path: "assets/logo/app-logo-stg.png"
  android: "ic_launcher"
  ios: true
  remove_alpha_ios: true
  background_color_ios: "#ffffff"
  min_sdk_android: 24
  # Android adaptive icon: the mask crops the corners, so the foreground has
  # the ribbon inside the safe zone.
  adaptive_icon_background: "#ffffff"
  adaptive_icon_foreground: "assets/logo/app-logo-stg-foreground.png"
```

Create `flutter_launcher_icons-prod.yaml`:

```yaml
# Launcher icon for the prod flavor: the plain logo. Swap
# assets/logo/app-logo.png for your own, then run
# `dart run flutter_launcher_icons` (docs/deployment.md#flavors).
flutter_launcher_icons:
  image_path: "assets/logo/app-logo.png"
  android: "ic_launcher"
  ios: true
  remove_alpha_ios: true
  background_color_ios: "#ffffff"
  min_sdk_android: 24
  adaptive_icon_background: "#ffffff"
  adaptive_icon_foreground: "assets/logo/app-logo.png"
```

In `pubspec.yaml`, delete the whole block from `# Launcher icons — run \`dart run flutter_launcher_icons\` after changing.` through `adaptive_icon_foreground: "assets/logo/app-logo.png"` (keep the `flutter_launcher_icons` dev dependency).

- [ ] **Step 6: Generate the icons and remove the unflavored Android ones**

Run: `dart run flutter_launcher_icons`
Expected: output names each flavor (`Flavor: dev`, `Flavor: prod`, `Flavor: staging`) and ends with `Successfully generated launcher icons for flavors`.

Run: `git status --short ios/Runner.xcodeproj/project.pbxproj`
Expected: no output (no configuration name contains a flavor yet, so the tool leaves the project alone).

Then remove the unflavored Android launcher icons, which no flavor may fall back to:

```bash
git rm android/app/src/main/res/mipmap-mdpi/ic_launcher.png android/app/src/main/res/mipmap-hdpi/ic_launcher.png android/app/src/main/res/mipmap-xhdpi/ic_launcher.png android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png
```

Run: `ls android/app/src/dev/res android/app/src/staging/res android/app/src/prod/res`
Expected: each has `mipmap-*dpi`, `mipmap-anydpi-v26`, `drawable-*dpi` and `values` (colors.xml).

- [ ] **Step 7: Run the tests and the checker**

Run: `flutter test test/tool/native_config_test.dart`
Expected: all pass.
Run: `dart run tool/check_native_config.dart`
Expected: OK.

- [ ] **Step 8: Look at the icons on the emulator**

```bash
flutter build apk --debug
flutter build apk --debug --flavor staging
flutter build apk --debug --flavor prod
adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-dev-debug.apk
adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-staging-debug.apk
adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-prod-debug.apk
```

Open the app drawer on the emulator and take a screenshot (`adb -s emulator-5554 exec-out screencap -p > "$SCRATCH/icons.png"`, then Read it). Expected: three icons, "Bedrock Dev" with an orange DEV ribbon, "Bedrock Stg" with a blue STG ribbon, "Flutter Bedrock" plain. If the prod logo itself is cropped by the adaptive mask, note it in the task report (it is the existing placeholder, newly shown as an adaptive icon); do not change the logo.

- [ ] **Step 9: Commit**

```bash
git add assets/logo flutter_launcher_icons-*.yaml pubspec.yaml android/app/src/dev android/app/src/staging android/app/src/prod ios/Runner/Assets.xcassets tool/check_native_config.dart test/tool/native_config_test.dart
git commit -m "feat(icons): a launcher icon per flavor with a DEV or STG ribbon

flutter_launcher_icons-<flavor>.yaml generates the Android and iOS
icon sets for each flavor; the unflavored Android icons are removed.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: iOS flavors

**Files:**
- Modify: `ios/Runner.xcodeproj/project.pbxproj`, `ios/Runner/Info.plist`
- Create: `ios/Flutter/{Debug,Release,Profile}-{dev,staging,prod}.xcconfig` (9), `ios/Runner.xcodeproj/xcshareddata/xcschemes/{dev,staging,prod}.xcscheme`
- Delete: `ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme`, `ios/Runner/Assets.xcassets/AppIcon.appiconset/`
- Create: `ios/config/README.md`, `ios/config/{dev,staging,prod}/.gitkeep`
- Modify: `tool/check_native_config.dart`, `test/tool/native_config_test.dart`

**Interfaces:**
- Consumes: `_flavors(contract)` (Task 2), the `AppIcon-<flavor>` sets (Task 4).
- Produces: xcconfig settings `APP_FLAVOR`, `APP_ID_SUFFIX`, `APP_DISPLAY_NAME`, `DEEP_LINK_SCHEME`, `LINK_HOST` (Task 6 rewrites `APP_DISPLAY_NAME` and `DEEP_LINK_SCHEME`); schemes named after the flavors; the "Copy Firebase config" build phase.

- [ ] **Step 1: Write the failing tests**

In `test/tool/native_config_test.dart`, add these lines after `final checks = nativeChecks(contract);`:

```dart
  final flavors = contract['flavors']! as Map<String, dynamic>;
  final prod = flavors['prod']! as Map<String, dynamic>;
  const pbxproj = 'ios/Runner.xcodeproj/project.pbxproj';
```

then add:

```dart
  test('an unflavored Xcode configuration fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        pbxproj,
        (t) => t.replaceFirst('name = Debug-dev;', 'name = Debug;'),
      ),
    );
    final labels = report.failures.map((f) => f.check.label);
    expect(labels, contains('Xcode build configuration names'));
    expect(labels, contains('Debug-dev configurations'));
  });

  test('a configuration with the wrong icon set fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        pbxproj,
        (t) => t.replaceFirst(
          'ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon-staging;',
          'ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;',
        ),
      ),
    );
    final failure = report.failures.single;
    expect(failure.check.label, endsWith('-staging app icon'));
    expect(failure.actual, 'AppIcon');
  });

  test('flutter_launcher_icons rewriting a project-level setting fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        pbxproj,
        (t) => t.replaceFirst(
          'ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS = YES;',
          'ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS = AppIcon-dev;',
        ),
      ),
    );
    expect(report.failures.single.actual, 'AppIcon-dev');
  });

  test('a drifted xcconfig value fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        'ios/Flutter/Release-staging.xcconfig',
        (t) => t.replaceFirst('Bedrock Stg', 'Other'),
      ),
    );
    final failure = report.failures.single;
    expect(failure.check.label, 'Release-staging.xcconfig APP_DISPLAY_NAME');
    expect(failure.actual, 'Other');
  });

  test('a scheme pointing at another flavor fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        'ios/Runner.xcodeproj/xcshareddata/xcschemes/prod.xcscheme',
        (t) => t.replaceFirst('"Release-prod"', '"Release-dev"'),
      ),
    );
    expect(report.failures.single.check.label, 'prod scheme configurations');
    expect(report.failures.single.actual, 'Release-dev');
  });
```

Replace the two entitlements tests (`'Universal Links are checked only once Runner.entitlements exists'` and `'an entitlements file without applinks is not a failure'`) with:

```dart
  test('Universal Links are checked only once Runner.entitlements exists', () {
    expect(
      evaluateNativeChecks(
        checks,
        read: (path) => path == entitlements ? null : readRepo(path),
      ).failures,
      isEmpty,
    );
    final ok = evaluateNativeChecks(
      checks,
      read: (path) => path == entitlements
          ? r'<array><string>applinks:$(LINK_HOST)</string></array>'
          : readRepo(path),
    );
    expect(ok.failures, isEmpty);
    final literal = evaluateNativeChecks(
      checks,
      read: (path) => path == entitlements
          ? '<array><string>applinks:${prod['linkHost']}</string></array>'
          : readRepo(path),
    );
    expect(literal.failures.single.actual, prod['linkHost']);
  });

  test('an entitlements file without applinks is not a failure', () {
    final report = evaluateNativeChecks(
      checks,
      read: (path) => path == entitlements
          ? '<dict><key>aps-environment</key><string>development</string>'
                '</dict>'
          : readRepo(path),
    );
    expect(report.failures, isEmpty);
  });
```

- [ ] **Step 2: Add the iOS checks**

In `nativeChecks`, replace the whole `// --- iOS deep links (still literal until the iOS flavors land) ---` group (its three checks) with:

```dart
    // --- iOS flavors (docs/deployment.md#flavors) ----------------------------
    NativeCheck(
      file: pbxproj,
      label: 'Xcode build configuration names',
      pattern: _xcBuildConfigurationName(r'[^;]+'),
      expected: configNames.join(', '),
      allowed: configNames,
      fix:
          'Every configuration is <Debug|Release|Profile>-<flavor>; an '
          'unflavored one would build without a flavor.',
    ),
    for (final name in configNames)
      NativeCheck(
        file: pbxproj,
        label: '$name configurations',
        pattern: _xcBuildConfigurationName(RegExp.escape(name)),
        expected: name,
        fix: 'The project and both targets each need $name.',
        count: 3,
      ),
    for (final MapEntry(key: flavor, value: v) in flavors.entries)
      for (final config in _xcConfigs) ...[
        NativeCheck(
          file: pbxproj,
          label: '$config-$flavor base xcconfig',
          pattern: RegExp(
            r'baseConfigurationReference = [0-9A-F]{24} /\* (\S+) \*/;'
            r'(?:[^{}]|\{[^{}]*\})*?\bname = '
            '${RegExp.escape('$config-$flavor')};',
          ),
          expected: '$config-$flavor.xcconfig',
          fix: 'Runner\'s $config-$flavor must be based on its xcconfig.',
          count: 1,
        ),
        NativeCheck(
          file: pbxproj,
          label: '$config-$flavor app icon',
          pattern: RegExp(
            r'baseConfigurationReference = [0-9A-F]{24} /\* '
            '${RegExp.escape('$config-$flavor')}'
            r'\.xcconfig \*/;\s*buildSettings = \{[^{}]*?'
            r'ASSETCATALOG_COMPILER_APPICON_NAME = "?([^";]+)"?;',
          ),
          expected: v['appIcon'] as String,
          fix:
              'dart run flutter_launcher_icons writes this; the set name '
              'must match the contract appIcon.',
          count: 1,
        ),
        for (final MapEntry(key: setting, value: expected) in {
          'APP_FLAVOR': flavor,
          'APP_ID_SUFFIX': v['idSuffix'] as String,
          'APP_DISPLAY_NAME': v['displayName'] as String,
          'DEEP_LINK_SCHEME': v['deepLinkScheme'] as String,
          'LINK_HOST': v['linkHost'] as String,
        }.entries)
          NativeCheck(
            file: 'ios/Flutter/$config-$flavor.xcconfig',
            label: '$config-$flavor.xcconfig $setting',
            pattern: RegExp(
              '^$setting[ \\t]*=[ \\t]*([^\\r\\n]*?)[ \\t]*\$',
              multiLine: true,
            ),
            expected: expected,
            fix: 'Keep the xcconfig and tool/native_contract.json in step.',
            count: 1,
          ),
        NativeCheck(
          file: 'ios/Flutter/$config-$flavor.xcconfig',
          label: '$config-$flavor.xcconfig include',
          pattern: RegExp(r'^#include "([^"]+)"', multiLine: true),
          expected: '$config.xcconfig',
          fix:
              'Include the base $config.xcconfig (Generated.xcconfig and the '
              'optional Signing.xcconfig come through it).',
          count: 1,
        ),
      ],
    for (final flavor in flavors.keys)
      NativeCheck(
        file:
            'ios/Runner.xcodeproj/xcshareddata/xcschemes/$flavor.xcscheme',
        label: '$flavor scheme configurations',
        pattern: RegExp(r'buildConfiguration = "([^"]+)"'),
        expected: [for (final c in _xcConfigs) '$c-$flavor'].join(', '),
        allowed: {for (final c in _xcConfigs) '$c-$flavor'},
        fix:
            'Flutter builds --flavor $flavor with the $flavor scheme; its '
            'five actions use only $flavor configurations.',
        count: 5,
      ),
    NativeCheck(
      file: pbxproj,
      label: 'Runner bundle identifier suffix',
      pattern: RegExp(
        r'PRODUCT_BUNDLE_IDENTIFIER = "?(?![^;]*RunnerTests)'
        r'[A-Za-z0-9.\-]+?(\$\(APP_ID_SUFFIX\))?"?;',
      ),
      expected: r'$(APP_ID_SUFFIX)',
      fix: 'Runner ids are <base id>\$(APP_ID_SUFFIX) in all nine '
          'configurations.',
      count: 9,
    ),
    NativeCheck(
      file: pbxproj,
      label: 'ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS',
      pattern: RegExp(
        'ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS = '
        '([^;]+);',
      ),
      expected: 'YES',
      fix:
          'flutter_launcher_icons 0.14 overwrites this with an icon name when '
          'a project-level configuration follows a Runner one; restore YES.',
    ),
    NativeCheck(
      file: pbxproj,
      label: 'Copy Firebase config phase',
      pattern: RegExp(r'^\t\t\t\t[0-9A-F]{24} /\* (Copy Firebase config) \*/,',
          multiLine: true),
      expected: 'Copy Firebase config',
      fix:
          'Runner\'s build phases copy ios/config/<flavor>/'
          'GoogleService-Info.plist when present (ios/config/README.md).',
      count: 1,
    ),
    NativeCheck(
      file: 'ios/Runner/Info.plist',
      label: 'iOS display name',
      pattern: RegExp(
        r'<key>CFBundleDisplayName</key>\s*<string>([^<]+)</string>',
      ),
      expected: r'$(APP_DISPLAY_NAME)',
      fix: 'The name comes from each flavor\'s xcconfig.',
    ),
    NativeCheck(
      file: 'ios/Runner/Info.plist',
      label: 'iOS URL scheme',
      pattern: RegExp(
        r'<key>CFBundleURLSchemes</key>\s*<array>\s*<string>([^<]+)</string>',
      ),
      expected: r'$(DEEP_LINK_SCHEME)',
      fix: 'The scheme comes from each flavor\'s xcconfig.',
    ),
    NativeCheck(
      file: 'ios/Runner/Info.plist',
      label: 'FlutterDeepLinkingEnabled',
      pattern: RegExp(
        r'<key>FlutterDeepLinkingEnabled</key>\s*<(true|false)/>',
      ),
      expected: 'true',
      fix: 'go_router receives links only through Flutter deep linking.',
    ),
    NativeCheck(
      file: 'ios/Runner/Runner.entitlements',
      label: 'iOS Universal Links host',
      pattern: RegExp('<string>applinks:([^<]+)</string>'),
      expected: r'$(LINK_HOST)',
      fix:
          'Universal Links are opt-in (docs/deep-links.md); one file serves '
          'every flavor through \$(LINK_HOST).',
      optional: true,
    ),
```

At the top of `nativeChecks`, after `const manifest = ...;`, add:

```dart
  const pbxproj = 'ios/Runner.xcodeproj/project.pbxproj';
  final configNames = {
    for (final config in _xcConfigs)
      for (final flavor in flavors.keys) '$config-$flavor',
  };
```

Leave the existing `IPHONEOS_DEPLOYMENT_TARGET` and `SWIFT_VERSION` checks as they are.

Add these helpers next to `_flavors`:

```dart
/// Xcode's three base configurations; each flavor gets one of each.
const _xcConfigs = ['Debug', 'Release', 'Profile'];

/// The `name` of an XCBuildConfiguration block whose name matches
/// [namePattern], as group 1. The body may hold one level of `{...}`
/// (buildSettings) and cannot cross into the next block.
RegExp _xcBuildConfigurationName(String namePattern) => RegExp(
  r'isa = XCBuildConfiguration;(?:[^{}]|\{[^{}]*\})*?\bname = '
  '($namePattern);',
);
```

Update the header comment: replace the `ios/Runner/Info.plist` and `ios/Runner/Runner.entitlements` lines with:

```
//   * ios/Runner.xcodeproj/project.pbxproj              — nine flavor
//                                                         configurations, base
//                                                         xcconfigs, app icons,
//                                                         bundle id suffix,
//                                                         Firebase copy phase
//   * ios/Flutter/<Config>-<flavor>.xcconfig            — per-flavor values
//   * ios/Runner.xcodeproj/xcshareddata/xcschemes/      — one scheme per flavor
//   * flutter_launcher_icons-<flavor>.yaml + generated  — per-flavor icons
//   * ios/Runner/Info.plist                             — display name and URL
//                                                         scheme variables,
//                                                         Flutter deep linking
//   * ios/Runner/Runner.entitlements (optional)         — applinks:$(LINK_HOST)
```

- [ ] **Step 3: Run the tests to verify they fail**

Run: `flutter test test/tool/native_config_test.dart`
Expected: FAIL. `'the repository matches the contract'` reports missing xcconfig and scheme files and failing configuration names.

- [ ] **Step 4: Convert the iOS project (throwaway script, not committed)**

Save as `flavorize_ios.py` in your scratchpad directory:

```python
"""Throwaway: convert ios/ to dev, staging and prod flavors. Run once from
the repository root: python -I flavorize_ios.py"""
import hashlib
import pathlib
import re
import shutil

ROOT = pathlib.Path.cwd()
PBX = ROOT / 'ios/Runner.xcodeproj/project.pbxproj'
SCHEMES = ROOT / 'ios/Runner.xcodeproj/xcshareddata/xcschemes'
FLAVORS = {
    'dev': dict(suffix='.dev', name='Bedrock Dev', icon='AppIcon-dev',
                scheme='bedrockdev', host='dev.links.example.com'),
    'staging': dict(suffix='.stg', name='Bedrock Stg', icon='AppIcon-staging',
                    scheme='bedrockstg', host='stg.links.example.com'),
    'prod': dict(suffix='', name='Flutter Bedrock', icon='AppIcon-prod',
                 scheme='bedrock', host='links.example.com'),
}
CONFIGS = ['Debug', 'Release', 'Profile']


def new_id(prefix, seed):
    """24 hex digits; the prefix fixes the sort order Xcode keeps."""
    return prefix + hashlib.sha1(seed.encode()).hexdigest()[:23].upper()


# 1. Nine xcconfig files.
for f, v in FLAVORS.items():
    for c in CONFIGS:
        suffix = f' {v["suffix"]}' if v['suffix'] else ''
        (ROOT / f'ios/Flutter/{c}-{f}.xcconfig').write_text(
            f'// The {f} flavor, {c} builds. tool/native_contract.json pins\n'
            '// these values and tool/check_native_config.dart enforces them\n'
            '// (docs/deployment.md#flavors).\n'
            f'#include "{c}.xcconfig"\n'
            '\n'
            f'APP_FLAVOR = {f}\n'
            f'APP_ID_SUFFIX ={suffix}\n'
            f'APP_DISPLAY_NAME = {v["name"]}\n'
            f'DEEP_LINK_SCHEME = {v["scheme"]}\n'
            f'LINK_HOST = {v["host"]}\n',
            encoding='utf-8')

text = PBX.read_text(encoding='utf-8')

# 2. File references for the xcconfig files, in the Flutter group.
xcref = {}
refs, children = [], []
for f in FLAVORS:
    for c in CONFIGS:
        name = f'{c}-{f}.xcconfig'
        ref = new_id('4', 'fileref ' + name)
        xcref[(c, f)] = ref
        refs.append(
            f'\t\t{ref} /* {name} */ = {{isa = PBXFileReference; '
            f'lastKnownFileType = text.xcconfig; name = {name}; '
            f'path = Flutter/{name}; sourceTree = "<group>"; }};\n')
        children.append(f'\t\t\t\t{ref} /* {name} */,\n')
text = text.replace('/* End PBXFileReference section */',
                    ''.join(refs) + '/* End PBXFileReference section */', 1)
anchor = '\t\t\t\t9740EEB31CF90195004384FC /* Generated.xcconfig */,\n'
assert anchor in text
text = text.replace(anchor, anchor + ''.join(children), 1)

# 3. Each XCBuildConfiguration becomes three, one per flavor.
block_re = re.compile(
    r'\t\t([0-9A-F]{24}) /\* (Debug|Release|Profile) \*/ = \{\n'
    r'\t\t\tisa = XCBuildConfiguration;\n.*?\n\t\t\tname = \2;\n\t\t\};\n',
    re.S)
blocks = list(block_re.finditer(text))
assert len(blocks) == 9, len(blocks)
id_map, new_blocks = {}, []
for m in blocks:
    old, config, body = m.group(1), m.group(2), m.group(0)
    if 'baseConfigurationReference' in body:
        prefix = '3'  # Runner target
    elif 'BUNDLE_LOADER' in body:
        prefix = '2'  # RunnerTests target
    else:
        prefix = '1'  # project level: must sort first (spec amendment 2)
    id_map[old] = {}
    for f, v in FLAVORS.items():
        nid = new_id(prefix, f'config {old} {f}')
        id_map[old][f] = nid
        b = body.replace(f'{old} /* {config} */', f'{nid} /* {config}-{f} */', 1)
        b = b.replace(f'\t\t\tname = {config};\n', f'\t\t\tname = {config}-{f};\n')
        b = re.sub(
            r'baseConfigurationReference = [0-9A-F]{24} /\* \w+\.xcconfig \*/;',
            f'baseConfigurationReference = {xcref[(config, f)]} '
            f'/* {config}-{f}.xcconfig */;', b)
        b = b.replace(
            'PRODUCT_BUNDLE_IDENTIFIER = com.example.flutterbedrock;',
            'PRODUCT_BUNDLE_IDENTIFIER = "com.example.flutterbedrock$(APP_ID_SUFFIX)";')
        b = b.replace('ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;',
                      f'ASSETCATALOG_COMPILER_APPICON_NAME = {v["icon"]};')
        new_blocks.append((nid, b))
for m in reversed(blocks):
    text = text[:m.start()] + text[m.end():]
new_blocks.sort()
text = text.replace(
    '/* End XCBuildConfiguration section */',
    ''.join(b for _, b in new_blocks) + '/* End XCBuildConfiguration section */',
    1)

# 4. Configuration lists name the new blocks; Release-prod is the default.
for old, per in id_map.items():
    line = re.compile(r'\t\t\t\t' + old + r' /\* (Debug|Release|Profile) \*/,\n')
    m = line.search(text)
    assert m, old
    config = m.group(1)
    text = (text[:m.start()]
            + ''.join(f'\t\t\t\t{per[f]} /* {config}-{f} */,\n' for f in FLAVORS)
            + text[m.end():])
text = text.replace('defaultConfigurationName = Release;',
                    'defaultConfigurationName = Release-prod;')

# 5. The "Copy Firebase config" build phase, after Resources.
script = (
    'src="${PROJECT_DIR}/config/${APP_FLAVOR}/GoogleService-Info.plist"\n'
    'if [ -f "$src" ]; then\n'
    '  cp "$src" "${BUILT_PRODUCTS_DIR}/${PRODUCT_NAME}.app/GoogleService-Info.plist"\n'
    'else\n'
    '  echo "note: no GoogleService-Info.plist for ${APP_FLAVOR}; push stays off for this build."\n'
    'fi\n')
escaped = script.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n')
phase_id = new_id('5', 'phase copy firebase config')
phase = (
    f'\t\t{phase_id} /* Copy Firebase config */ = {{\n'
    '\t\t\tisa = PBXShellScriptBuildPhase;\n'
    '\t\t\talwaysOutOfDate = 1;\n'
    '\t\t\tbuildActionMask = 2147483647;\n'
    '\t\t\tfiles = (\n\t\t\t);\n'
    '\t\t\tinputPaths = (\n\t\t\t);\n'
    '\t\t\tname = "Copy Firebase config";\n'
    '\t\t\toutputPaths = (\n\t\t\t);\n'
    '\t\t\trunOnlyForDeploymentPostprocessing = 0;\n'
    '\t\t\tshellPath = /bin/sh;\n'
    f'\t\t\tshellScript = "{escaped}";\n'
    '\t\t};\n')
text = text.replace('/* End PBXShellScriptBuildPhase section */',
                    phase + '/* End PBXShellScriptBuildPhase section */', 1)
resources = '\t\t\t\t97C146EC1CF9000F007C117D /* Resources */,\n'
assert resources in text
text = text.replace(
    resources, resources + f'\t\t\t\t{phase_id} /* Copy Firebase config */,\n', 1)

# 6. Sanity before writing.
assert text.count('{') == text.count('}')
assert not re.search(r'\bname = (?:Debug|Release|Profile);', text)
assert 'APPICON_NAME = AppIcon;' not in text
PBX.write_text(text, encoding='utf-8')

# 7. One shared scheme per flavor; only dev keeps the RunnerTests testable.
runner = (SCHEMES / 'Runner.xcscheme').read_text(encoding='utf-8')
for f in FLAVORS:
    s = runner
    for c in CONFIGS:
        s = s.replace(f'buildConfiguration = "{c}"', f'buildConfiguration = "{c}-{f}"')
    if f != 'dev':
        s = re.sub(r'<Testables>.*?</Testables>',
                   '<Testables>\n      </Testables>', s, flags=re.S)
    (SCHEMES / f'{f}.xcscheme').write_text(s, encoding='utf-8')
(SCHEMES / 'Runner.xcscheme').unlink()

# 8. Info.plist reads the flavor's values.
plist = ROOT / 'ios/Runner/Info.plist'
p = plist.read_text(encoding='utf-8')
p, n1 = re.subn(r'(<key>CFBundleDisplayName</key>\s*<string>)Flutter Bedrock(</string>)',
                r'\g<1>$(APP_DISPLAY_NAME)\g<2>', p)
p, n2 = re.subn(r'(<key>CFBundleURLSchemes</key>\s*<array>\s*<string>)bedrock(</string>)',
                r'\g<1>$(DEEP_LINK_SCHEME)\g<2>', p)
assert (n1, n2) == (1, 1), (n1, n2)
plist.write_text(p, encoding='utf-8')

# 9. The unflavored icon set is unused now.
shutil.rmtree(ROOT / 'ios/Runner/Assets.xcassets/AppIcon.appiconset')
print('flavorized ios/')
```

Run from the repo root: `python -I "$SCRATCH/flavorize_ios.py"`
Expected: `flavorized ios/`, no assertion error.

- [ ] **Step 5: Create the Firebase slots**

```bash
mkdir -p ios/config/dev ios/config/staging ios/config/prod
touch ios/config/dev/.gitkeep ios/config/staging/.gitkeep ios/config/prod/.gitkeep
```

Create `ios/config/README.md`:

```markdown
# Per-flavor Firebase config (iOS)

Push is opt-in. To turn it on for a flavor, put that flavor's
`GoogleService-Info.plist` (Firebase console → project settings → the iOS app
whose bundle id matches the flavor) in its folder:

| Flavor | File | Bundle id |
| --- | --- | --- |
| dev | `ios/config/dev/GoogleService-Info.plist` | `<base id>.dev` |
| staging | `ios/config/staging/GoogleService-Info.plist` | `<base id>.stg` |
| prod | `ios/config/prod/GoogleService-Info.plist` | `<base id>` |

The Runner build phase "Copy Firebase config" copies the file for the flavor
being built into the app, and prints a note and does nothing when it is
absent. `.gitignore` ignores `GoogleService-Info.plist` by default; remove
that line if your team commits these files (they are app-specific, not
secret). Android's equivalent is `android/app/src/<flavor>/google-services.json`.
See docs/deployment.md#flavors.
```

- [ ] **Step 6: Run the tests and the checker**

Run: `flutter test test/tool/native_config_test.dart`
Expected: all pass.
Run: `dart run tool/check_native_config.dart`
Expected: OK.

- [ ] **Step 7: Review the project diff**

Run: `git diff --stat ios/` and `git diff ios/Runner.xcodeproj/project.pbxproj | head -150`
Expected: 27 XCBuildConfiguration blocks (9 per list), the nine xcconfig file references, the Firebase phase; the configuration lists name `Debug-dev` … `Profile-prod`; Runner blocks have `"com.example.flutterbedrock$(APP_ID_SUFFIX)"`; RunnerTests blocks keep `com.example.flutterbedrock.RunnerTests`.

Then re-run the icon generator to prove it no longer corrupts the project:
Run: `dart run flutter_launcher_icons` then `dart run tool/check_native_config.dart`
Expected: OK, and `git diff --stat ios/Runner.xcodeproj/project.pbxproj` shows no change from the icon run beyond line endings (if `git diff` shows only whitespace, `git checkout -- ios/Runner.xcodeproj/project.pbxproj` is not needed because the content is equal after normalization; confirm with `git diff --ignore-cr-at-eol --stat`).

- [ ] **Step 8: Commit**

```bash
git add ios tool/check_native_config.dart test/tool/native_config_test.dart
git commit -m "feat(ios): dev, staging and prod schemes and build configurations

Nine <Config>-<flavor> configurations based on small xcconfig files set
the bundle id suffix, display name, icon and deep-link values; one
shared scheme per flavor; a Copy Firebase config phase copies
ios/config/<flavor>/GoogleService-Info.plist when present.
check_native_config enforces all of it. Not built locally (no macOS).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: `setup_project` renames every flavor

**Files:**
- Modify: `tool/setup_project.dart`
- Test: `test/tool/setup_project_test.dart`

**Interfaces:**
- Consumes: contract `flavors.<flavor>.displayName`/`deepLinkScheme` (Task 2), Gradle `create("<flavor>")` blocks (Task 2), xcconfig `APP_DISPLAY_NAME`/`DEEP_LINK_SCHEME` lines (Task 5).
- Produces: `Map<String, ({String displayName, String scheme})> flavorIdentity({required String displayName, required String scheme})` (public, tested).

- [ ] **Step 1: Write the failing tests**

In `test/tool/setup_project_test.dart`, delete the tests `'rename rewrites the deep-link scheme everywhere it is pinned'` and `'a second rename keeps \`_\` out of a scheme that matched the package'`, and add:

```dart
  test('flavorIdentity derives each flavor from the app name', () {
    expect(flavorIdentity(displayName: 'My Shop', scheme: 'myshop'), {
      'dev': (displayName: 'My Shop Dev', scheme: 'myshopdev'),
      'staging': (displayName: 'My Shop Stg', scheme: 'myshopstg'),
      'prod': (displayName: 'My Shop', scheme: 'myshop'),
    });
  });

  test('rename rewrites every flavor name and scheme', () {
    final root = Directory.systemTemp.createTempSync('bedrock-flavor-test-');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/pubspec.yaml').writeAsStringSync('name: fixture_app\n');
    File('${root.path}/tool/native_contract.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert({
          'flavors': {
            'dev': {'displayName': 'Bedrock Dev', 'deepLinkScheme': 'bedrockdev'},
            'staging': {'displayName': 'Bedrock Stg', 'deepLinkScheme': 'bedrockstg'},
            'prod': {'displayName': 'Flutter Bedrock', 'deepLinkScheme': 'bedrock'},
          },
        })}\n',
      );
    File('${root.path}/android/app/build.gradle.kts')
      ..createSync(recursive: true)
      ..writeAsStringSync('''
productFlavors {
    create("dev") {
        applicationIdSuffix = ".dev"
        resValue("string", "app_name", "Bedrock Dev")
        manifestPlaceholders["deepLinkScheme"] = "bedrockdev"
    }
    create("staging") {
        resValue("string", "app_name", "Bedrock Stg")
        manifestPlaceholders["deepLinkScheme"] = "bedrockstg"
    }
    create("prod") {
        resValue("string", "app_name", "Flutter Bedrock")
        manifestPlaceholders["deepLinkScheme"] = "bedrock"
    }
}
''');
    File('${root.path}/ios/Flutter/Release-staging.xcconfig')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '#include "Release.xcconfig"\n'
        'APP_DISPLAY_NAME = Bedrock Stg\n'
        'DEEP_LINK_SCHEME = bedrockstg\n',
      );
    final edits = {
      for (final edit in planProjectRename(
        root,
        name: 'my_shop',
        displayName: 'My Shop',
        androidId: 'com.example.myshop',
        iosId: 'com.example.myshop',
      ))
        edit.path: edit.content,
    };
    final gradle = edits['android/app/build.gradle.kts']!;
    expect(gradle, contains('"app_name", "My Shop Dev"'));
    expect(gradle, contains('["deepLinkScheme"] = "myshopdev"'));
    expect(gradle, contains('"app_name", "My Shop Stg"'));
    expect(gradle, contains('["deepLinkScheme"] = "myshopstg"'));
    expect(gradle, contains('"app_name", "My Shop"'));
    expect(gradle, contains('["deepLinkScheme"] = "myshop"'));
    final xcconfig = edits['ios/Flutter/Release-staging.xcconfig']!;
    expect(xcconfig, contains('APP_DISPLAY_NAME = My Shop Stg'));
    expect(xcconfig, contains('DEEP_LINK_SCHEME = myshopstg'));
    final contract =
        jsonDecode(edits['tool/native_contract.json']!) as Map<String, dynamic>;
    final flavors = contract['flavors'] as Map<String, dynamic>;
    expect((flavors['dev'] as Map)['displayName'], 'My Shop Dev');
    expect((flavors['staging'] as Map)['deepLinkScheme'], 'myshopstg');
    expect((flavors['prod'] as Map)['deepLinkScheme'], 'myshop');
  });

  test('a display name that cannot be written into native files is refused',
      () {
    final root = Directory.systemTemp.createTempSync('bedrock-name-test-');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/pubspec.yaml').writeAsStringSync('name: fixture_app\n');
    for (final bad in ['My "Shop"', r'Shop $x', 'Bob\'s']) {
      expect(
        () => planProjectRename(
          root,
          name: 'my_shop',
          displayName: bad,
          androidId: 'com.example.myshop',
          iosId: 'com.example.myshop',
        ),
        throwsFormatException,
        reason: bad,
      );
    }
    expect(
      planProjectRename(
        root,
        name: 'my_shop',
        displayName: '我的商店 2.0',
        androidId: 'com.example.myshop',
        iosId: 'com.example.myshop',
      ),
      isA<List<ProjectEdit>>(),
    );
  });
```

Add `import 'dart:convert';` at the top of the test file.

- [ ] **Step 2: Run the tests to verify they fail**

Run: `flutter test test/tool/setup_project_test.dart`
Expected: compile error, `flavorIdentity` is not defined.

- [ ] **Step 3: Implement**

In `tool/setup_project.dart`:

1. Add above `planProjectRename`:

```dart
/// The display name and deep-link scheme of each flavor after a rename to
/// [displayName] with the base [scheme].
Map<String, ({String displayName, String scheme})> flavorIdentity({
  required String displayName,
  required String scheme,
}) => {
  'dev': (displayName: '$displayName Dev', scheme: '${scheme}dev'),
  'staging': (displayName: '$displayName Stg', scheme: '${scheme}stg'),
  'prod': (displayName: displayName, scheme: scheme),
};

/// [text] with [flavor]'s Gradle block set to [identity].
String _rewriteGradleFlavor(
  String text,
  String flavor,
  ({String displayName, String scheme}) identity,
) => text.replaceFirstMapped(
  RegExp('(create\\("${RegExp.escape(flavor)}"\\)\\s*\\{)([^}]*)(\\})'),
  (block) {
    final body = block[2]!
        .replaceFirstMapped(
          RegExp(r'(resValue\("string",\s*"app_name",\s*")[^"]*(")'),
          (m) => '${m[1]}${identity.displayName}${m[2]}',
        )
        .replaceFirstMapped(
          RegExp(r'(manifestPlaceholders\["deepLinkScheme"\]\s*=\s*")[^"]*(")'),
          (m) => '${m[1]}${identity.scheme}${m[2]}',
        );
    return '${block[1]}$body${block[3]}';
  },
);

/// [text] (one flavor's xcconfig) with its name and scheme set to [identity].
String _rewriteXcconfig(
  String text,
  ({String displayName, String scheme}) identity,
) => text
    .replaceFirst(
      RegExp(r'^APP_DISPLAY_NAME[ \t]*=[^\r\n]*', multiLine: true),
      'APP_DISPLAY_NAME = ${identity.displayName}',
    )
    .replaceFirst(
      RegExp(r'^DEEP_LINK_SCHEME[ \t]*=[^\r\n]*', multiLine: true),
      'DEEP_LINK_SCHEME = ${identity.scheme}',
    );
```

2. Replace the display-name validation `if (displayName.trim().isEmpty || displayName.contains(RegExp(r'[\r\n]'))) { ... }` with:

```dart
  // The name is written unescaped into Gradle resValue, the xcconfig files
  // and native_contract.json, so it is limited to letters and digits (any
  // script), spaces, `.` and `-`.
  if (!RegExp(
    r'^[\p{L}\p{N}][\p{L}\p{N} .\-]*$',
    unicode: true,
  ).hasMatch(displayName)) {
    throw const FormatException(
      'Display name may use letters, digits, spaces, "." and "-", and must '
      'start with a letter or digit.',
    );
  }
```

3. Replace the block that reads `oldScheme` from `contract['deepLinks']` (from `final contractFile = ...` through `final newScheme = name.replaceAll('_', '');`) with:

```dart
  final newScheme = newSchemeOf(name);
  final identities = flavorIdentity(
    displayName: displayName,
    scheme: newScheme,
  );
  final xcconfigFlavor = RegExp(
    r'^ios/Flutter/(?:Debug|Release|Profile)-(\w+)\.xcconfig$',
  );
```

4. In the file filter, add `relative.endsWith('.xcconfig') ||` after `relative.endsWith('.pbxproj') ||`.
5. Delete the `if (relative == 'ios/Runner/Info.plist' && oldScheme != null ...)` block and the `if (oldScheme != null && oldScheme != newScheme) { ... }` block (Info.plist and the manifest now use variables).
6. Before `String? destination;`, add:

```dart
      if (relative == 'android/app/build.gradle.kts') {
        for (final MapEntry(key: flavor, value: identity)
            in identities.entries) {
          after = _rewriteGradleFlavor(after, flavor, identity);
        }
      }
      final xcFlavor = xcconfigFlavor.firstMatch(relative)?.group(1);
      if (xcFlavor != null && identities[xcFlavor] != null) {
        after = _rewriteXcconfig(after, identities[xcFlavor]!);
      }
      if (relative == 'tool/native_contract.json') {
        final contract = jsonDecode(after) as Map<String, dynamic>;
        final flavors = contract['flavors'];
        if (flavors is Map<String, dynamic>) {
          for (final MapEntry(key: flavor, value: identity)
              in identities.entries) {
            final entry = flavors[flavor];
            if (entry is Map<String, dynamic>) {
              entry['displayName'] = identity.displayName;
              entry['deepLinkScheme'] = identity.scheme;
            }
          }
          after = '${const JsonEncoder.withIndent('  ').convert(contract)}\n';
        }
      }
```

7. In `main`, replace the deep-link message (`'Deep links now use the scheme ...'`) with:

```dart
  stdout.writeln(
    'Deep links now use the schemes ${newSchemeOf(value('name'))}dev://, '
    '${newSchemeOf(value('name'))}stg:// and ${newSchemeOf(value('name'))}://; '
    'set each flavor\'s linkHost in tool/native_contract.json, '
    'android/app/build.gradle.kts and ios/Flutter/*-<flavor>.xcconfig '
    '(docs/deep-links.md).',
  );
```

and add at the bottom of the file:

```dart
/// The base deep-link scheme for a package [name]. URL schemes allow
/// letters, digits, `+`, `-` and `.`, not `_`.
String newSchemeOf(String name) => name.replaceAll('_', '');
```

In the `'Renamed. ...'` message replace `replace launcher icons` with `replace assets/logo/app-logo*.png and run dart run flutter_launcher_icons`.

- [ ] **Step 4: Run the tests to verify they pass**

Run: `flutter test test/tool/setup_project_test.dart`
Expected: all pass.

- [ ] **Step 5: Prove a renamed copy still passes the native check**

```bash
git worktree add "$SCRATCH/rename-check" HEAD
cp tool/setup_project.dart "$SCRATCH/rename-check/tool/setup_project.dart"
cd "$SCRATCH/rename-check"
dart run tool/setup_project.dart --name my_shop --display-name "My Shop" --android-id com.acme.myshop --ios-id com.acme.myshop --apply
dart run tool/check_native_config.dart
cd -
git worktree remove --force "$SCRATCH/rename-check"
```

Expected: `check_native_config: OK`. (The copy step carries this task's uncommitted `setup_project.dart` into the worktree.)

- [ ] **Step 6: Commit**

```bash
git add tool/setup_project.dart test/tool/setup_project_test.dart
git commit -m "feat(tool): setup_project renames every flavor's name and scheme

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: CI, release and release readiness use `--flavor`

**Files:**
- Modify: `.github/workflows/ci.yml` (lines 261-310, 337-353, 437)
- Modify: `.github/workflows/release.yml` (lines 171-174, 186, 228-229, 316)
- Modify: `tool/check_release_readiness.dart` (two `_Requirement` paths)

**Interfaces:**
- Consumes: Gradle flavors (Task 2), iOS schemes (Task 5). Flutter's flavored output paths: `build/app/outputs/flutter-apk/app-<flavor>-<debug|release>.apk`, `build/app/outputs/bundle/prodRelease/app-prod-release.aab`.

- [ ] **Step 1: Android job in `ci.yml`**

Replace the steps from `# Flavors are Dart entrypoints, never Gradle product flavors — there is` through the `Upload component catalog APK` step (inclusive) with:

```yaml
      # Native flavors (docs/deployment.md#flavors): every build names its
      # --flavor. PRs build what QA installs side by side; main builds prod.
      - name: Build dev debug APK
        if: github.event_name == 'pull_request'
        run: flutter build apk --debug --flavor dev

      - name: Build staging release APK
        if: github.event_name == 'pull_request'
        run: flutter build apk --release --flavor staging

      - name: Build prod release AAB + APK
        if: github.event_name != 'pull_request'
        run: |
          flutter build appbundle --release --flavor prod
          flutter build apk --release --flavor prod

      # always(): the credentials must go even when a build step failed.
      - name: Remove signing material
        if: always()
        run: rm -f android/key.properties android/app/upload-keystore.jks

      - name: Upload dev debug APK
        if: github.event_name == 'pull_request'
        uses: actions/upload-artifact@330a01c490aca151604b8cf639adc76d48f6c5d4 # v5
        with:
          name: android-dev-debug-apk
          path: build/app/outputs/flutter-apk/app-dev-debug.apk
          if-no-files-found: error
          retention-days: 7

      - name: Upload staging APK
        if: github.event_name == 'pull_request'
        uses: actions/upload-artifact@330a01c490aca151604b8cf639adc76d48f6c5d4 # v5
        with:
          name: android-staging-apk-${{ steps.signing.outputs.signed == 'true' && 'signed' || 'debug-signed' }}
          path: build/app/outputs/flutter-apk/app-staging-release.apk
          if-no-files-found: error
          retention-days: 7

      - name: Upload release artifacts
        if: github.event_name != 'pull_request'
        uses: actions/upload-artifact@330a01c490aca151604b8cf639adc76d48f6c5d4 # v5
        with:
          # The name carries the warning: an unsigned build is labelled so it
          # cannot be mistaken for a publishable one once downloaded.
          name: android-release-${{ steps.signing.outputs.signed == 'true' && 'signed' || 'debug-signed-UNRELEASABLE' }}
          path: |
            build/app/outputs/bundle/prodRelease/app-prod-release.aab
            build/app/outputs/flutter-apk/app-prod-release.apk
          if-no-files-found: error
          retention-days: 14

      # The catalog rides on the dev flavor (it replaces the dev install).
      - name: Build native component catalog
        run: flutter build apk --debug --flavor dev -t lib/main_catalog.dart

      - name: Upload component catalog APK
        uses: actions/upload-artifact@330a01c490aca151604b8cf639adc76d48f6c5d4 # v5
        with:
          name: android-component-catalog-debug-apk
          path: build/app/outputs/flutter-apk/app-dev-debug.apk
          if-no-files-found: error
          retention-days: 7
```

Check first that the step `Remove signing material` you are replacing is the one between the builds and the uploads (it is, at line ~274); there must be exactly one such step in the Android job after this edit.

- [ ] **Step 2: iOS job in `ci.yml`**

- `run: flutter build ios --release --no-codesign -t lib/main_prod.dart` → `run: flutter build ios --release --no-codesign --flavor prod`
- Replace the comment `# Runner.xcscheme is shared and its TestAction includes RunnerTests, so` / `# this runs the native test target — a second, independent check that the` / `# Xcode project itself is coherent.` with:

```yaml
      # The shared dev scheme's TestAction includes RunnerTests, so this runs
      # the native test target on a Debug flavor configuration — with the prod
      # Release build above, one Debug and one Release configuration compile.
```

- `-scheme Runner \` → `-scheme dev \`, and `-configuration Debug \` → `-configuration Debug-dev \`.
- Line 437: `flutter build ipa --release -t lib/main_prod.dart \` → `flutter build ipa --release --flavor prod \`.

- [ ] **Step 3: `release.yml`**

- Lines 171 and 173: `-t lib/main_prod.dart` → `--flavor prod`.
- Line 186: `AAB=build/app/outputs/bundle/release/app-release.aab` → `AAB=build/app/outputs/bundle/prodRelease/app-prod-release.aab`.
- Lines 228-229: the two paths → `build/app/outputs/bundle/prodRelease/app-prod-release.aab` and `build/app/outputs/flutter-apk/app-prod-release.apk`.
- Line 316: `flutter build ipa --release -t lib/main_prod.dart \` → `flutter build ipa --release --flavor prod \`.
- Line 365 comment: `artifacts/bundle/release/*.aab` → `artifacts/bundle/prodRelease/*.aab`.

- [ ] **Step 4: Release readiness**

In `tool/check_release_readiness.dart`:
- `path: 'android/app/google-services.json',` → `path: 'android/app/src/prod/google-services.json',`
- `path: 'ios/Runner/GoogleService-Info.plist',` → `path: 'ios/config/prod/GoogleService-Info.plist',`
- In both of those requirements, `howToProvide: 'Download it from the Firebase console (git-ignored).',` → `howToProvide: 'Download the prod app\'s file from the Firebase console (git-ignored; docs/deployment.md#flavors).',`

- [ ] **Step 5: Verify**

Run: `git grep -n "main_dev\|main_staging\|main_prod\|-scheme Runner\|app-release\.\|app-debug\.apk\|bundle/release" -- .github tool`
Expected: no output.
Run: `dart run tool/check_release_readiness.dart`
Expected: exits 0 (report-only without `--strict`) and names `android/app/src/prod/google-services.json` and `ios/config/prod/GoogleService-Info.plist`.
Run: `flutter build appbundle --release --flavor prod && ls build/app/outputs/bundle/prodRelease/app-prod-release.aab`
Expected: the file exists (debug-signed locally, with the Gradle warning).
Run: `python -I -c "import yaml,sys; [yaml.safe_load(open(f)) for f in sys.argv[1:]]; print('yaml ok')" .github/workflows/ci.yml .github/workflows/release.yml`
Expected: `yaml ok`. If PyYAML is not installed, skip this check and rely on CI to parse the workflows.

- [ ] **Step 6: Commit**

```bash
git add .github/workflows/ci.yml .github/workflows/release.yml tool/check_release_readiness.dart
git commit -m "ci: build with --flavor and upload the staging APK on PRs

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: Docs and changelog

**Files:**
- Modify: `docs/deployment.md`, `docs/deep-links.md`, `docs/ci-cd.md`, `README.md`, `docs/component-catalog.md`, `docs/customization.md`, `docs/starting-a-project.md`, `CHANGELOG.md`

- [ ] **Step 1: `docs/deployment.md` "Flavors"**

Replace everything from `## Flavors` up to (not including) `## Application identity` with:

````markdown
## Flavors

The app has three flavors, `dev`, `staging` and `prod`. Each is a native
flavor (Android `productFlavors`, an iOS scheme per flavor), so all three
install side by side with their own id, name, icon and deep links. The
native `--flavor` is the only input: [`lib/main.dart`](../lib/main.dart)
maps Flutter's `appFlavor` to the `Flavor` enum
([`lib/core/config/flavor.dart`](../lib/core/config/flavor.dart)) and refuses
a missing or unknown name rather than guessing.

| Purpose | Command |
| --- | --- |
| Run dev | `flutter run` (pubspec `default-flavor: dev`) or `flutter run --flavor dev` |
| Run staging | `flutter run --flavor staging` |
| Run prod | `flutter run --flavor prod --release` |
| Component catalog | `flutter run --flavor dev -t lib/main_catalog.dart` (replaces the dev install) |
| Integration flows | `flutter test integration_test --flavor dev` |

| Flavor | Android id / iOS bundle id | Name | Icon | Deep links |
| --- | --- | --- | --- | --- |
| dev | `com.example.flutterbedrock.dev` | Bedrock Dev | DEV ribbon | `bedrockdev://`, `dev.links.example.com` |
| staging | `com.example.flutterbedrock.stg` | Bedrock Stg | STG ribbon | `bedrockstg://`, `stg.links.example.com` |
| prod | `com.example.flutterbedrock` | Flutter Bedrock | plain logo | `bedrock://`, `links.example.com` |

Where the values live (`dart run tool/check_native_config.dart` fails, in CI
too, if any of them drifts from [`tool/native_contract.json`](../tool/native_contract.json)):

- **Android:** the `productFlavors` block in
  [`android/app/build.gradle.kts`](../android/app/build.gradle.kts)
  (`applicationIdSuffix`, `resValue` `app_name`, `manifestPlaceholders`). The
  manifest uses `@string/app_name`, `${deepLinkScheme}` and `${linkHost}`.
- **iOS:** nine build configurations, `<Debug|Release|Profile>-<flavor>`, each
  based on `ios/Flutter/<Config>-<flavor>.xcconfig` (`APP_FLAVOR`,
  `APP_ID_SUFFIX`, `APP_DISPLAY_NAME`, `DEEP_LINK_SCHEME`, `LINK_HOST`), and
  one shared scheme per flavor. `Info.plist` reads `$(APP_DISPLAY_NAME)` and
  `$(DEEP_LINK_SCHEME)`. The icon set name is set per configuration in
  `project.pbxproj`, because `flutter_launcher_icons` writes it there.

### Icons

`flutter_launcher_icons-dev.yaml`, `-staging.yaml` and `-prod.yaml` each name
a source image. `dart run flutter_launcher_icons` regenerates every flavor:
Android icons in `android/app/src/<flavor>/res`, iOS sets `AppIcon-<flavor>`.
The dev and staging images carry a corner ribbon; their `-foreground`
variants hold it inside the Android adaptive-icon safe zone. To brand the app,
replace `assets/logo/app-logo.png` and the four ribbon images, then run the
command. `flutter_launcher_icons` 0.14 can also rewrite a project-level Xcode
setting; `check_native_config` catches that
(`ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS` must stay `YES`).

### Firebase per flavor

Each flavor is its own Firebase app (its own id). Push stays opt-in:

- Android: `android/app/src/<flavor>/google-services.json`, picked up by the
  google-services plugin once you apply it (see "Push" below).
- iOS: `ios/config/<flavor>/GoogleService-Info.plist`. The Runner build phase
  "Copy Firebase config" copies the built flavor's file into the app and does
  nothing when it is absent ([`ios/config/README.md`](../ios/config/README.md)).

### Adding a fourth flavor

1. Add it to `flavors` in `tool/native_contract.json`.
2. Add a `create("<name>")` block to `productFlavors`.
3. Add three xcconfig files, three configurations to the project and to each
   target (in Xcode: Project → Info → Configurations, duplicate and rename),
   and a shared scheme named after the flavor.
4. Add `flutter_launcher_icons-<name>.yaml` and run `dart run flutter_launcher_icons`.
5. Add the value to the `Flavor` enum and its `envFileName`, plus an
   `.env.<name>` asset.
6. Run `dart run tool/check_native_config.dart`.

### What a flavor selects at runtime

`bootstrap(flavor)` ([`lib/bootstrap.dart`](../lib/bootstrap.dart)) then:

1. `Env.load(flavor)` — loads `flavor.envFileName` via `flutter_dotenv` and
   parses it into a typed `Env` singleton.
2. `configureDependencies(env)` — builds the GetIt graph
   ([`lib/core/di/injector.dart`](../lib/core/di/injector.dart)).
3. Installs global Flutter/platform error handlers, restores the session, and
   calls `runApp`.

`Env` ([`lib/core/config/env.dart`](../lib/core/config/env.dart)) exposes
`apiBaseUrl`, `connectTimeout`, `receiveTimeout`, `enableLogging` — read
through `Env.instance` after `load()` has run, never by touching `dotenv`
directly.

````

- [ ] **Step 2: The rest of `docs/deployment.md`**

Replace the "Application identity" table and the paragraph under it with:

```markdown
| | Value | Where |
| --- | --- | --- |
| Base application / bundle id | `com.example.flutterbedrock` | `android/app/build.gradle.kts` `defaultConfig.applicationId`; `PRODUCT_BUNDLE_IDENTIFIER` in `ios/Runner.xcodeproj` (`com.example.flutterbedrock$(APP_ID_SUFFIX)`) |
| Per-flavor suffix, name, links | see [Flavors](#flavors) | `productFlavors`, `ios/Flutter/<Config>-<flavor>.xcconfig`, `tool/native_contract.json` |
| Android package/namespace | `com.example.flutterbedrock` | `android/app/build.gradle.kts` `namespace`, and the Kotlin source path under `android/app/src/main/kotlin/` |

`dart run tool/setup_project.dart --name <package> --display-name "<Name>" --android-id <id> --ios-id <id>`
renames all of the above: the base ids (the suffixes follow), the names
`<Name>`, `<Name> Dev` and `<Name> Stg`, and the schemes. Set each flavor's
link host yourself (docs/deep-links.md), then run `flutter build` to confirm.
```

Replace the Android "Build commands" code block and the paragraph after it (through `...flavors aren't Gradle-level here.`) with:

````markdown
```bash
# App Bundle (Play Store)
flutter build appbundle --release --flavor prod

# APK (sideloading/internal testing)
flutter build apk --release --flavor prod
```

Output: `build/app/outputs/bundle/prodRelease/app-prod-release.aab` /
`build/app/outputs/flutter-apk/app-prod-release.apk`. Use `--flavor staging`
or `--flavor dev` for the other installs (`app-staging-release.apk`, and so on).
````

In "Push (Firebase Cloud Messaging) — opt-in" (Android), replace the comment line `//  1. Add your own \`google-services.json\` under android/app/.` in the quoted Kotlin block with the two lines now in `build.gradle.kts`:

```kotlin
    //  1. Add each flavor's `google-services.json` under
    //     android/app/src/<dev|staging|prod>/ (one Firebase app per id).
```

Replace the iOS "Bundle id and display name" paragraph with:

```markdown
Each flavor has its own scheme (`dev`, `staging`, `prod`) and configurations
(`Debug-dev` … `Profile-prod`); see [Flavors](#flavors). The bundle id is
`com.example.flutterbedrock$(APP_ID_SUFFIX)` and `CFBundleDisplayName` is
`$(APP_DISPLAY_NAME)`, both from the flavor's xcconfig (`CFBundleName` stays
`flutter_bedrock`). Signing applies to every configuration through
`ios/Flutter/Signing.xcconfig`; a release uses one provisioning profile, for
the prod bundle id.
```

iOS "Build commands": `flutter build ipa --release -t lib/main_prod.dart   --export-options-plist=ios/ExportOptions.plist` → `flutter build ipa --release --flavor prod --export-options-plist=ios/ExportOptions.plist`.

Replace the first two sentences of the iOS "Push (Firebase Cloud Messaging) — opt-in" paragraph (`No \`GoogleService-Info.plist\` is committed, ... copy-resources step), then`) with:

```markdown
No `GoogleService-Info.plist` is committed. To enable push on iOS for a
flavor, put its file in `ios/config/<flavor>/` (the "Copy Firebase config"
build phase copies it into the app; see [Flavors](#firebase-per-flavor)), then
```

In "What's not committed", replace the two Firebase rows with:

```markdown
| `android/app/src/<flavor>/google-services.json` | Absent; git-ignored | Firebase console → project settings → the Android app with that flavor's id |
| `ios/config/<flavor>/GoogleService-Info.plist` | Absent; git-ignored | Firebase console → project settings → the iOS app with that flavor's bundle id |
```

In "Checklist before a real release": item 3 → `Rename with \`tool/setup_project.dart\` (ids, names and schemes of every flavor) and set each flavor's link host.`; item 5 → `Swap \`assets/logo/app-logo.png\` (and the ribbon images) for your own and re-run \`dart run flutter_launcher_icons\` (configs: \`flutter_launcher_icons-<flavor>.yaml\`).`; item 6 → `If you need push, add each flavor's Firebase config for both platforms (see [Flavors](#firebase-per-flavor)) and a backend device-registration endpoint.`; item 7 → `Build: \`flutter build appbundle --release --flavor prod\` (Android) and \`flutter build ipa --release --flavor prod\` (iOS, macOS only).`

- [ ] **Step 3: `docs/deep-links.md`**

- In "Link format", add a sentence after the table: `Each flavor has its own scheme and host so a link opens exactly one install: dev \`bedrockdev://\` and \`dev.links.example.com\`, staging \`bedrockstg://\` and \`stg.links.example.com\`, prod \`bedrock://\` and \`links.example.com\`. The examples below use prod.`
- Replace the "Where the values live" section body with:

````markdown
`tool/native_contract.json` is the single source, per flavor:

```json
"flavors": {
  "dev":     { "deepLinkScheme": "bedrockdev", "linkHost": "dev.links.example.com" },
  "staging": { "deepLinkScheme": "bedrockstg", "linkHost": "stg.links.example.com" },
  "prod":    { "deepLinkScheme": "bedrock",    "linkHost": "links.example.com" }
}
```

(The contract's flavor entries also hold the id suffix, name and icon.) The
values are repeated in the native flavor settings, and
`dart run tool/check_native_config.dart` fails (in CI too) if any drifts:

- Android: each `productFlavors` block's `manifestPlaceholders`
  (`deepLinkScheme`, `linkHost`); `AndroidManifest.xml` uses `${deepLinkScheme}`
  and `${linkHost}` in its `VIEW` and `autoVerify` filters, plus
  `flutter_deeplinking_enabled`.
- iOS: `DEEP_LINK_SCHEME` and `LINK_HOST` in `ios/Flutter/<Config>-<flavor>.xcconfig`;
  `Info.plist` `CFBundleURLSchemes` is `$(DEEP_LINK_SCHEME)`, plus
  `FlutterDeepLinkingEnabled`.

Renaming a project with `tool/setup_project.dart` rewrites every flavor's
scheme. Set the real hosts in the contract, the Gradle blocks and the xcconfig
files together.
````

- In "iOS Universal Links (opt-in)": step 1 → ``Create `ios/Runner/Runner.entitlements` with the key `com.apple.developer.associated-domains` set to `applinks:$(LINK_HOST)`; Xcode fills in each flavor's host.``; step 2 → ``Set `CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements` in all nine Runner build configurations.``; step 3 → ``Host `https://<host>/.well-known/apple-app-site-association` on each flavor's host for that flavor's bundle id.``; and the paragraph after → `` `check_native_config` checks the entitlements only when `Runner.entitlements` exists and declares `applinks:`; the value must be `applinks:$(LINK_HOST)`. ``
- In "Checking by hand", replace the code block with:

```bash
adb shell am start -W -a android.intent.action.VIEW -d "bedrockstg://app/items/1" com.example.flutterbedrock.stg
xcrun simctl openurl booted "bedrockstg://app/items/1"
```

and add: `Only the staging install opens a \`bedrockstg://\` link; use \`bedrockdev://\` or \`bedrock://\` for the others.`

- [ ] **Step 4: The other docs**

- `docs/ci-cd.md`, the `### \`android\`` paragraph `Debug APK on PRs, ... there is no \`--flavor\` to pass.` → `PRs build the dev debug APK and the staging release APK (artifact \`android-staging-apk-…\`, the one QA installs next to the others); \`main\` builds the prod release AAB + APK. Every build passes \`--flavor\` (docs/deployment.md#flavors). The component catalog builds on the dev flavor.` Also find the iOS job description in `docs/ci-cd.md` (`grep -n "Runner\|-t lib" docs/ci-cd.md`) and say the native tests run on the `dev` scheme with `Debug-dev`.
- `README.md:13` `flutter run -t lib/main_dev.dart` → `flutter run` and add on the next line `# or: flutter run --flavor staging | flutter run --flavor prod --release`; `README.md:19` → `flutter run --flavor dev -t lib/main_catalog.dart`.
- `docs/component-catalog.md:3` and `docs/customization.md:19`: `flutter run -t lib/main_catalog.dart` → `flutter run --flavor dev -t lib/main_catalog.dart`.
- `docs/starting-a-project.md:30` → `flutter run`; `:101` → `flutter build apk --debug --flavor dev`; `:54` → `Replace \`assets/logo/app-logo.png\` and the ribbon images, then run \`dart run flutter_launcher_icons\` (it regenerates every flavor).`

Run: `git grep -n -e main_dev -e main_staging -e main_prod -e "Dart-level concern" -- README.md docs ':!docs/superpowers'`
Expected: no output.
Run: `git grep -n "lib/main_catalog.dart" -- README.md docs ':!docs/superpowers'`
Expected: every run command on those lines includes `--flavor dev`; the only other hit is the removal note in `docs/starting-a-project.md`.

- [ ] **Step 5: Changelog**

Read the top of `CHANGELOG.md` to match its format, then add an entry dated with the current Kuala Lumpur time (`TZ=Asia/Kuala_Lumpur date "+%Y-%m-%d %H:%M"`) that says, in the file's style:
- Added: native dev/staging/prod flavors on Android and iOS (ids, names, ribbon icons, per-flavor deep links, Firebase slots); the staging APK as a PR artifact.
- Changed: `flutter run --flavor <name>` replaces `-t lib/main_<flavor>.dart` (removed); a plain `flutter run` is dev; release builds use `--flavor prod` and the flavored output paths; `setup_project` renames every flavor; release readiness looks for the prod Firebase files.

- [ ] **Step 6: Run the rulebook and docs tests**

Run: `flutter test test/tool/docs_rulebook_test.dart`
Expected: pass.

- [ ] **Step 7: Commit**

```bash
git add README.md docs CHANGELOG.md
git commit -m "docs: native flavors in deployment, deep links, CI and setup guides

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 9: Full verification and roadmap

**Files:**
- Modify: `docs/superpowers/2026-12-07-production-readiness-roadmap.md`

- [ ] **Step 1: Repo checks**

Run each and record the result:

```bash
dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver
flutter analyze --fatal-infos --fatal-warnings
flutter test --no-pub
dart run tool/check_architecture.dart
dart run tool/check_native_config.dart
dart run tool/check_design_tokens.dart
dart run tool/check_material_icons.dart
dart run tool/find_unused_dart.dart
```

Expected: all pass, except `flutter test` failing only the two `AppEmptyState` goldens (light and dark), which fail on Windows by design (`docs/testing.md`).

- [ ] **Step 2: Generators**

Run: `dart run tool/verify_generators.dart` (6-8 minutes; run in the background)
Expected: every step passes; its test step fails only the same two goldens.

- [ ] **Step 3: Side by side on the emulator**

```bash
adb -s emulator-5554 uninstall com.example.flutterbedrock || true
flutter build apk --debug --flavor dev
flutter build apk --release --flavor staging
flutter build apk --release --flavor prod
adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-dev-debug.apk
adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-staging-release.apk
adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-prod-release.apk
adb -s emulator-5554 shell pm list packages | grep flutterbedrock
```

Expected: three packages, `com.example.flutterbedrock`, `.dev`, `.stg`. Screenshot the launcher (Read the PNG): three names and icons as in Task 4.

```bash
adb -s emulator-5554 shell am start -W -a android.intent.action.VIEW -d "bedrockstg://app/items" 
adb -s emulator-5554 shell dumpsys activity activities | grep -m1 "mResumedActivity\|topResumedActivity"
```

Expected: the resumed activity belongs to `com.example.flutterbedrock.stg` with no chooser. Repeat with `bedrockdev://app/items` (expect `.dev`) and `bedrock://app/items` (expect `com.example.flutterbedrock`).

- [ ] **Step 4: Integration flows**

Set the emulator's screen timeout high first (`adb -s emulator-5554 shell settings put system screen_off_timeout 1800000`) and clear stale app data (`adb -s emulator-5554 shell pm clear com.example.flutterbedrock.dev || true`), then:

Run: `flutter test integration_test --flavor dev -d emulator-5554`
Expected: 5 of 5 flows pass.

- [ ] **Step 5: Roadmap**

In `docs/superpowers/2026-12-07-production-readiness-roadmap.md`: set the status line to `sub-project 1 done on branch feat/native-flavors (PR pending)`; set row 1 to `Done on branch (PR pending)` with `[spec](specs/2026-12-07-native-flavors-design.md)`, `[plan](plans/2026-12-07-native-flavors.md)` and today's date; add a "Sub-project 1" carry-forward entry covering: the commands (`--flavor`, plain `flutter run` is dev); where per-flavor values live and that `check_native_config` enforces them; icons (`flutter_launcher_icons-<flavor>.yaml`, the 0.14 project-level bug and its guard); Firebase slots; the CI artifacts (`android-dev-debug-apk`, `android-staging-apk-…`, prod on main); sub-project 2's emulator job must pass `--flavor dev`; what was not run (iOS build, simulator and device: no macOS; the CI Build iOS job on the PR is the first iOS compile); and anything a task report flagged (for example the prod adaptive icon crop).

- [ ] **Step 6: Commit**

```bash
git add docs/superpowers/2026-12-07-production-readiness-roadmap.md
git commit -m "docs: mark native flavors done on its branch in the roadmap

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

- [ ] **Step 7: Report and stop**

Report the results of Steps 1-4 with the evidence (command outputs, screenshot), the list of commits, and what was not verified (iOS). Do not push or open the PR until the owner says so. After the go-ahead: push `feat/native-flavors`, open the PR to `main`, and watch CI; Build iOS on that PR is the first real iOS check.
