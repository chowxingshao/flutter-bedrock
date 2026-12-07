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
//   * android/app/src/main/AndroidManifest.xml          — deep-link scheme,
//                                                         https host, Flutter
//                                                         deep linking flag
//   * ios/Runner/Info.plist                             — URL scheme, Flutter
//                                                         deep linking flag
//   * ios/Runner/Runner.entitlements (optional)         — Universal Links host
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
  final deepLinks = contract['deepLinks']! as Map<String, dynamic>;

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

    // --- Deep links (docs/deep-links.md) ------------------------------------
    NativeCheck(
      file: 'android/app/src/main/AndroidManifest.xml',
      label: 'Android deep-link scheme',
      pattern: RegExp(r'<data android:scheme="(?!https")([^"]+)"\s*/>'),
      expected: deepLinks['scheme'] as String,
      fix:
          'tool/setup_project.dart rewrites the scheme on rename; keep the '
          'manifest, Info.plist and the contract in step.',
    ),
    NativeCheck(
      file: 'android/app/src/main/AndroidManifest.xml',
      label: 'Android App Links host',
      pattern: RegExp(
        r'<data android:scheme="https" android:host="([^"]+)"\s*/>',
      ),
      expected: deepLinks['httpsHost'] as String,
      fix:
          'Change the host here and in tool/native_contract.json together, '
          'and host assetlinks.json on it.',
    ),
    NativeCheck(
      file: 'android/app/src/main/AndroidManifest.xml',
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
    NativeCheck(
      file: 'ios/Runner/Info.plist',
      label: 'iOS URL scheme',
      pattern: RegExp(
        r'<key>CFBundleURLSchemes</key>\s*<array>\s*<string>([^<]+)</string>',
      ),
      expected: deepLinks['scheme'] as String,
      fix:
          'Keep CFBundleURLSchemes, the Android scheme and the contract in '
          'step.',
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
      expected: deepLinks['httpsHost'] as String,
      fix:
          'Universal Links are opt-in (docs/deep-links.md); the host must '
          'match the Android App Links host.',
      optional: true,
    ),
  ];
}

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
        failures.add(NativeFailure(check, actual, _lineOf(text, match.start)));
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
    for (final key in const ['android', 'ios', 'deepLinks']) {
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
