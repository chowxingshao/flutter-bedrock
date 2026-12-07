import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_native_config.dart';

void main() {
  final contract =
      jsonDecode(File('tool/native_contract.json').readAsStringSync())
          as Map<String, dynamic>;
  final checks = nativeChecks(contract);
  final flavors = contract['flavors']! as Map<String, dynamic>;
  final prod = flavors['prod']! as Map<String, dynamic>;
  const pbxproj = 'ios/Runner.xcodeproj/project.pbxproj';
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

  test('the repository matches the contract', () {
    final report = evaluateNativeChecks(checks, read: readRepo);
    expect(report.missingFiles, isEmpty);
    expect(report.failures.map((f) => f.check.label), isEmpty);
  });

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

    test('count 0 passes with no match and fails on a match', () {
      final absent = check(r'v=(\w+)', count: 0);
      expect(run(absent, 'nothing').failures, isEmpty);
      expect(
        run(absent, 'v=a').failures.single.actual,
        '1 matches (expected 0)',
      );
    });
  });
}
