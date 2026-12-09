import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/config/app_info.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/debug/debug_providers.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:flutter_bedrock/debug/panels/environment_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/pump_debug_panel.dart';

void main() {
  Future<void> pumpEnv(
    WidgetTester tester, {
    required Map<String, String> values,
    Map<String, Object> prefs = const {},
    Map<String, String>? running,
    double textScale = 1,
    ThemeMode themeMode = ThemeMode.light,
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    final store = await KeyValueStore.create();
    await pumpDebugPanel(
      tester,
      const EnvironmentPanel(),
      textScale: textScale,
      themeMode: themeMode,
      overrides: [
        envProvider.overrideWithValue(
          Env.fromMap(Flavor.dev, running ?? values),
        ),
        envFileValuesProvider.overrideWithValue(values),
        keyValueStoreProvider.overrideWithValue(store),
        appInfoProvider.overrideWithValue(
          const AppInfo(version: '1.2.3', buildNumber: '45'),
        ),
      ],
    );
  }

  testWidgets('shows flavor, mode, URL and every capability', (tester) async {
    await pumpEnv(tester, values: const {'ENABLE_AUTH': 'true'});
    expect(find.text('DEV'), findsOneWidget);
    expect(find.text('mock'), findsWidgets);
    expect(find.text('https://mock.bedrock.invalid'), findsOneWidget);
    for (final flag in [
      'ENABLE_AUTH',
      'ENABLE_PUSH',
      'ENABLE_BIOMETRICS',
      'ENABLE_DATABASE',
      'ENABLE_MEDIA',
      'ENABLE_CRASH_REPORTING',
      'ENABLE_APP_GATES',
      'ENABLE_REACHABILITY_CHECK',
      'ENABLE_ANALYTICS',
      'ENABLE_REMOTE_CONFIG',
      'ENABLE_IN_APP_REVIEW',
      'ENABLE_PRIVACY_SCREEN',
      'ENABLE_CERT_PINNING',
    ]) {
      await tester.scrollUntilVisible(find.text(flag), 200);
      expect(find.text(flag), findsOneWidget);
    }
  });

  testWidgets('never shows env values outside its fixed list', (tester) async {
    await pumpEnv(
      tester,
      values: const {'SOME_API_KEY': 'sk_live_SECRET_VALUE'},
    );
    expect(find.textContaining('SECRET_VALUE'), findsNothing);
    expect(find.textContaining('SOME_API_KEY'), findsNothing);
  });

  testWidgets('a stored override shows the next-launch banner', (tester) async {
    await pumpEnv(
      tester,
      values: const {'REMOTE_API_BASE_URL': 'https://api.example.com'},
      prefs: {DebugPrefKeys.apiMode: 'remote'},
    );
    expect(find.textContaining('Next launch: remote'), findsOneWidget);
  });

  const remoteRunning = {
    'API_MODE': 'remote',
    'API_BASE_URL': 'https://api.example.com',
    'ENABLE_AUTH': 'false',
  };
  const mockFile = {
    'API_MODE': 'mock',
    'REMOTE_API_BASE_URL': 'https://api.example.com',
    'ENABLE_AUTH': 'false',
  };

  testWidgets('an override equal to the running mode shows it as active', (
    tester,
  ) async {
    await pumpEnv(
      tester,
      values: mockFile,
      running: remoteRunning,
      prefs: {DebugPrefKeys.apiMode: 'remote'},
    );
    expect(find.text('API mode override active: remote.'), findsOneWidget);
    expect(find.textContaining('Next launch'), findsNothing);
  });

  testWidgets('a next launch differing from running shows with no key', (
    tester,
  ) async {
    await pumpEnv(tester, values: mockFile, running: remoteRunning);
    expect(
      find.text('Next launch: mock. Close and reopen the app.'),
      findsOneWidget,
    );
  });

  testWidgets('no banner when the next launch matches the running mode', (
    tester,
  ) async {
    await pumpEnv(tester, values: mockFile);
    expect(find.textContaining('Next launch'), findsNothing);
    expect(find.textContaining('override active'), findsNothing);
  });

  testWidgets('2x text in dark mode does not overflow', (tester) async {
    await pumpEnv(
      tester,
      values: const {},
      textScale: 2,
      themeMode: ThemeMode.dark,
    );
    expect(tester.takeException(), isNull);
  });
}
