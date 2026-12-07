import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_native_config.dart';

void main() {
  final contract =
      jsonDecode(File('tool/native_contract.json').readAsStringSync())
          as Map<String, dynamic>;
  final deepLinks = contract['deepLinks']! as Map<String, dynamic>;
  final scheme = deepLinks['scheme']! as String;
  final checks = nativeChecks(contract);
  const manifest = 'android/app/src/main/AndroidManifest.xml';
  const entitlements = 'ios/Runner/Runner.entitlements';

  String? readRepo(String path) {
    final file = File(path);
    return file.existsSync() ? file.readAsStringSync() : null;
  }

  test('the repository matches the contract', () {
    final report = evaluateNativeChecks(checks, read: readRepo);
    expect(report.missingFiles, isEmpty);
    expect(report.failures.map((f) => f.check.label), isEmpty);
  });

  test('a drifted deep-link scheme fails with its line', () {
    final report = evaluateNativeChecks(
      checks,
      read: (path) {
        final text = readRepo(path);
        return path == manifest
            ? text!.replaceFirst(
                'android:scheme="$scheme"',
                'android:scheme="other"',
              )
            : text;
      },
    );
    final failure = report.failures.single;
    expect(failure.check.label, 'Android deep-link scheme');
    expect(failure.actual, 'other');
    expect(failure.line, greaterThan(0));
  });

  test('Universal Links are checked only once Runner.entitlements exists', () {
    expect(
      evaluateNativeChecks(
        checks,
        read: (path) => path == entitlements ? null : readRepo(path),
      ).failures,
      isEmpty,
    );
    final report = evaluateNativeChecks(
      checks,
      read: (path) => path == entitlements
          ? '<array><string>applinks:wrong.example</string></array>'
          : readRepo(path),
    );
    expect(report.failures.single.actual, 'wrong.example');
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
