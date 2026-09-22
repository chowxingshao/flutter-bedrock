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
//   * ios/Podfile                                       — CocoaPods platform
//   * ios/Runner.xcodeproj/project.pbxproj              — deployment target,
//                                                         Swift version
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

/// One assertion: a labelled regex applied to one file, whose first capture
/// group must equal [expected].
class _Check {
  const _Check({
    required this.file,
    required this.label,
    required this.pattern,
    required this.expected,
    required this.fix,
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
}

/// A mismatch (or a missing setting), ready to print.
class _Failure {
  const _Failure(this.check, this.actual, this.line);

  final _Check check;

  /// `null` when the pattern matched nothing at all.
  final String? actual;

  /// 1-based line of the match, or 0 when there was none.
  final int line;
}

void main() {
  final contract = _loadContract();
  if (contract == null) exit(1);

  final android = contract['android']! as Map<String, dynamic>;
  final ios = contract['ios']! as Map<String, dynamic>;

  final checks = <_Check>[
    // --- Android -----------------------------------------------------------
    _Check(
      file: 'android/gradle/wrapper/gradle-wrapper.properties',
      label: 'Gradle wrapper distribution',
      pattern: RegExp(
        r'^distributionUrl=.*/gradle-([0-9][0-9.]*)-(?:all|bin)\.zip\s*$',
        multiLine: true,
      ),
      expected: android['gradleWrapper'] as String,
      fix: 'Edit distributionUrl to the gradle-<version>-all.zip you intend.',
    ),
    _Check(
      file: 'android/settings.gradle.kts',
      label: 'Android Gradle Plugin',
      pattern: RegExp(
        r'id\("com\.android\.application"\)\s+version\s+"([^"]+)"',
      ),
      expected: android['androidGradlePlugin'] as String,
      fix: 'AGP must stay compatible with the Gradle wrapper and the JDK.',
    ),
    _Check(
      file: 'android/settings.gradle.kts',
      label: 'Kotlin Android plugin',
      pattern: RegExp(
        r'id\("org\.jetbrains\.kotlin\.android"\)\s+version\s+"([^"]+)"',
      ),
      expected: android['kotlin'] as String,
      fix: 'Kotlin must stay compatible with the AGP version above.',
    ),
    _Check(
      file: 'android/app/build.gradle.kts',
      label: 'minSdk floor',
      pattern: RegExp(r'minSdk\s*=\s*maxOf\((\d+),\s*flutter\.minSdkVersion\)'),
      expected: '${android['minSdk']}',
      fix: 'firebase_core needs >= 23; this template floors it higher.',
    ),
    _Check(
      file: 'android/app/build.gradle.kts',
      label: 'Java source compatibility',
      pattern: RegExp(r'sourceCompatibility\s*=\s*JavaVersion\.VERSION_(\d+)'),
      expected: android['javaVersion'] as String,
      fix:
          'Must match targetCompatibility, kotlinOptions.jvmTarget, and the '
          'JDK that CI sets up.',
    ),
    _Check(
      file: 'android/app/build.gradle.kts',
      label: 'Java target compatibility',
      pattern: RegExp(r'targetCompatibility\s*=\s*JavaVersion\.VERSION_(\d+)'),
      expected: android['javaVersion'] as String,
      fix: 'Must match sourceCompatibility.',
    ),
    _Check(
      file: 'android/app/build.gradle.kts',
      label: 'Kotlin jvmTarget',
      pattern: RegExp(r'jvmTarget\s*=\s*JavaVersion\.VERSION_(\d+)\.toString'),
      expected: android['javaVersion'] as String,
      fix:
          'A jvmTarget that differs from the Java compatibility level fails '
          'the Kotlin/Java joint compilation.',
    ),
    _Check(
      file: 'android/app/build.gradle.kts',
      label: 'desugar_jdk_libs',
      pattern: RegExp(
        r'coreLibraryDesugaring\("com\.android\.tools:desugar_jdk_libs:([^"]+)"\)',
      ),
      expected: android['desugarJdkLibs'] as String,
      fix: 'flutter_local_notifications needs desugaring for java.time.',
    ),

    // --- iOS ---------------------------------------------------------------
    _Check(
      file: 'ios/Podfile',
      label: 'CocoaPods platform',
      pattern: RegExp(r"^platform :ios, '([^']+)'\s*$", multiLine: true),
      expected: ios['podfilePlatform'] as String,
      fix:
          'Must equal IPHONEOS_DEPLOYMENT_TARGET in project.pbxproj, or the '
          'pods build against a different floor than the app.',
    ),
    _Check(
      file: 'ios/Runner.xcodeproj/project.pbxproj',
      label: 'IPHONEOS_DEPLOYMENT_TARGET',
      pattern: RegExp('IPHONEOS_DEPLOYMENT_TARGET = ([0-9][0-9.]*);'),
      expected: ios['deploymentTarget'] as String,
      fix:
          'Set it in ALL configurations (Debug/Release/Profile) and keep it '
          "equal to ios/Podfile's platform.",
    ),
    _Check(
      file: 'ios/Runner.xcodeproj/project.pbxproj',
      label: 'SWIFT_VERSION',
      pattern: RegExp('SWIFT_VERSION = ([0-9][0-9.]*);'),
      expected: ios['swiftVersion'] as String,
      fix:
          'Bumping the Swift language version changes concurrency checking — '
          'do it deliberately.',
    ),
  ];

  final failures = <_Failure>[];
  final missingFiles = <String>[];
  final contents = <String, String>{};

  for (final check in checks) {
    final text = contents.putIfAbsent(check.file, () {
      final file = File(check.file);
      if (!file.existsSync()) {
        missingFiles.add(check.file);
        return '';
      }
      return file.readAsStringSync();
    });
    if (text.isEmpty) continue;

    final matches = check.pattern.allMatches(text).toList();
    if (matches.isEmpty) {
      failures.add(_Failure(check, null, 0));
      continue;
    }
    for (final match in matches) {
      final actual = match.group(1);
      if (actual != check.expected) {
        failures.add(_Failure(check, actual, _lineOf(text, match.start)));
      }
    }
  }

  // Cross-file invariant no single check can express.
  if (ios['deploymentTarget'] != ios['podfilePlatform']) {
    stderr.writeln(
      'tool/native_contract.json: ios.deploymentTarget '
      "(${ios['deploymentTarget']}) and ios.podfilePlatform "
      "(${ios['podfilePlatform']}) must be equal — the app and its pods have "
      'to target the same iOS floor.',
    );
    exit(1);
  }

  if (missingFiles.isEmpty && failures.isEmpty) {
    stdout.writeln(
      'check_native_config: OK — ${checks.length} native settings match '
      'tool/native_contract.json.',
    );
    exit(0);
  }

  stderr.writeln('check_native_config: native toolchain drift detected.\n');
  for (final path in missingFiles.toSet()) {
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
    for (final key in const ['android', 'ios']) {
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
