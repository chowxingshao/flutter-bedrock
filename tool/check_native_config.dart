// Guard: the native toolchain contract cannot drift silently.
//
// Android and iOS builds break in ways that are expensive to diagnose when one
// value in the AGP / Kotlin / Gradle / JDK / deployment-target matrix moves
// without the others. That matrix used to be implicit — spread across five
// files with nothing asserting it. `tool/native_contract.json` now states it
// once, and this script checks every file against it.
//
// Checked:
//   * android/gradle/wrapper/gradle-wrapper.properties  — Gradle distribution
//   * android/settings.gradle.kts                       — AGP + Kotlin plugin
//   * android/app/build.gradle.kts                      — minSdk, Java target,
//                                                         jvmTarget, desugar
//   * ios/Runner.xcodeproj/project.pbxproj              — deployment target,
//                                                         Swift version
//   * android/app/build.gradle.kts (productFlavors)     — per-flavor id
//                                                         suffix, app name,
//                                                         deep-link scheme and
//                                                         App Links host
//   * android/app/src/main/AndroidManifest.xml          — label and link
//                                                         placeholders, Flutter
//                                                         deep linking flag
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
//
// Every failure prints `file:line`, what was expected, what was found, and
// what to do about it. Matching is anchored (not loose substring search) so a
// comment that mentions a version can't make a stale value pass, and every
// occurrence of a repeated setting must agree — three deployment-target lines
// that disagree is exactly the bug this guards against.
//
// On a deliberate upgrade, change `native_contract.json` and the native file
// in the same commit — that is the whole point of the file.
//
// Usage:
//   dart run tool/check_native_config.dart
//
// Exits 0 when every value matches, 1 on any mismatch or unreadable file.
import 'dart:convert';
import 'dart:io';

/// One assertion: a labelled regex applied to one file. Unless [allowed] is
/// set, capture group 1 of every match must equal [expected]; with [allowed],
/// it must be one of those values. With [count], the match total must equal
/// it, and a count of 0 passes when nothing matches.
class NativeCheck {
  const NativeCheck({
    required this.file,
    required this.label,
    required this.pattern,
    required this.expected,
    required this.fix,
    this.optional = false,
    this.allowed,
    this.count,
    this.within,
  });

  /// Repo-relative path of the file to read.
  final String file;

  /// Human name of the setting, shown in the report.
  final String label;

  /// Must expose the actual value as capture group 1.
  final RegExp pattern;

  /// Value the capture group has to equal.
  final String expected;

  /// What the reader should do when it doesn't.
  final String fix;

  /// Skipped when the file is absent or the pattern matches nothing in it.
  /// A present value that differs from [expected] still fails.
  final bool optional;

  /// When set, every match must be one of these values; [expected] is then
  /// only the text the report shows.
  final Set<String>? allowed;

  /// When set, the pattern must match exactly this many times.
  final int? count;

  /// When set, [pattern] runs only on the first match of this expression
  /// (group 0), so a repeated entry is counted inside one block. Nothing
  /// matching leaves an empty text, which a [count] reports as 0 matches.
  final RegExp? within;
}

/// A mismatch (or a missing setting), ready to print.
class NativeFailure {
  const NativeFailure(this.check, this.actual, this.line);

  final NativeCheck check;

  /// `null` when the pattern matched nothing at all.
  final String? actual;

  /// 1-based line of the match, or 0 when there was none.
  final int line;
}

void main() {
  final contract = _loadContract();
  if (contract == null) exit(1);

  final checks = nativeChecks(contract);
  final report = evaluateNativeChecks(
    checks,
    read: (path) {
      final file = File(path);
      return file.existsSync() ? file.readAsStringSync() : null;
    },
  );
  final missingFiles = report.missingFiles;
  final failures = report.failures;

  if (missingFiles.isEmpty && failures.isEmpty) {
    stdout.writeln(
      'check_native_config: OK — ${checks.length} native settings match '
      'tool/native_contract.json.',
    );
    exit(0);
  }

  stderr.writeln('check_native_config: native toolchain drift detected.\n');
  for (final path in missingFiles) {
    stderr
      ..writeln('  MISSING FILE  $path')
      ..writeln(
        '    Expected it to exist so its settings could be verified.\n',
      );
  }
  for (final failure in failures) {
    final where = failure.line > 0
        ? '${failure.check.file}:${failure.line}'
        : failure.check.file;
    stderr
      ..writeln('  ${failure.check.label}')
      ..writeln('    at        $where')
      ..writeln('    expected  ${failure.check.expected}')
      ..writeln('    actual    ${failure.actual ?? '(setting not found)'}')
      ..writeln('    fix       ${failure.check.fix}\n');
  }
  stderr.writeln(
    'If a change above was intentional, update tool/native_contract.json in '
    'the same commit.',
  );
  exit(1);
}

