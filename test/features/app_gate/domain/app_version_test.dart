import 'package:flutter_bedrock/features/app_gate/domain/app_version.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses major.minor.patch', () {
    expect(AppVersion.tryParse('1.2.3'), const AppVersion(1, 2, 3));
    expect(AppVersion.tryParse(' 1.2.3 '), const AppVersion(1, 2, 3));
  });

  test('strips build and pre-release suffixes', () {
    expect(AppVersion.tryParse('1.2.0+5'), const AppVersion(1, 2, 0));
    expect(AppVersion.tryParse('1.2.0-beta.1'), const AppVersion(1, 2, 0));
  });

  test('rejects anything else', () {
    for (final raw in [null, '', '1.2', '1.2.3.4', 'a.b.c', 'v1.2.3', '1..3']) {
      expect(AppVersion.tryParse(raw), isNull, reason: '$raw');
    }
    expect(AppVersion.tryParse('99999999999999999999.0.0'), isNull);
  });

  test('compares numerically per part', () {
    expect(const AppVersion(1, 2, 9) < const AppVersion(1, 2, 10), isTrue);
    expect(const AppVersion(1, 10, 0) < const AppVersion(2, 0, 0), isTrue);
    expect(const AppVersion(2, 0, 0) < const AppVersion(1, 99, 99), isFalse);
    expect(const AppVersion(1, 2, 3) < const AppVersion(1, 2, 3), isFalse);
  });

  test('prints as major.minor.patch', () {
    expect('${const AppVersion(1, 2, 3)}', '1.2.3');
  });
}
