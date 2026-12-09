import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/app.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/analytics_fakes.dart';
import '../support/fakes.dart';
import '../support/pump_router.dart';

class _RecordingRemoteConfig implements RemoteConfig {
  _RecordingRemoteConfig({this.enabled = true});

  final calls = <String>[];
  final bool enabled;

  @override
  bool get isEnabled => enabled;

  @override
  T value<T extends Object>(ConfigKey<T> key) => key.defaultValue;

  @override
  Stream<Set<String>> get changes => const Stream.empty();

  @override
  Map<String, Object?> get values => const {};

  @override
  DateTime? get lastFetchedAt => null;

  @override
  Future<void> start() async => calls.add('start');

  @override
  Future<void> onResume() async => calls.add('resume');

  @override
  Future<void> refresh({bool force = false}) async => calls.add('refresh');
}

class _OffAnalytics extends RecordingAnalyticsService {
  @override
  bool get isEnabled => false;
}

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  testWidgets('analytics on: App reports screen views', (tester) async {
    final analytics = RecordingAnalyticsService();
    final router = await pumpRouter(
      tester,
      null,
      overrides: [analyticsProvider.overrideWithValue(analytics)],
    );
    expect(analytics.screens, ['/home']);
    router.go('/settings');
    await tester.pumpAndSettle();
    expect(analytics.screens, ['/home', '/settings']);
  });

  testWidgets('analytics and auth on: App keeps the user id in step', (
    tester,
  ) async {
    final analytics = RecordingAnalyticsService();
    final session = SessionManager(_MemoryStorage());
    await pumpRouter(
      tester,
      null,
      authEnabled: true,
      session: session,
      overrides: [analyticsProvider.overrideWithValue(analytics)],
    );
    await session.markAuthenticated(sessionToken: 'a', user: fakeUser);
    await tester.pumpAndSettle();
    expect(analytics.userIds.last, 'u1');
  });

  testWidgets('auth off: no user id is ever set', (tester) async {
    final analytics = RecordingAnalyticsService();
    await pumpRouter(
      tester,
      null,
      overrides: [analyticsProvider.overrideWithValue(analytics)],
    );
    expect(analytics.userIds, isEmpty);
  });

  testWidgets('remote config on: App starts it and refreshes on resume', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = await KeyValueStore.create();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) =>
              const AppScaffold(title: 'Probe', body: Text('probe')),
        ),
      ],
    );
    addTearDown(router.dispose);
    final config = _RecordingRemoteConfig();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(store),
          goRouterProvider.overrideWithValue(router),
          remoteConfigProvider.overrideWithValue(config),
        ],
        child: const App(),
      ),
    );
    await tester.pump();
    expect(config.calls, ['start']);

    [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ].forEach(tester.binding.handleAppLifecycleStateChanged);
    await tester.pump();
    expect(config.calls, ['start', 'resume']);
  });

  testWidgets('everything off: App starts and reports nothing', (tester) async {
    final analytics = _OffAnalytics();
    final config = _RecordingRemoteConfig(enabled: false);
    final router = await pumpRouter(
      tester,
      null,
      overrides: [
        analyticsProvider.overrideWithValue(analytics),
        remoteConfigProvider.overrideWithValue(config),
      ],
    );
    router.go('/settings');
    await tester.pumpAndSettle();
    expect(config.calls, isEmpty);
    expect(analytics.screens, isEmpty);
    expect(analytics.userIds, isEmpty);
  });
}
