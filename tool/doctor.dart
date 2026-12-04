// Environment check: is THIS machine set up to build the project?
//
// The companion to `tool/check_native_config.dart`, which checks the *repo*.
// This one checks the *developer's machine* — the SDK versions on PATH, the
// JDK, and whether the generated files a build depends on actually exist.
//
// Checks:
//   * Flutter on PATH matches `.flutter-version` (the single source of truth
//     that CI also reads);
//   * Dart matches `tool/native_contract.json`;
//   * a JDK of the contracted major version is on PATH;
//   * `flutter pub get` has run (.dart_tool/package_config.json exists);
//   * code generation has run (*.g.dart / *.freezed.dart present);
//   * `flutter gen-l10n` has run (lib/l10n/generated/ populated);
//   * git hooks are installed (core.hooksPath is .githooks);
//   * on macOS only: Xcode.
//
// Platform-specific checks degrade gracefully rather than failing: on Windows
// or Linux the Xcode check reports "skipped" and do not affect the
// exit code, so the same command is useful on every contributor's machine.
//
// Usage:
//   dart run tool/doctor.dart             # warnings do not fail
//   dart run tool/doctor.dart --strict    # warnings fail too (exit 1)
//
// Exits 0 when there are no errors, 1 when any check fails.
import 'dart:convert';
import 'dart:io';

/// Outcome of a single check.
enum _Status { ok, warn, fail, skip }

/// One finished check, ready to print.
class _Result {
  const _Result(this.status, this.label, this.detail, [this.fix]);

  final _Status status;
  final String label;
  final String detail;

  /// Shown only for warn/fail.
  final String? fix;
}

void main(List<String> args) {
  final strict = args.contains('--strict');

  final wantedFlutter = _readFlutterVersionFile();
  final contract = _readContract();
  final wantedDart = contract?['dart'] as String?;
  final wantedJdk = contract?['jdkMajor'] as int?;

  final results = <_Result>[
    _checkFlutterVersionFile(wantedFlutter),
    _checkFlutterSdk(wantedFlutter),
    _checkDartSdk(wantedDart),
    _checkJdk(wantedJdk, contract),
    _checkPubGet(),
    _checkCodegen(),
    _checkL10n(),
    _checkGitHooks(),
    ..._checkAppleToolchain(),
  ];

  stdout.writeln('doctor: environment check\n');
  for (final result in results) {
    final mark = switch (result.status) {
      _Status.ok => '  OK  ',
      _Status.warn => ' WARN ',
      _Status.fail => ' FAIL ',
      _Status.skip => ' SKIP ',
    };
    stdout.writeln('$mark ${result.label.padRight(22)} ${result.detail}');
    final fix = result.fix;
    if (fix != null && result.status != _Status.ok) {
      stdout.writeln('${' ' * 30}-> $fix');
    }
  }

  final failures = results.where((r) => r.status == _Status.fail).length;
  final warnings = results.where((r) => r.status == _Status.warn).length;
  stdout.writeln(
    '\ndoctor: $failures error(s), $warnings warning(s).'
    '${strict ? ' (--strict: warnings count as errors)' : ''}',
  );
  exit(failures > 0 || (strict && warnings > 0) ? 1 : 0);
}

_Result _checkFlutterVersionFile(String? wanted) {
  if (wanted == null) {
    return const _Result(
      _Status.fail,
      '.flutter-version',
      'missing or empty',
      'Create it at the repo root containing just the version, e.g. 3.44.6.',
    );
  }
  return _Result(_Status.ok, '.flutter-version', 'pins Flutter $wanted');
}

/// Compares `flutter --version` against `.flutter-version`.
_Result _checkFlutterSdk(String? wanted) {
  if (wanted == null) {
    return const _Result(_Status.skip, 'Flutter', 'nothing to compare against');
  }
  final out = _run('flutter', ['--version']);
  if (out == null) {
    return _Result(
      _Status.fail,
      'Flutter',
      'not found on PATH',
      'Install Flutter $wanted and add its bin/ directory to PATH.',
    );
  }
  final actual = RegExp(r'Flutter (\d+\.\d+\.\d+)').firstMatch(out)?.group(1);
  if (actual == null) {
    return const _Result(_Status.warn, 'Flutter', 'version not parseable');
  }
  if (actual == wanted) return _Result(_Status.ok, 'Flutter', actual);
  return _Result(
    _Status.warn,
    'Flutter',
    '$actual (pinned: $wanted)',
    'Run `flutter version $wanted`, or use fvm/asdf. If the bump is '
        'deliberate, update .flutter-version and tool/native_contract.json.',
  );
}

/// Compares the bundled Dart SDK against the contract.
_Result _checkDartSdk(String? wanted) {
  if (wanted == null) {
    return const _Result(_Status.skip, 'Dart', 'no pinned version');
  }
  final out = _run('dart', ['--version'], mergeStderr: true);
  if (out == null) {
    return const _Result(
      _Status.fail,
      'Dart',
      'not found on PATH',
      'Dart ships with Flutter — check that flutter/bin is on PATH.',
    );
  }
  final actual = RegExp(
    r'Dart SDK version: (\d+\.\d+\.\d+)',
  ).firstMatch(out)?.group(1);
  if (actual == null) {
    return const _Result(_Status.warn, 'Dart', 'version not parseable');
  }
  if (actual == wanted) return _Result(_Status.ok, 'Dart', actual);
  return _Result(
    _Status.warn,
    'Dart',
    '$actual (pinned: $wanted)',
    'Dart follows the Flutter SDK — align Flutter first.',
  );
}

