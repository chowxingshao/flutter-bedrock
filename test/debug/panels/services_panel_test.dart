import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/debug/debug_providers.dart';
import 'package:flutter_bedrock/debug/panels/services_panel.dart';
import 'package:flutter_bedrock/debug/pin_mismatch_log.dart';
import 'package:flutter_bedrock/debug/recording_analytics_sink.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/app_gate_fakes.dart';
import '../../support/fakes.dart';
import '../support/pump_debug_panel.dart';
import '../support/services_overrides.dart';

void main() {
  Future<KeyValueStore> store([Map<String, Object> prefs = const {}]) async {
    SharedPreferences.setMockInitialValues(prefs);
    return KeyValueStore.create();
  }

  Finder text(String value) => find.text(value);

  testWidgets('all services off: only Connectivity and Privacy show', (
    tester,
  ) async {
    await pumpDebugPanel(tester, const ServicesPanel());
    expect(text('Connectivity'), findsOneWidget);
    expect(text('Online'), findsOneWidget);
    for (final title in [
      'App gate',
      'Remote config',
      'Analytics',
      'Review',
      'Certificate pinning',
    ]) {
      expect(text(title), findsNothing);
    }
    expect(text('Privacy screen'), findsOneWidget);
    expect(text('off'), findsOneWidget);
  });

  testWidgets('app gate card shows the gate and the last check', (
    tester,
  ) async {
    final fixed = DateTime(2026, 12, 9, 11, 30, 15);
    await pumpDebugPanel(
      tester,
      const ServicesPanel(),
      overrides: [
        keyValueStoreProvider.overrideWithValue(await store()),
        ...gateOverrides(
          repository: FakePolicyRepository(
            Success(policy(maintenance: true)),
          ),
          clock: () => fixed,
        ),
      ],
    );
    expect(text('App gate'), findsOneWidget);
    expect(text('maintenance'), findsOneWidget);
    expect(text('Last checked'), findsOneWidget);
    expect(text('2026-12-09 11:30:15'), findsOneWidget);
  });

  testWidgets('connectivity card shows the reachability snapshot', (
    tester,
  ) async {
    final service = ReachabilityConnectivityService(
      interface: FakeInterface(),
      probe: () async => false,
      backoff: const [Duration(hours: 1)],
    );
    addTearDown(service.dispose);
    await tester.runAsync(service.isOnline);
    await pumpDebugPanel(
      tester,
      const ServicesPanel(),
      overrides: [connectivityServiceProvider.overrideWithValue(service)],
    );
    expect(text('Interface up'), findsOneWidget);
    expect(text('Reachable'), findsOneWidget);
    expect(text('Backoff step'), findsOneWidget);
    expect(text('1'), findsOneWidget);
    expect(text('Refresh'), findsOneWidget);
  });

  testWidgets('remote config card lists the values', (tester) async {
    SharedPreferences.setMockInitialValues({
      PrefKeys.remoteConfigValues: jsonEncode({'items.create_enabled': false}),
    });
    final kv = await KeyValueStore.create();
    final config = CachedRemoteConfig(store: kv, logger: fakeLogger);
    await pumpDebugPanel(
      tester,
      const ServicesPanel(),
      overrides: [remoteConfigProvider.overrideWithValue(config)],
    );
    expect(text('Remote config'), findsOneWidget);
    expect(text('items.create_enabled'), findsOneWidget);
    expect(text('false'), findsOneWidget);
  });

  testWidgets('analytics card lists recorded events newest first', (
    tester,
  ) async {
    final recorder = RecordingAnalyticsSink();
    await recorder.logEvent('item_created', {'source': 'list'});
    await recorder.logScreenView('/home');
    await pumpDebugPanel(
      tester,
      const ServicesPanel(),
      overrides: [
        analyticsProvider.overrideWithValue(EnabledAnalytics()),
        recordingAnalyticsSinkProvider.overrideWithValue(recorder),
      ],
    );
    expect(text('Analytics'), findsOneWidget);
    expect(text('Consent'), findsOneWidget);
    expect(
      tester.getTopLeft(text('screen_view')).dy,
      lessThan(tester.getTopLeft(text('item_created')).dy),
    );
    expect(find.textContaining('source: list'), findsOneWidget);
  });

  testWidgets('review card shows the stored state', (tester) async {
    final kv = await store({
      PrefKeys.reviewFirstSeen: DateTime.utc(2026).toIso8601String(),
      PrefKeys.reviewSignificantEvents: 2,
    });
    await pumpDebugPanel(
      tester,
      const ServicesPanel(),
      overrides: [
        reviewPrompterProvider.overrideWithValue(const EnabledReviewPrompter()),
        keyValueStoreProvider.overrideWithValue(kv),
        envProvider.overrideWithValue(Env.fromMap(Flavor.dev, const {})),
      ],
    );
    expect(text('Review'), findsOneWidget);
    expect(text('Significant events'), findsOneWidget);
    expect(text('2'), findsOneWidget);
    expect(text('Eligible now'), findsOneWidget);
    // Two events of the three needed: not eligible.
    expect(text('no'), findsWidgets);
  });

  testWidgets('pinning card shows counts and mismatches, never the pins', (
    tester,
  ) async {
    final log = PinMismatchLog()
      ..record(host: 'api.example.com', receivedPin: 'received-pin-value');
    await pumpDebugPanel(
      tester,
      const ServicesPanel(),
      overrides: [
        envProvider.overrideWithValue(
          Env.fromMap(Flavor.dev, {
            'ENABLE_CERT_PINNING': 'true',
            'CERT_PINS': 'api.example.com:$testPin1,$testPin2',
            'API_MODE': 'mock',
          }),
        ),
        pinMismatchLogProvider.overrideWithValue(log),
      ],
    );
    expect(text('Certificate pinning'), findsOneWidget);
    expect(text('enforced'), findsOneWidget);
    expect(text('2 pins'), findsOneWidget);
    expect(text('api.example.com'), findsWidgets);
    expect(find.textContaining('received-pin-value'), findsOneWidget);
    expect(find.textContaining(testPin1), findsNothing);
    expect(find.textContaining(testPin2), findsNothing);
  });

  testWidgets('everything on at 2x text in dark mode does not throw', (
    tester,
  ) async {
    final recorder = RecordingAnalyticsSink();
    await recorder.logEvent('item_created', {'source': 'list'});
    final log = PinMismatchLog()
      ..record(host: 'api.example.com', receivedPin: testPin1);
    final kv = await store({PrefKeys.reviewSignificantEvents: 1});
    await pumpDebugPanel(
      tester,
      const ServicesPanel(),
      themeMode: ThemeMode.dark,
      textScale: 2,
      overrides: [
        keyValueStoreProvider.overrideWithValue(kv),
        ...gateOverrides(
          repository: FakePolicyRepository(Success(policy())),
        ),
        analyticsProvider.overrideWithValue(EnabledAnalytics()),
        recordingAnalyticsSinkProvider.overrideWithValue(recorder),
        reviewPrompterProvider.overrideWithValue(const EnabledReviewPrompter()),
        remoteConfigProvider.overrideWithValue(
          CachedRemoteConfig(store: kv, logger: fakeLogger),
        ),
        pinMismatchLogProvider.overrideWithValue(log),
        envProvider.overrideWithValue(
          Env.fromMap(Flavor.dev, {
            'ENABLE_CERT_PINNING': 'true',
            'CERT_PINS': 'api.example.com:$testPin1,$testPin2',
            'CERT_PINS_EXPIRE': '2099-01-01',
            'API_MODE': 'mock',
          }),
        ),
      ],
    );
    expect(tester.takeException(), isNull);
  });
}
