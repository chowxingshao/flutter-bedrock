import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Goldens are compared on Linux CI only (docs/testing.md). This guard keeps
// every golden test tagged and skipping elsewhere, so a Windows or macOS run
// never fails on OS text rendering and never writes non-Linux images.
void main() {
  final dartFiles = Directory('test')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList();

  String slash(File file) => file.path.replaceAll(r'\', '/');

  test('every golden test is tagged and skips off Linux', () {
    final goldenTests = dartFiles
        .where((file) => slash(file).endsWith('_golden_test.dart'))
        .toList();
    expect(goldenTests, isNotEmpty);
    for (final file in goldenTests) {
      final source = file.readAsStringSync();
      expect(source, contains("@Tags(['golden'])"), reason: slash(file));
      expect(source, contains('skip: goldenSkipReason'), reason: slash(file));
    }
  });

  test('only golden tests compare images', () {
    for (final file in dartFiles) {
      final path = slash(file);
      if (path.endsWith('_golden_test.dart') ||
          path.endsWith('test/goldens/golden_harness.dart') ||
          path.endsWith('test/tool/golden_gate_test.dart')) {
        continue;
      }
      expect(
        file.readAsStringSync(),
        isNot(contains('matchesGoldenFile(')),
        reason: '$path compares images but is not a *_golden_test.dart file',
      );
    }
  });

  test('the golden tag is declared', () {
    expect(File('dart_test.yaml').readAsStringSync(), contains('golden:'));
  });
}
