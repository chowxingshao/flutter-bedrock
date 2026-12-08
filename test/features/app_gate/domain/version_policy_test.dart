import 'package:flutter_bedrock/features/app_gate/domain/app_version.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const valid = {
    'minimumVersion': '1.4.0',
    'recommendedVersion': '1.6.2',
    'maintenance': false,
    'storeUrl': 'https://play.google.com/store/apps/details?id=x',
  };

  test('parses a full response', () {
    final policy = VersionPolicy.fromJson(valid);
    expect(policy.minimum, const AppVersion(1, 4, 0));
    expect(policy.recommended, const AppVersion(1, 6, 2));
    expect(policy.maintenance, isFalse);
    expect(policy.storeUrl, Uri.parse(valid['storeUrl']! as String));
  });

  test('storeUrl is optional', () {
    final policy = VersionPolicy.fromJson({...valid}..remove('storeUrl'));
    expect(policy.storeUrl, isNull);
  });

  test('any missing or malformed field fails the whole response', () {
    final broken = <Map<String, dynamic>>[
      {...valid}..remove('minimumVersion'),
      {...valid}..remove('recommendedVersion'),
      {...valid}..remove('maintenance'),
      {...valid, 'minimumVersion': '1.4'},
      {...valid, 'recommendedVersion': 7},
      {...valid, 'maintenance': 'no'},
      {...valid, 'storeUrl': 42},
      {...valid, 'storeUrl': 'not a url'},
    ];
    for (final json in broken) {
      expect(
        () => VersionPolicy.fromJson(json),
        throwsFormatException,
        reason: '$json',
      );
    }
  });

  test('round-trips through toJson', () {
    final policy = VersionPolicy.fromJson(valid);
    final again = VersionPolicy.fromJson(policy.toJson());
    expect(again.minimum, policy.minimum);
    expect(again.recommended, policy.recommended);
    expect(again.maintenance, policy.maintenance);
    expect(again.storeUrl, policy.storeUrl);
  });
}
