import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('development defaults to mocks with optional services disabled', () {
    final env = Env.fromMap(Flavor.dev, const {});
    expect(env.apiMode, ApiMode.mock);
    expect(env.capabilities.push, isFalse);
    expect(env.capabilities.database, isFalse);
    expect(env.capabilities.biometrics, isFalse);
  });
  test('production rejects demo transport', () {
    expect(
      () => Env.fromMap(Flavor.prod, const {'API_MODE': 'mock'}),
      throwsFormatException,
    );
  });
  test('production requires a valid remote URL', () {
    expect(() => Env.fromMap(Flavor.prod, const {}), throwsFormatException);
    expect(
      () => Env.fromMap(Flavor.prod, const {
        'API_BASE_URL': 'https://api.example.com',
      }),
      returnsNormally,
    );
  });
  test('invalid booleans are rejected rather than silently disabled', () {
    expect(
      () => Env.fromMap(Flavor.dev, const {'ENABLE_PUSH': 'tru'}),
      throwsFormatException,
    );
  });
  test('crash reporting is off by default and parsed strictly', () {
    expect(
      Env.fromMap(Flavor.dev, const {}).capabilities.crashReporting,
      isFalse,
    );
    expect(
      Env.fromMap(Flavor.dev, const {
        'ENABLE_CRASH_REPORTING': 'true',
      }).capabilities.crashReporting,
      isTrue,
    );
    expect(
      () => Env.fromMap(Flavor.dev, const {'ENABLE_CRASH_REPORTING': 'yes'}),
      throwsFormatException,
    );
  });
}
