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
  final dev = flavors['dev']! as Map<String, dynamic>;
  final staging = flavors['staging']! as Map<String, dynamic>;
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
      read: editing(
        gradle,
        (t) => t.replaceFirst('"${dev['deepLinkScheme']}"', '"other"'),
      ),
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
    final failure = report.failures.first;
    expect(failure.check.label, 'prod applicationIdSuffix');
    expect(failure.actual, '.prod');
    expect(
      report.failures.map((f) => f.check.label),
      contains('prod has no applicationIdSuffix'),
    );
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
        (t) => t.replaceFirst('${staging['displayName']}', 'Other'),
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

  test('a Runner id without the suffix variable fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        pbxproj,
        // Any base id: the pattern survives setup_project renaming it.
        (t) => t.replaceFirst(
          RegExp(r'"[A-Za-z0-9.\-]+\$\(APP_ID_SUFFIX\)"'),
          'com.example.app',
        ),
      ),
    );
    final failure = report.failures.single;
    expect(failure.check.label, 'Runner bundle identifier suffix');
    expect(failure.actual, '');
  });

  test('a configuration based on the wrong xcconfig fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(pbxproj, (t) {
        final baseId = RegExp(
          r'([0-9A-F]{24}) /\* Debug\.xcconfig \*/ = \{isa = PBXFileReference',
        ).firstMatch(t)!.group(1)!;
        return t.replaceFirstMapped(
          RegExp(
            r'baseConfigurationReference = [0-9A-F]{24}( /\* Debug-dev\.xcconfig \*/;)',
          ),
          (m) => 'baseConfigurationReference = $baseId${m[1]}',
        );
      }),
    );
    expect(
      report.failures.map((f) => f.check.label),
      contains('Debug-dev base xcconfig'),
    );
  });

  test('an xcconfig including the wrong base fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        'ios/Flutter/Release-staging.xcconfig',
        (t) => t.replaceFirst(
          '#include "Release.xcconfig"',
          '#include "Debug.xcconfig"',
        ),
      ),
    );
    final failure = report.failures.single;
    expect(failure.check.label, 'Release-staging.xcconfig include');
    expect(failure.actual, 'Debug.xcconfig');
  });

  test('a Runner without the Firebase copy phase fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        pbxproj,
        (t) => t.replaceFirst(
          RegExp(r'\t+[0-9A-F]{24} /\* Copy Firebase config \*/,\r?\n'),
          '',
        ),
      ),
    );
    final failure = report.failures.single;
    expect(failure.check.label, 'Copy Firebase config phase');
    expect(failure.actual, '0 matches (expected 1)');
  });

  test('a literal iOS display name fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        'ios/Runner/Info.plist',
        (t) => t.replaceFirst(r'$(APP_DISPLAY_NAME)', 'Flutter Bedrock'),
      ),
    );
    final failure = report.failures.single;
    expect(failure.check.label, 'iOS display name');
    expect(failure.actual, 'Flutter Bedrock');
  });

  test('a literal iOS URL scheme fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        'ios/Runner/Info.plist',
        (t) => t.replaceFirst(r'$(DEEP_LINK_SCHEME)', 'bedrock'),
      ),
    );
    final failure = report.failures.single;
    expect(failure.check.label, 'iOS URL scheme');
    expect(failure.actual, 'bedrock');
  });

  test('a configuration list missing an entry fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(pbxproj, (t) {
        final list = RegExp(
          r'Build configuration list for PBXNativeTarget "Runner" \*/ = '
          r'\{[^)]*\)',
        ).firstMatch(t)!;
        final entry = RegExp(
          r'\t+[0-9A-F]{24} /\* Release-staging \*/,\r?\n',
        ).firstMatch(list.group(0)!)!;
        return t.replaceRange(
          list.start + entry.start,
          list.start + entry.end,
          '',
        );
      }),
    );
    final failure = report.failures.single;
    expect(failure.check.label, 'Runner configuration list');
    expect(failure.actual, '8 matches (expected 9)');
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

  test('prod gaining applicationIdSuffix after resValue also fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        gradle,
        (t) => t.replaceFirstMapped(
          RegExp(r'(create\("prod"\)\s*\{[^}]*?resValue\([^\r\n]*\)\r?\n)'),
          (m) => '${m[1]}            applicationIdSuffix = ".prod"\n',
        ),
      ),
    );
    final failure = report.failures.single;
    expect(failure.check.label, 'prod has no applicationIdSuffix');
    expect(failure.actual, '1 matches (expected 0)');
  });

  test('a drifted flavor App Links host in Gradle fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        gradle,
        (t) => t.replaceFirst('"${dev['linkHost']}"', '"other.example.com"'),
      ),
    );
    final failure = report.failures.single;
    expect(failure.check.label, 'dev App Links host');
    expect(failure.actual, 'other.example.com');
  });

  test('a literal scheme or host in the manifest fails', () {
    final scheme = evaluateNativeChecks(
      checks,
      read: editing(
        manifest,
        (t) => t.replaceFirst(
          r'android:scheme="${deepLinkScheme}"',
          'android:scheme="${dev['deepLinkScheme']}"',
        ),
      ),
    );
    expect(scheme.failures.single.check.label, 'Android deep-link scheme');
    expect(scheme.failures.single.actual, dev['deepLinkScheme']);
    final host = evaluateNativeChecks(
      checks,
      read: editing(
        manifest,
        (t) => t.replaceFirst(
          r'android:host="${linkHost}"',
          'android:host="${prod['linkHost']}"',
        ),
      ),
    );
    expect(host.failures.single.check.label, 'Android App Links host');
    expect(host.failures.single.actual, prod['linkHost']);
  });

  test('a missing generated icon file is reported', () {
    const androidIcon =
        'android/app/src/dev/res/mipmap-anydpi-v26/ic_launcher.xml';
    final iosIcon =
        'ios/Runner/Assets.xcassets/${staging['appIcon']}.appiconset/'
        'Contents.json';
    final report = evaluateNativeChecks(
      checks,
      read: (path) =>
          path == androidIcon || path == iosIcon ? null : readRepo(path),
    );
    expect(report.missingFiles, unorderedEquals([androidIcon, iosIcon]));
  });

  test('every xcconfig sets FLAVOR from APP_FLAVOR, and drifting fails', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        'ios/Flutter/Debug-prod.xcconfig',
        (t) => t.replaceFirst(
          RegExp(r'^FLAVOR = .*$', multiLine: true),
          'FLAVOR = dev',
        ),
      ),
    );
    final failure = report.failures.single;
    expect(failure.check.label, 'Debug-prod.xcconfig FLAVOR');
    expect(failure.actual, 'dev');
    final missing = evaluateNativeChecks(
      checks,
      read: editing(
        'ios/Flutter/Profile-dev.xcconfig',
        (t) => t.replaceFirst(RegExp(r'^FLAVOR = .*$', multiLine: true), ''),
      ),
    );
    expect(
      missing.failures.single.check.label,
      'Profile-dev.xcconfig FLAVOR',
    );
  });

  test('a stale comment next to the right file reference still passes', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        pbxproj,
        (t) => t.replaceFirstMapped(
          RegExp(r'(baseConfigurationReference = [0-9A-F]{24}) /\* [^*]+ \*/;'),
          (m) => '${m[1]} /* Debug.xcconfig */;',
        ),
      ),
    );
    expect(
      report.failures.map((f) => f.check.label),
      isNot(contains(endsWith('base xcconfig'))),
    );
  });

  test('the Firebase copy phase targets the built app wrapper', () {
    final report = evaluateNativeChecks(
      checks,
      read: editing(
        pbxproj,
        (t) => t.replaceFirst(
          r'${TARGET_BUILD_DIR}/${WRAPPER_NAME}/GoogleService-Info.plist',
          r'${BUILT_PRODUCTS_DIR}/${PRODUCT_NAME}.app/GoogleService-Info.plist',
        ),
      ),
    );
    final failure = report.failures.single;
    expect(failure.check.label, 'Copy Firebase config destination');
    expect(failure.actual, r'${BUILT_PRODUCTS_DIR}/${PRODUCT_NAME}.app');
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

    test('within scopes the pattern to the first block match', () {
      NativeCheck inBlock(String pattern, {int? count}) => NativeCheck(
        file: 'fixture',
        label: 'fixture value',
        pattern: RegExp(pattern),
        within: RegExp(r'\[a\][^\]]*\]'),
        expected: 'x',
        fix: 'fix it',
        count: count,
      );
      const text = '[a] v=x v=x ]\n[a] v=y ]';
      expect(run(inBlock(r'v=(\w+)', count: 2), text).failures, isEmpty);
      final failure = run(inBlock(r'v=(\w+)', count: 1), text).failures.single;
      expect(failure.actual, '2 matches (expected 1)');
      expect(failure.line, 1);
      // A value outside the block is not seen; a missing block counts 0.
      expect(run(inBlock(r'v=(\w+)'), '[a] v=x ]\nv=y').failures, isEmpty);
      expect(
        run(
          inBlock(r'v=(\w+)', count: 1),
          'no block v=x',
        ).failures.single.actual,
        '0 matches (expected 1)',
      );
    });

    test('within reports the line of a match inside a later block', () {
      final scoped = NativeCheck(
        file: 'fixture',
        label: 'fixture value',
        pattern: RegExp(r'v=(\w+)'),
        within: RegExp(r'\[b\][^\]]*\]'),
        expected: 'x',
        fix: 'fix it',
      );
      final failure = run(scoped, 'v=x\n[a] ]\n\n[b] v=z ]').failures.single;
      expect(failure.actual, 'z');
      expect(failure.line, 4);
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
