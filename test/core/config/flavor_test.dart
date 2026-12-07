import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Flavor.fromAppFlavor', () {
    test('maps each native flavor name', () {
      expect(Flavor.fromAppFlavor('dev'), Flavor.dev);
      expect(Flavor.fromAppFlavor('staging'), Flavor.staging);
      expect(Flavor.fromAppFlavor('prod'), Flavor.prod);
    });

    test('refuses a build without a flavor instead of guessing dev', () {
      expect(
        () => Flavor.fromAppFlavor(null),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(contains('(none)'), contains('--flavor')),
          ),
        ),
      );
    });

    test('refuses an unknown flavor name', () {
      expect(
        () => Flavor.fromAppFlavor('stg'),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('"stg"'),
          ),
        ),
      );
    });
  });
}
