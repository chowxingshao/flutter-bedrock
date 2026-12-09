import 'package:dio/dio.dart';
import 'package:flutter_bedrock/app/composition/debug_composition.dart';
import 'package:flutter_bedrock/app/composition/product_services.dart';
import 'package:flutter_bedrock/core/analytics/analytics_event.dart';
import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:flutter_bedrock/core/analytics/analytics_sink.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config_source.dart';
import 'package:flutter_bedrock/core/review/review_prompter.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/debug/recording_analytics_sink.dart' as debug;
import 'package:flutter_bedrock/demo/mock_remote_config_source.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/analytics_fakes.dart';
import '../../support/remote_config_fakes.dart';
import '../../support/review_fakes.dart';

const _allOn = {
  'ENABLE_ANALYTICS': 'true',
  'ANALYTICS_CONSENT_DEFAULT': 'true',
  'ENABLE_REMOTE_CONFIG': 'true',
  'ENABLE_IN_APP_REVIEW': 'true',
};

void main() {
  late KeyValueStore store;
  late AppLogger logger;
  late BaseApi api;
  late int sinkCalls;
  late int sourceCalls;
  late FakeReviewPlatform platform;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await KeyValueStore.create();
    logger = quietLogger();
    api = BaseApi(Dio());
    sinkCalls = 0;
    sourceCalls = 0;
    platform = FakeReviewPlatform();
  });

  tearDown(getIt.reset);

  Future<void> register(
    Env env, {
    Future<List<AnalyticsSink>> Function(Env env)? sinks,
    RemoteConfigSource? Function(Env env, BaseApi api)? source,
  }) => registerProductServices(
    env: env,
    logger: logger,
    store: store,
    api: api,
    sinkFactory:
        sinks ??
        (_) async {
          sinkCalls++;
          return const [];
        },
    sourceFactory:
        source ??
        (_, _) {
          sourceCalls++;
          return null;
        },
    reviewPlatform: platform,
  );

  test('all off: no factory runs, nothing is registered or stored', () async {
    await register(Env.fromMap(Flavor.dev, const {}));
    expect(sinkCalls, 0);
    expect(sourceCalls, 0);
    expect(getIt.isRegistered<AnalyticsService>(), isFalse);
    expect(getIt.isRegistered<RemoteConfig>(), isFalse);
    expect(getIt.isRegistered<ReviewPrompter>(), isFalse);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    expect(platform.availabilityChecks, 0);
  });

  test(
    'analytics on: factory sinks plus the debug sink outside prod',
    () async {
      final sink = RecordingAnalyticsSink();
      await register(
        Env.fromMap(Flavor.dev, _allOn),
        sinks: (_) async => [sink],
      );
      getIt<AnalyticsService>().log(const AnalyticsEvent('demo_event'));
      await Future<void>.delayed(Duration.zero);
      expect(sink.calls, ['collection true', 'event demo_event {}']);
      expect(logText(logger), contains('analytics: demo_event'));
    },
  );

  test('analytics on: the debug recorder gets scrubbed events', () async {
    final env = Env.fromMap(Flavor.dev, _allOn);
    registerDebugTools(env);
    await register(env, sinks: (_) async => const []);
    getIt<AnalyticsService>().log(
      const AnalyticsEvent('demo_event', {'email': 'a@b.com', 'plan': 'pro'}),
    );
    await Future<void>.delayed(Duration.zero);
    final events = getIt<debug.RecordingAnalyticsSink>().events;
    final params = events.firstWhere((e) => e.name == 'demo_event').params;
    expect(params, isNot(contains('email')));
    expect(params['plan'], 'pro');
  });

  test(
    'analytics in prod: no debug sink, and a notice without sinks',
    () async {
      await register(
        Env.fromMap(Flavor.prod, const {
          'API_BASE_URL': 'https://api.example.com',
          ..._allOn,
        }),
      );
      getIt<AnalyticsService>().log(const AnalyticsEvent('demo_event'));
      await Future<void>.delayed(Duration.zero);
      final text = logText(logger);
      expect(text, isNot(contains('analytics: demo_event')));
      expect(text, contains('no AnalyticsSink is registered'));
    },
  );

  test('a throwing sink factory leaves analytics off and logs', () async {
    await register(
      Env.fromMap(Flavor.dev, _allOn),
      sinks: (_) async => throw StateError('sdk broken'),
    );
    expect(getIt.isRegistered<AnalyticsService>(), isFalse);
    expect(logText(logger), contains('Analytics setup failed'));
  });

  test(
    'remote config on: serves the factory source through the cache',
    () async {
      final source = FakeConfigSource()..next = {'flag': true};
      await register(Env.fromMap(Flavor.dev, _allOn), source: (_, _) => source);
      final config = getIt<RemoteConfig>();
      expect(config, isA<CachedRemoteConfig>());
      await config.start();
      expect(config.value(const ConfigKey<bool>('flag', false)), isTrue);
    },
  );

  test('a throwing source factory leaves remote config off and logs', () async {
    await register(
      Env.fromMap(Flavor.dev, _allOn),
      source: (_, _) => throw StateError('sdk broken'),
    );
    expect(getIt.isRegistered<RemoteConfig>(), isFalse);
    expect(logText(logger), contains('Remote config setup failed'));
  });

  test('the default source is the demo one in mock mode only', () {
    expect(
      buildRemoteConfigSource(Env.fromMap(Flavor.dev, const {}), api),
      isA<MockRemoteConfigSource>(),
    );
    expect(
      buildRemoteConfigSource(
        Env.fromMap(Flavor.dev, const {
          'API_MODE': 'remote',
          'API_BASE_URL': 'https://api.example.com',
        }),
        api,
      ),
      isNull,
    );
  });

  test('review on: a policy prompter that records first launch', () async {
    await register(Env.fromMap(Flavor.dev, _allOn));
    expect(getIt<ReviewPrompter>(), isA<PolicyReviewPrompter>());
    expect(store.getString(PrefKeys.reviewFirstSeen), isNotNull);
  });
}
