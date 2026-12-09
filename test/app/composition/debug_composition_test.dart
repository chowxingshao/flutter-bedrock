import 'package:flutter_bedrock/app/composition/debug_composition.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/debug/pin_mismatch_log.dart';
import 'package:flutter_bedrock/debug/recording_analytics_sink.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(getIt.reset);

  test('registers the debug services for a dev Env, once', () {
    final env = Env.fromMap(Flavor.dev, const {});
    registerDebugTools(env);
    registerDebugTools(env);
    expect(getIt.isRegistered<RecordingAnalyticsSink>(), isTrue);
    expect(getIt.isRegistered<PinMismatchLog>(), isTrue);
  });

  test('registers nothing for a prod Env', () {
    registerDebugTools(
      Env.fromMap(Flavor.prod, const {
        'API_BASE_URL': 'https://api.example.com',
      }),
    );
    expect(getIt.isRegistered<RecordingAnalyticsSink>(), isFalse);
    expect(getIt.isRegistered<PinMismatchLog>(), isFalse);
  });
}
