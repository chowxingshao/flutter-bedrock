import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_coverage.dart';

const _lcov = r'''
SF:lib/a.dart
DA:1,1
DA:2,0
DA:3,5
end_of_record
SF:lib/a.g.dart
DA:1,0
end_of_record
SF:C:\repo\lib\l10n\generated\app_localizations.dart
DA:1,0
end_of_record
SF:lib/b.freezed.dart
DA:1,0
DA:2,0
end_of_record
''';

void main() {
  test('generated sources are recognised on any path style', () {
    expect(isGeneratedSource('lib/core/storage/app_database.g.dart'), isTrue);
    expect(isGeneratedSource('lib/x.freezed.dart'), isTrue);
    expect(
      isGeneratedSource(r'C:\repo\lib\l10n\generated\app_localizations.dart'),
      isTrue,
    );
    expect(
      isGeneratedSource('/home/runner/work/x/lib/l10n/generated/a.dart'),
      isTrue,
    );
    expect(isGeneratedSource('lib/features/items/items_screen.dart'), isFalse);
  });

  test('summarizes handwritten lines only', () {
    final summary = summarizeLcov(_lcov);
    expect(summary.hit, 2);
    expect(summary.total, 3);
    expect(
      describeCoverage(summary),
      'Coverage: 66.7% (2/3 lines, generated code excluded)',
    );
  });

  test('the floor compares the unrounded percentage', () {
    final summary = summarizeLcov(_lcov); // 66.666…%
    expect(coverageExitCode(summary, null), 0);
    expect(coverageExitCode(summary, 66), 0);
    expect(coverageExitCode(summary, 66.7), 1);
    expect(coverageExitCode(const CoverageSummary(3, 4), 75), 0);
  });

  test('an empty report fails', () {
    expect(coverageExitCode(summarizeLcov(''), null), 1);
  });

  test('a missing file fails with a clear message', () {
    final out = StringBuffer();
    final err = StringBuffer();
    final code = checkCoverageFile(
      '${Directory.systemTemp.path}/bedrock-no-such-lcov.info',
      out: out,
      err: err,
    );
    expect(code, 1);
    expect(err.toString(), contains('flutter test --coverage'));
  });

  test('below the floor fails and says so', () {
    final dir = Directory.systemTemp.createTempSync('bedrock-coverage-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/lcov.info')..writeAsStringSync(_lcov);
    final out = StringBuffer();
    final err = StringBuffer();
    expect(checkCoverageFile(file.path, minimum: 75, out: out, err: err), 1);
    expect(out.toString(), contains('Coverage: 66.7%'));
    expect(err.toString(), contains('below the 75.0% floor'));
  });
}
