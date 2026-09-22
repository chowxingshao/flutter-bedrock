// Report: what will a release build actually produce on this machine?
//
// This template is deliberately buildable with zero secrets configured — a
// fresh clone produces a working app. The cost of that is a trap: with no
// `android/key.properties`, `flutter build appbundle --release` still
// succeeds, but the AAB is DEBUG-SIGNED and Play rejects it hours later,
// after the release is already tagged. This script makes that state visible
// before the build instead of after the upload.
//
// It only ever checks whether a file EXISTS. It never reads, prints, or logs
// the contents of `key.properties`, a keystore, or a provisioning profile —
// those hold passwords and private keys.
//
// Usage:
//   dart run tool/check_release_readiness.dart            # report, exit 0
//   dart run tool/check_release_readiness.dart --strict   # exit 1 when not
//                                                         # release-ready
//   dart run tool/check_release_readiness.dart --platform=android
//
// `--strict` is what the release workflow runs, so a tag can never silently
// ship a debug-signed artifact. Without it the script is report-only and is
// safe to run on any PR.
import 'dart:io';

/// How much a missing item matters when `--strict` is on.
enum _Severity {
  /// Publishing is impossible without it.
  blocking,

  /// Ships, but degraded (e.g. no push).
  optional,
}

/// One thing a release build needs, and what happens when it is absent.
class _Requirement {
  const _Requirement({
    required this.path,
    required this.label,
    required this.severity,
    required this.whenPresent,
    required this.whenAbsent,
    required this.howToProvide,
  });

  /// Repo-relative path whose existence is the whole check.
  final String path;
  final String label;
  final _Severity severity;

  /// What the release build does when the file is there.
  final String whenPresent;

  /// What it does when it isn't.
  final String whenAbsent;

  /// How to supply it, locally and in CI.
  final String howToProvide;

  bool get exists => File(path).existsSync();
}

const _android = 'android';
const _ios = 'ios';

void main(List<String> args) {
  final strict = args.contains('--strict');
  final platform = args
      .firstWhere((a) => a.startsWith('--platform='), orElse: () => '')
      .replaceFirst('--platform=', '');
  if (platform.isNotEmpty && platform != _android && platform != _ios) {
    stderr.writeln(
      'check_release_readiness: --platform must be "android" or "ios".',
    );
    exit(2);
  }

  stdout
    ..writeln('check_release_readiness: what a release build will produce')
    ..writeln('  version (pubspec.yaml): ${_pubspecVersion() ?? 'unreadable'}')
    ..writeln();

  final blocking = <_Requirement>[];
  final groups = <String, List<_Requirement>>{
    _android: _androidRequirements,
    _ios: _iosRequirements,
  };

  for (final entry in groups.entries) {
    if (platform.isNotEmpty && platform != entry.key) continue;
    stdout.writeln(entry.key.toUpperCase());
    for (final req in entry.value) {
      final present = req.exists;
      final mark = present
          ? '  OK  '
          : (req.severity == _Severity.blocking ? ' MISS ' : ' none ');
      stdout
        ..writeln('$mark ${req.label.padRight(26)} ${req.path}')
        ..writeln('${' ' * 7}${present ? req.whenPresent : req.whenAbsent}');
      if (!present) {
        stdout.writeln('${' ' * 7}supply: ${req.howToProvide}');
        if (req.severity == _Severity.blocking) blocking.add(req);
      }
    }
    stdout.writeln();
  }

  if (blocking.isEmpty) {
    stdout.writeln(
      'Release-ready: signed, publishable artifacts can be produced.',
    );
    exit(0);
  }

  final summary = StringBuffer()
    ..writeln(
      'NOT release-ready: ${blocking.length} blocking item(s) missing.',
    );
  for (final req in blocking) {
    summary.writeln('  - ${req.label} (${req.path})');
  }
  summary.writeln(
    'A build will still SUCCEED, but the artifact cannot be published. See '
    'docs/15-ci-cd.md.',
  );

  if (strict) {
    stderr.write(summary);
    exit(1);
  }
  stdout
    ..write(summary)
    ..writeln(
      '\n(report-only: pass --strict to make this an error, as the release '
      'workflow does)',
    );
  exit(0);
}

final _androidRequirements = <_Requirement>[
  const _Requirement(
    path: 'android/key.properties',
    label: 'release signing config',
    severity: _Severity.blocking,
    whenPresent: 'release builds are signed with your upload key.',
    whenAbsent:
        'release builds fall back to the DEBUG keystore. Play will '
        'reject the artifact.',
    howToProvide:
        'cp android/key.properties.example android/key.properties '
        '(CI: the ANDROID_KEYSTORE_* secrets).',
  ),
  const _Requirement(
    path: 'android/app/upload-keystore.jks',
    label: 'upload keystore',
    severity: _Severity.blocking,
    whenPresent: 'the keystore key.properties points at is present.',
    whenAbsent: 'there is no keystore to sign with.',
    howToProvide:
        'keytool -genkey -v -keystore '
        'android/app/upload-keystore.jks -keyalg RSA -keysize 2048 '
        '-validity 10000 -alias upload',
  ),
  const _Requirement(
    path: 'android/app/google-services.json',
    label: 'Firebase / push config',
    severity: _Severity.optional,
    whenPresent: 'Firebase initializes; push can be enabled.',
    whenAbsent:
        'push is off. bootstrap.dart catches the init failure, so the '
        'app runs normally.',
    howToProvide: 'Download it from the Firebase console (git-ignored).',
  ),
];

final _iosRequirements = <_Requirement>[
  const _Requirement(
    path: 'ios/Flutter/Signing.xcconfig',
    label: 'signing xcconfig',
    severity: _Severity.blocking,
    whenPresent: 'DEVELOPMENT_TEAM is set; device and archive builds sign.',
    whenAbsent: 'only simulator and --no-codesign builds work.',
    howToProvide:
        'cp ios/Flutter/Signing.example.xcconfig '
        'ios/Flutter/Signing.xcconfig (CI: the IOS_* secrets).',
  ),
  const _Requirement(
    path: 'ios/ExportOptions.plist',
    label: 'IPA export options',
    severity: _Severity.blocking,
    whenPresent: 'flutter build ipa can export a distributable archive.',
    whenAbsent: 'the archive builds but cannot be exported to an .ipa.',
    howToProvide:
        'cp ios/ExportOptions.plist.example '
        'ios/ExportOptions.plist and set teamID.',
  ),
  const _Requirement(
    path: 'ios/Podfile.lock',
    label: 'pod lockfile',
    severity: _Severity.optional,
    whenPresent: 'pod versions are reproducible across machines and CI.',
    whenAbsent:
        'every build re-resolves pods; an upstream release can break '
        'a build that passed an hour ago.',
    howToProvide: 'Run `cd ios && pod install` on macOS, then commit it.',
  ),
  const _Requirement(
    path: 'ios/Runner/GoogleService-Info.plist',
    label: 'Firebase / push config',
    severity: _Severity.optional,
    whenPresent: 'Firebase initializes; push can be enabled.',
    whenAbsent:
        'push is off. bootstrap.dart catches the init failure, so the '
        'app runs normally.',
    howToProvide: 'Download it from the Firebase console (git-ignored).',
  ),
];

/// The `version:` line from pubspec.yaml (e.g. `1.0.0+1`), or `null`.
String? _pubspecVersion() {
  final file = File('pubspec.yaml');
  if (!file.existsSync()) return null;
  return RegExp(
    r'^version:\s*(\S+)\s*$',
    multiLine: true,
  ).firstMatch(file.readAsStringSync())?.group(1);
}
