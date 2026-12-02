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
}
