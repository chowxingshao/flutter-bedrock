import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/app/screens/settings_screen.dart';
import 'package:flutter_bedrock/core/config/app_info.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/network/connectivity/connectivity_service.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/core/store/store_launcher.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_switch.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/analytics_fakes.dart';
import '../../support/app_gate_fakes.dart';
import '../../support/pump_app.dart';
import '../../support/review_fakes.dart';

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

class _RecordingRemoteConfig implements RemoteConfig {
  final calls = <String>[];

  @override
  bool get isEnabled => true;

  @override
  T value<T extends Object>(ConfigKey<T> key) => key.defaultValue;

  @override
  Stream<Set<String>> get changes => const Stream.empty();

  @override
  Map<String, Object?> get values => const {};

  @override
  DateTime? get lastFetchedAt => null;

  @override
  Future<void> start() async {}

  @override
  Future<void> onResume() async {}

  @override
  Future<void> refresh({bool force = false}) async =>
      calls.add('refresh force=$force');
}

Finder _switchLabelled(String label) => find.descendant(
  of: find.widgetWithText(AppSwitch, label),
  matching: find.byType(Switch),
);

void main() {
  const offline =
      "Signed in. Your account details will load when you're back online.";

  Future<SessionManager> pump(
    WidgetTester tester, {
    CurrentUser? user,
    MockBackend? backend,
    double textScale = 1,
    AppInfo? info,
    List<Override> extra = const [],
  }) async {
    SharedPreferences.setMockInitialValues({});
    final store = await KeyValueStore.create();
    final session = SessionManager(_MemoryStorage());
    await session.markAuthenticated(sessionToken: 'a', user: user);
    await pumpApp(
      tester,
      MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
        child: const SettingsScreen(),
      ),
      surfaceSize: const Size(400, 1200),
      overrides: [
        keyValueStoreProvider.overrideWithValue(store),
        sessionManagerProvider.overrideWithValue(session),
        authEnabledProvider.overrideWithValue(true),
        mockBackendProvider.overrideWithValue(backend),
        if (info != null) appInfoProvider.overrideWithValue(info),
        ...extra,
      ],
    );
    return session;
  }

  testWidgets('signed in with an unknown user: offline text and Sign out', (
    tester,
  ) async {
    await pump(tester, textScale: 2);
    expect(find.text(offline), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('signed in with a known user: no offline text', (tester) async {
    await pump(
      tester,
      user: const CurrentUser(id: '1', displayName: 'Ana'),
    );
    expect(find.text(offline), findsNothing);
    expect(find.text('Sign out'), findsOneWidget);
  });

  testWidgets('shows the installed version and build', (tester) async {
    await pump(
      tester,
      info: const AppInfo(version: '1.2.3', buildNumber: '45'),
    );
    expect(find.text('Version 1.2.3 (45)'), findsOneWidget);
  });

  testWidgets('an unknown version says so', (tester) async {
    await pump(tester);
    expect(find.text('Version unavailable'), findsOneWidget);
  });

  testWidgets('Share usage data shows only with analytics on', (tester) async {
    await pump(tester);
    expect(find.text('Share usage data'), findsNothing);
  });

  testWidgets('Share usage data turns consent off and on', (tester) async {
    final analytics = RecordingAnalyticsService();
    await pump(
      tester,
      extra: [analyticsProvider.overrideWithValue(analytics)],
    );
    expect(find.text('Share usage data'), findsOneWidget);
    expect(
      find.text(
        'Usage statistics (never your name or email) help improve the app.',
      ),
      findsOneWidget,
    );
    final toggle = _switchLabelled('Share usage data');
    expect(tester.widget<Switch>(toggle).value, isTrue);

    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(analytics.consented, isFalse);
    expect(tester.widget<Switch>(toggle).value, isFalse);
  });

  testWidgets('Rate this app opens the store link, never the prompt', (
    tester,
  ) async {
    final review = RecordingReviewPrompter();
    final launched = <Uri>[];
    final url = Uri.parse('https://play.google.com/store/apps/details?id=x');
    await pump(
      tester,
      extra: [
        reviewPrompterProvider.overrideWithValue(review),
        appStoreUrlProvider.overrideWithValue(url),
        storeLauncherProvider.overrideWithValue(
          (uri) async => launched.add(uri),
        ),
      ],
    );
    await tester.ensureVisible(find.text('Rate this app'));
    await tester.tap(find.text('Rate this app'));
    await tester.pump();
    expect(launched, [url]);
    expect(review.calls, isEmpty);
  });

  testWidgets('Rate this app needs review on and a store link', (
    tester,
  ) async {
    await pump(
      tester,
      extra: [
        reviewPrompterProvider.overrideWithValue(RecordingReviewPrompter()),
      ],
    );
    expect(find.text('Rate this app'), findsNothing);
  });

  testWidgets('Rate this app is hidden with review off', (tester) async {
    await pump(
      tester,
      extra: [
        appStoreUrlProvider.overrideWithValue(Uri.parse('https://x.test/a')),
      ],
    );
    expect(find.text('Rate this app'), findsNothing);
  });

  testWidgets('no Dev: controls on Settings in mock mode with services on', (
    tester,
  ) async {
    final adapter = MockDioAdapter(MockBackend());
    final reachability = ReachabilityConnectivityService(
      interface: const AssumeOnlineConnectivityService(),
      probe: () async => true,
    );
    addTearDown(reachability.dispose);
    await pump(
      tester,
      textScale: 2,
      backend: MockBackend(),
      extra: [
        ...gateOverrides(repository: FakePolicyRepository(Success(policy()))),
        mockDioAdapterProvider.overrideWithValue(adapter),
        reachabilityProvider.overrideWithValue(reachability),
        analyticsProvider.overrideWithValue(RecordingAnalyticsService()),
        reviewPrompterProvider.overrideWithValue(RecordingReviewPrompter()),
        appStoreUrlProvider.overrideWithValue(Uri.parse('https://x.test/a')),
        remoteConfigProvider.overrideWithValue(_RecordingRemoteConfig()),
      ],
    );
    expect(find.textContaining('Dev:'), findsNothing);
    expect(find.text('Share usage data'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