/// Android builds need the contracted JDK major: AGP rejects older ones, and
/// newer ones change the default bytecode target.
_Result _checkJdk(int? wanted, Map<String, dynamic>? contract) {
  if (wanted == null) {
    return const _Result(_Status.skip, 'JDK', 'no pinned version');
  }
  // `java -version` writes to stderr on every JDK vendor.
  final out = _run('java', ['-version'], mergeStderr: true);
  if (out == null) {
    return _Result(
      _Status.fail,
      'JDK',
      'not found on PATH',
      'Install JDK $wanted (Temurin) — Android builds require it.',
    );
  }
  final match = RegExp(r'version "(\d+)(?:\.(\d+))?').firstMatch(out);
  if (match == null) {
    return const _Result(_Status.warn, 'JDK', 'version not parseable');
  }
  // Pre-9 JDKs report 1.8.x; everything since reports the major first.
  final first = int.parse(match.group(1)!);
  final major = first == 1 ? int.parse(match.group(2) ?? '0') : first;
  if (major == wanted) return _Result(_Status.ok, 'JDK', '$major');

  final android = contract?['android'];
  final agp = android is Map<String, dynamic>
      ? '${android['androidGradlePlugin']}'
      : '8.x';
  return _Result(
    _Status.warn,
    'JDK',
    '$major (pinned: $wanted)',
    'AGP $agp targets JDK $wanted. Point JAVA_HOME at a JDK $wanted install, '
        'or run `flutter config --jdk-dir <path>`.',
  );
}

_Result _checkPubGet() {
  return File('.dart_tool/package_config.json').existsSync()
      ? const _Result(_Status.ok, 'flutter pub get', 'dependencies resolved')
      : const _Result(
          _Status.fail,
          'flutter pub get',
          'not run yet',
          'Run `flutter pub get`.',
        );
}

_Result _checkCodegen() {
  final generated = _countUnder(
    'lib',
    (path) => path.endsWith('.g.dart') || path.endsWith('.freezed.dart'),
  );
  if (generated == 0) {
    return const _Result(
      _Status.fail,
      'build_runner output',
      'no generated files',
      'Run `dart run build_runner build --delete-conflicting-outputs`.',
    );
  }
  return _Result(
    _Status.ok,
    'build_runner output',
    '$generated generated file(s)',
  );
}

_Result _checkL10n() {
  final count = _countUnder(
    'lib/l10n/generated',
    (path) => path.endsWith('.dart'),
  );
  if (count == 0) {
    return const _Result(
      _Status.fail,
      'gen-l10n output',
      'lib/l10n/generated is empty',
      'Run `flutter gen-l10n`.',
    );
  }
  return _Result(_Status.ok, 'gen-l10n output', '$count localization file(s)');
}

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
  final value =
      (Process.runSync('git', [
                'config',
                '--get',
                'core.hooksPath',
              ]).stdout
              as String)
          .trim();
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

/// Xcode only exists on macOS, so it is reported as skipped (not failed)
/// everywhere else — the same command stays useful on Windows. iOS plugins
/// come in as Swift packages, so CocoaPods is not needed.
List<_Result> _checkAppleToolchain() {
  if (!Platform.isMacOS) {
    return const [
      _Result(_Status.skip, 'Xcode', 'skipped: not macOS'),
    ];
  }

  final xcode = _run('xcodebuild', ['-version']);

  return [
    if (xcode == null)
      const _Result(
        _Status.fail,
        'Xcode',
        'xcodebuild not found',
        'Install Xcode, then `sudo xcode-select -s '
            '/Applications/Xcode.app/Contents/Developer`.',
      )
    else
      _Result(
        _Status.ok,
        'Xcode',
        RegExp(r'Xcode (\d+\.\d+(?:\.\d+)?)').firstMatch(xcode)?.group(1) ??
            'installed',
      ),
  ];
}

/// Reads `.flutter-version`, or `null` when absent/empty.
String? _readFlutterVersionFile() {
  final file = File('.flutter-version');
  if (!file.existsSync()) return null;
  final value = file.readAsStringSync().trim();
  return value.isEmpty ? null : value;
}

/// Reads `tool/native_contract.json`, or `null` when unreadable.
Map<String, dynamic>? _readContract() {
  final file = File('tool/native_contract.json');
  if (!file.existsSync()) return null;
  try {
    final decoded = jsonDecode(file.readAsStringSync());
    return decoded is Map<String, dynamic> ? decoded : null;
  } on FormatException {
    return null;
  }
}

/// Number of files under [root] whose path satisfies [test].
int _countUnder(String root, bool Function(String path) test) {
  final dir = Directory(root);
  if (!dir.existsSync()) return 0;
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => test(file.path))
      .length;
}

/// Runs [exe] and returns its output, or `null` if it isn't on PATH or exits
/// non-zero. `runInShell` is required on Windows, where `flutter` and `dart`
/// are batch files rather than executables.
String? _run(String exe, List<String> args, {bool mergeStderr = false}) {
  try {
    final result = Process.runSync(exe, args, runInShell: true);
    if (result.exitCode != 0 && !mergeStderr) return null;
    final out = '${result.stdout}${mergeStderr ? result.stderr : ''}';
    return out.isEmpty ? null : out;
  } on ProcessException {
    return null;
  }
}