/// Every native setting pinned by [contract].
List<NativeCheck> nativeChecks(Map<String, dynamic> contract) {
  final android = contract['android']! as Map<String, dynamic>;
  final ios = contract['ios']! as Map<String, dynamic>;
  final flavors = _flavors(contract);
  const gradle = 'android/app/build.gradle.kts';
  const manifest = 'android/app/src/main/AndroidManifest.xml';
  const pbxproj = 'ios/Runner.xcodeproj/project.pbxproj';
  final configNames = {
    for (final config in _xcConfigs)
      for (final flavor in flavors.keys) '$config-$flavor',
  };

  return <NativeCheck>[
    // --- Android -----------------------------------------------------------
    NativeCheck(
      file: 'android/gradle/wrapper/gradle-wrapper.properties',
      label: 'Gradle wrapper distribution',
      pattern: RegExp(
        r'^distributionUrl=.*/gradle-([0-9][0-9.]*)-(?:all|bin)\.zip\s*$',
        multiLine: true,
      ),
      expected: android['gradleWrapper'] as String,
      fix: 'Edit distributionUrl to the gradle-<version>-all.zip you intend.',
    ),
    NativeCheck(
      file: 'android/settings.gradle.kts',
      label: 'Android Gradle Plugin',
      pattern: RegExp(
        r'id\("com\.android\.application"\)\s+version\s+"([^"]+)"',
      ),
      expected: android['androidGradlePlugin'] as String,
      fix: 'AGP must stay compatible with the Gradle wrapper and the JDK.',
    ),
    NativeCheck(
      file: 'android/settings.gradle.kts',
      label: 'Kotlin Android plugin',
      pattern: RegExp(
        r'id\("org\.jetbrains\.kotlin\.android"\)\s+version\s+"([^"]+)"',
      ),
      expected: android['kotlin'] as String,
      fix: 'Kotlin must stay compatible with the AGP version above.',
    ),
    NativeCheck(
      file: 'android/app/build.gradle.kts',
      label: 'minSdk floor',
      pattern: RegExp(r'minSdk\s*=\s*maxOf\((\d+),\s*flutter\.minSdkVersion\)'),
      expected: '${android['minSdk']}',
      fix: 'firebase_core needs >= 23; this template floors it higher.',
    ),
    NativeCheck(
      file: 'android/app/build.gradle.kts',
      label: 'Java source compatibility',
      pattern: RegExp(r'sourceCompatibility\s*=\s*JavaVersion\.VERSION_(\d+)'),
      expected: android['javaVersion'] as String,
      fix:
          'Must match targetCompatibility, kotlinOptions.jvmTarget, and the '
          'JDK that CI sets up.',
    ),
    NativeCheck(
      file: 'android/app/build.gradle.kts',
      label: 'Java target compatibility',
      pattern: RegExp(r'targetCompatibility\s*=\s*JavaVersion\.VERSION_(\d+)'),
      expected: android['javaVersion'] as String,
      fix: 'Must match sourceCompatibility.',
    ),
    NativeCheck(
      file: 'android/app/build.gradle.kts',
      label: 'Kotlin jvmTarget',
      pattern: RegExp(r'jvmTarget\s*=\s*JavaVersion\.VERSION_(\d+)\.toString'),
      expected: android['javaVersion'] as String,
      fix:
          'A jvmTarget that differs from the Java compatibility level fails '
          'the Kotlin/Java joint compilation.',
    ),
    NativeCheck(
      file: 'android/app/build.gradle.kts',
      label: 'desugar_jdk_libs',
      pattern: RegExp(
        r'coreLibraryDesugaring\("com\.android\.tools:desugar_jdk_libs:([^"]+)"\)',
      ),
      expected: android['desugarJdkLibs'] as String,
      fix: 'flutter_local_notifications needs desugaring for java.time.',
    ),

    // --- iOS ---------------------------------------------------------------
    NativeCheck(
      file: 'ios/Runner.xcodeproj/project.pbxproj',
      label: 'IPHONEOS_DEPLOYMENT_TARGET',
      pattern: RegExp('IPHONEOS_DEPLOYMENT_TARGET = ([0-9][0-9.]*);'),
      expected: ios['deploymentTarget'] as String,
      fix:
          'Set it in ALL configurations (Debug/Release/Profile). Plugins come '
          'in as Swift packages and build against this same floor.',
    ),
    NativeCheck(
      file: 'ios/Runner.xcodeproj/project.pbxproj',
      label: 'SWIFT_VERSION',
      pattern: RegExp('SWIFT_VERSION = ([0-9][0-9.]*);'),
      expected: ios['swiftVersion'] as String,
      fix:
          'Bumping the Swift language version changes concurrency checking — '
          'do it deliberately.',
    ),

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
      // The optional group above reads "no suffix" for a suffix written after
      // resValue, so an empty suffix is also asserted by absence.
      if ((v['idSuffix'] as String).isEmpty)
        NativeCheck(
          file: gradle,
          label: '$flavor has no applicationIdSuffix',
          pattern: RegExp(
            '${_gradleBlock(flavor)}'
            r'applicationIdSuffix\s*=\s*"([^"]*)"',
          ),
          expected: '',
          fix:
              'The $flavor id is the one you publish; remove '
              'applicationIdSuffix from its block.',
          count: 0,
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
    // --- Launcher icons (flutter_launcher_icons-<flavor>.yaml) --------------
    for (final MapEntry(key: flavor, value: v) in flavors.entries) ...[
      NativeCheck(
        file: 'flutter_launcher_icons-$flavor.yaml',
        label: '$flavor launcher icon config',
        pattern: RegExp('^(flutter_launcher_icons):', multiLine: true),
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
    NativeCheck(
      file: manifest,
      label: 'Android app label',
      pattern: RegExp('android:label="([^"]+)"'),
      expected: '@string/app_name',
      fix: "The label comes from each flavor's resValue app_name.",
    ),
    NativeCheck(
      file: manifest,
      label: 'Android deep-link scheme',
      pattern: RegExp(r'<data android:scheme="(?!https")([^"]+)"\s*/>'),
      expected: r'${deepLinkScheme}',
      fix: "The scheme comes from each flavor's manifestPlaceholders.",
    ),
    NativeCheck(
      file: manifest,
      label: 'Android App Links host',
      pattern: RegExp(
        r'<data android:scheme="https" android:host="([^"]+)"\s*/>',
      ),
      expected: r'${linkHost}',
      fix: "The host comes from each flavor's manifestPlaceholders.",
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

    // --- iOS flavors (docs/deployment.md#flavors) ----------------------------
    NativeCheck(
      file: pbxproj,
      label: 'Xcode build configuration names',
      pattern: _xcBuildConfigurationName('[^;]+'),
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
          // Resolved by file-reference id, not by the /* comment */ Xcode
          // writes: the lookahead names the file (group 1), group 2 is its
          // id, and the configuration must point at that id.
          pattern: RegExp(
            r'(?=[^\r\n]*?\bpath = Flutter/'
            '(${RegExp.escape('$config-$flavor')}\\.xcconfig);)'
            r'([0-9A-F]{24}) /\* [^*]+ \*/ = \{isa = PBXFileReference;'
            r'[\s\S]*?baseConfigurationReference = \2 /\* [^*]+ \*/;'
            r'(?:[^{}]|\{[^{}]*\})*?\bname = '
            '${RegExp.escape('$config-$flavor')};',
          ),
          expected: '$config-$flavor.xcconfig',
          fix: "Runner's $config-$flavor must be based on its xcconfig.",
          count: 1,
        ),
        NativeCheck(
          file: pbxproj,
          label: '$config-$flavor app icon',
          pattern: RegExp(
            r'baseConfigurationReference = [0-9A-F]{24} /\* '
            '${RegExp.escape('$config-$flavor')}'
            r'\.xcconfig \*/;\s*buildSettings = \{[^{}]*?'
            'ASSETCATALOG_COMPILER_APPICON_NAME = "?([^";]+)"?;',
          ),
          expected: v['appIcon'] as String,
          fix:
              'dart run flutter_launcher_icons writes this; the set name '
              'must match the contract appIcon.',
          count: 1,
        ),
        for (final MapEntry(key: setting, value: expected) in {
          // Dart's appFlavor comes from FLAVOR, which Generated.xcconfig
          // would otherwise set to whatever the last Flutter CLI run used.
          'FLAVOR': r'$(APP_FLAVOR)',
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
          pattern: RegExp('^#include "([^"]+)"', multiLine: true),
          expected: '$config.xcconfig',
          fix:
              'Include the base $config.xcconfig (Generated.xcconfig and the '
              'optional Signing.xcconfig come through it).',
          count: 1,
        ),
      ],
    for (final flavor in flavors.keys)
      NativeCheck(
        file: 'ios/Runner.xcodeproj/xcshareddata/xcschemes/$flavor.xcscheme',
        label: '$flavor scheme configurations',
        pattern: RegExp('buildConfiguration = "([^"]+)"'),
        expected: [for (final c in _xcConfigs) '$c-$flavor'].join(', '),
        allowed: {for (final c in _xcConfigs) '$c-$flavor'},
        fix:
            'Flutter builds --flavor $flavor with the $flavor scheme; its '
            'five actions use only $flavor configurations.',
        count: 5,
      ),
    for (final (label, list) in [
      ('Project configuration list', 'PBXProject "Runner"'),
      ('Runner configuration list', 'PBXNativeTarget "Runner"'),
      ('RunnerTests configuration list', 'PBXNativeTarget "RunnerTests"'),
    ])
      NativeCheck(
        file: pbxproj,
        label: label,
        within: RegExp(
          'Build configuration list for ${RegExp.escape(list)}'
          r' \*/ = \{[^)]*\)',
        ),
        pattern: RegExp(r'[0-9A-F]{24} /\* ([^*]+?) \*/,'),
        expected: configNames.join(', '),
        allowed: configNames,
        fix:
            'Each configuration list holds exactly the nine <Config>-<flavor>.',
        count: 9,
      ),
    NativeCheck(
      file: pbxproj,
      label: 'Runner bundle identifier suffix',
      pattern: RegExp(
        'PRODUCT_BUNDLE_IDENTIFIER = "?(?![^;]*RunnerTests)'
        r'[A-Za-z0-9.\-]+?(\$\(APP_ID_SUFFIX\))?"?;',
      ),
      expected: r'$(APP_ID_SUFFIX)',
      fix:
          r'Runner ids are <base id>$(APP_ID_SUFFIX) in all nine '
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
      pattern: RegExp(
        r'^\t\t\t\t[0-9A-F]{24} /\* (Copy Firebase config) \*/,',
        multiLine: true,
      ),
      expected: 'Copy Firebase config',
      fix:
          "Runner's build phases copy GoogleService-Info.plist from "
          'ios/config/<flavor>/ when present (ios/config/README.md).',
      count: 1,
    ),
    NativeCheck(
      file: pbxproj,
      label: 'Copy Firebase config destination',
      pattern: RegExp(
        r'cp \\"\$src\\" \\"([^"\\]+)/GoogleService-Info\.plist\\"',
      ),
      expected: r'${TARGET_BUILD_DIR}/${WRAPPER_NAME}',
      fix:
          'Copy into the built app wrapper; BUILT_PRODUCTS_DIR holds only a '
          'symlink for archive and install builds.',
      count: 1,
    ),
    NativeCheck(
      file: 'ios/Runner/Info.plist',
      label: 'iOS display name',
      pattern: RegExp(
        r'<key>CFBundleDisplayName</key>\s*<string>([^<]+)</string>',
      ),
      expected: r'$(APP_DISPLAY_NAME)',
      fix: "The name comes from each flavor's xcconfig.",
    ),
    NativeCheck(
      file: 'ios/Runner/Info.plist',
      label: 'iOS URL scheme',
      pattern: RegExp(
        r'<key>CFBundleURLSchemes</key>\s*<array>\s*<string>([^<]+)</string>',
      ),
      expected: r'$(DEEP_LINK_SCHEME)',
      fix: "The scheme comes from each flavor's xcconfig.",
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
          r'every flavor through $(LINK_HOST).',
      optional: true,
    ),
  ];
}

/// The contract's `flavors` map, in declaration order.
Map<String, Map<String, dynamic>> _flavors(Map<String, dynamic> contract) =>
    (contract['flavors']! as Map<String, dynamic>).map(
      (name, value) => MapEntry(name, value as Map<String, dynamic>),
    );

/// Xcode's three base configurations; each flavor gets one of each.
const _xcConfigs = ['Debug', 'Release', 'Profile'];

/// The `name` of an XCBuildConfiguration block whose name matches
/// [namePattern], as group 1. The body may hold one level of `{...}`
/// (buildSettings) and cannot cross into the next block.
RegExp _xcBuildConfigurationName(String namePattern) => RegExp(
  r'isa = XCBuildConfiguration;(?:[^{}]|\{[^{}]*\})*?\bname = '
  '($namePattern);',
);

/// The start of [flavor]'s `create("<flavor>") { ... }` Gradle block, up to
/// (lazily) the setting that follows. `[^}]` keeps a match inside one block.
String _gradleBlock(String flavor) =>
    'create\\("${RegExp.escape(flavor)}"\\)\\s*\\{[^}]*?';

/// What [checks] find in the files [read] returns (`null` = file absent).
NativeReport evaluateNativeChecks(
  List<NativeCheck> checks, {
  required String? Function(String path) read,
}) {
  final failures = <NativeFailure>[];
  final missingFiles = <String>[];
  final contents = <String, String?>{};
  for (final check in checks) {
    final text = contents.putIfAbsent(check.file, () => read(check.file));
    if (text == null) {
      if (!check.optional) missingFiles.add(check.file);
      continue;
    }
    final scope = check.within?.firstMatch(text);
    final scoped = check.within == null ? text : scope?.group(0) ?? '';
    final scopeStart = scope?.start ?? 0;
    final matches = check.pattern.allMatches(scoped).toList();
    final count = check.count;
    if (count != null && matches.length != count) {
      failures.add(
        NativeFailure(
          check,
          '${matches.length} matches (expected $count)',
          matches.isEmpty ? 0 : _lineOf(text, scopeStart + matches.first.start),
        ),
      );
      continue;
    }
    if (matches.isEmpty && count != null) continue;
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
        failures.add(
          NativeFailure(check, actual, _lineOf(text, scopeStart + match.start)),
        );
      }
    }
  }
  return NativeReport(missingFiles.toSet().toList(), failures);
}

/// Result of [evaluateNativeChecks].
class NativeReport {
  const NativeReport(this.missingFiles, this.failures);
  final List<String> missingFiles;
  final List<NativeFailure> failures;
}

/// Reads and validates `tool/native_contract.json`, or reports why it can't.
Map<String, dynamic>? _loadContract() {
  final file = File('tool/native_contract.json');
  if (!file.existsSync()) {
    stderr.writeln(
      'check_native_config: tool/native_contract.json not found. Run this '
      'from the repository root.',
    );
    return null;
  }
  try {
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! Map<String, dynamic>) {
      stderr.writeln(
        'check_native_config: native_contract.json must be a JSON object.',
      );
      return null;
    }
    for (final key in const ['android', 'ios', 'flavors']) {
      if (decoded[key] is! Map<String, dynamic>) {
        stderr.writeln(
          'check_native_config: native_contract.json is missing the "$key" '
          'object.',
        );
        return null;
      }
    }
    return decoded;
  } on FormatException catch (e) {
    stderr.writeln(
      'check_native_config: native_contract.json is not valid JSON — $e',
    );
    return null;
  }
}

/// 1-based line number of [offset] within [text].
int _lineOf(String text, int offset) =>
    '\n'.allMatches(text.substring(0, offset)).length + 1;
