import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/config/app_info.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/network/connectivity/connectivity_service.dart';
import 'package:flutter_bedrock/core/network/connectivity/http_reachability_probe.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_bedrock/core/network/dio_client.dart';
import 'package:flutter_bedrock/core/notifications/push_notification_service.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/security/biometric_service.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/session/session_refresher.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:get_it/get_it.dart';

/// Global service locator. Holds long-lived infrastructure singletons (Dio,
/// storage, session, repositories). The database is registered by composeDatabase.
///
/// DI boundary: GetIt owns *services*; Riverpod owns *state* and exposes these
/// services to the widget tree via providers (see `core/di/providers.dart`).
/// Widgets should depend on the Riverpod providers, never on `getIt` directly.
final GetIt getIt = GetIt.instance;

/// Registers all singletons. Call once during bootstrap, after [Env.load].
Future<void> configureDependencies(
  Env env, {
  HttpClientAdapter? adapter,
  ConnectivityService? connectivity,
}) async {
  final interfaceConnectivity =
      connectivity ?? ConnectivityPlusService(Connectivity());
  ReachabilityConnectivityService? reachability;
  if (env.capabilities.reachabilityCheck) {
    final probe = HttpReachabilityProbe(
      baseUrl: env.apiBaseUrl,
      path: env.healthCheckPath,
      adapter: adapter,
    );
    reachability = ReachabilityConnectivityService(
      interface: interfaceConnectivity,
      probe: probe.call,
      onDispose: probe.close,
    );
  }
  getIt
    ..registerSingleton<Env>(env)
    ..registerSingleton<AppLogger>(AppLogger())
    ..registerSingleton<SecureStorage>(SecureStorage())
    ..registerSingleton<ConnectivityService>(
      reachability ?? interfaceConnectivity,
    );

  // Async-initialised singletons.
  final keyValueStore = await KeyValueStore.create();
  getIt.registerSingleton<KeyValueStore>(keyValueStore);
  final appInfo = await AppInfo.load();
  if (!appInfo.isKnown) {
    getIt<AppLogger>().warning('App version unavailable; app gates open');
  }
  getIt.registerSingleton<AppInfo>(appInfo);

  final sessionManager = SessionManager(getIt<SecureStorage>());
  getIt.registerSingleton<SessionManager>(sessionManager);
  final refreshBridge = SessionRefreshBridge();
  getIt.registerSingleton<SessionRefreshBridge>(refreshBridge);
  if (env.capabilities.biometrics) {
    getIt.registerSingleton<BiometricService>(BiometricService());
  }

  getIt
    ..registerSingleton<Dio>(
      buildDio(
        env: env,
        adapter: adapter,
        sessionManager: sessionManager,
        bridge: refreshBridge,
        logger: getIt<AppLogger>(),
        isOnline: getIt<ConnectivityService>().isOnline,
        reachability: reachability,
      ),
    )
    ..registerSingleton<BaseApi>(BaseApi(getIt<Dio>()));
  if (env.capabilities.push) {
    getIt.registerSingleton<PushNotificationService>(
      PushNotificationService(getIt<AppLogger>()),
    );
  }

  // Feature repositories are registered here as features are added, e.g.:
  //   getIt.registerLazySingleton<ExampleRepository>(
  //     () => ExampleRepositoryImpl(getIt<BaseApi>()),
  //   );
}

/// Disposes singletons that hold native resources. Call on app shutdown.
Future<void> disposeDependencies() async {
  if (getIt.isRegistered<Dio>()) getIt<Dio>().close(force: true);
  if (getIt.isRegistered<SessionManager>()) getIt<SessionManager>().dispose();
  if (getIt.isRegistered<ConnectivityService>()) {
    final connectivity = getIt<ConnectivityService>();
    if (connectivity is ReachabilityConnectivityService) {
      await connectivity.dispose();
    }
  }
  if (getIt.isRegistered<RemoteConfig>()) {
    final config = getIt<RemoteConfig>();
    if (config is CachedRemoteConfig) await config.dispose();
  }
  await getIt.reset();
}
