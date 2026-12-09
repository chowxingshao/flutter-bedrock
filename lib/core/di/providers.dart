import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:flutter_bedrock/core/config/app_info.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/network/connectivity/connectivity_service.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_bedrock/core/notifications/push_notification_service.dart';
import 'package:flutter_bedrock/core/notifications/push_tap_source.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/review/review_prompter.dart';
import 'package:flutter_bedrock/core/security/biometric_service.dart';
import 'package:flutter_bedrock/core/security/privacy_screen/privacy_screen.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Riverpod entry points for the GetIt-owned services.
///
/// These bridge the two DI systems: widgets/controllers `ref.watch`/`ref.read`
/// these providers, keeping them decoupled from GetIt and trivially
/// overridable in tests via `ProviderScope(overrides: [...])`.

/// The loaded configuration (`null` before `Env.load`, e.g. in widget tests
/// that never load it). Tests override it.
final envProvider = Provider<Env?>((ref) => Env.maybeInstance);

final loggerProvider = Provider<AppLogger>((ref) => getIt<AppLogger>());

final sessionManagerProvider = Provider<SessionManager>(
  (ref) => getIt<SessionManager>(),
);

final biometricServiceProvider = Provider<BiometricService>(
  (ref) => getIt<BiometricService>(),
);

final keyValueStoreProvider = Provider<KeyValueStore>(
  (ref) => getIt<KeyValueStore>(),
);

final baseApiProvider = Provider<BaseApi>((ref) => getIt<BaseApi>());

/// The registered [ConnectivityService], or an always-online stand-in when
/// DI has not registered one (widget tests, the catalog).
final connectivityServiceProvider = Provider<ConnectivityService>(
  (ref) => getIt.isRegistered<ConnectivityService>()
      ? getIt<ConnectivityService>()
      : const AssumeOnlineConnectivityService(),
);

/// `true` while online. Offline is reported only after a 2-second grace
/// period; see [onlineStatus]. Feeds `OnlineStatusScope` in `app.dart`.
final onlineStatusProvider = StreamProvider<bool>(
  (ref) => onlineStatus(ref.watch(connectivityServiceProvider)),
);

/// The reachability check when `ENABLE_REACHABILITY_CHECK` is on (it is the
/// registered [ConnectivityService]); otherwise `null`. `App` pauses and
/// resumes it with the app lifecycle.
final reachabilityProvider = Provider<ReachabilityConnectivityService?>((ref) {
  final service = ref.watch(connectivityServiceProvider);
  return service is ReachabilityConnectivityService ? service : null;
});

final pushNotificationServiceProvider = Provider<PushNotificationService>(
  (ref) => getIt<PushNotificationService>(),
);

/// Where `App` gets notification taps; `null` when push is off
/// (`ENABLE_PUSH=false` registers no [PushNotificationService]).
final pushTapSourceProvider = Provider<PushTapSource?>(
  (ref) => getIt.isRegistered<PushNotificationService>()
      ? getIt<PushNotificationService>()
      : null,
);

/// Stream of notification taps (foreground/background/cold-start), for the app
/// root to deep-link on.
final pushNotificationTapProvider = StreamProvider<PushTap>(
  (ref) => ref.watch(pushNotificationServiceProvider).onNotificationTap,
);

/// Stream of `notification.resolved` control messages, for the app root to
/// clear an actionable notification's buttons across the loaded feed.
final pushNotificationResolvedProvider = StreamProvider<PushResolved>(
  (ref) => ref.watch(pushNotificationServiceProvider).onNotificationResolved,
);

final secureStorageProvider = Provider<SecureStorage>(
  (ref) => getIt<SecureStorage>(),
);

/// The installed version; [AppInfo.unknown] when bootstrap did not load it
/// (tests, catalog).
final appInfoProvider = Provider<AppInfo>(
  (ref) => getIt.isRegistered<AppInfo>() ? getIt<AppInfo>() : AppInfo.unknown,
);

/// Remote config when `ENABLE_REMOTE_CONFIG` is on (registered by
/// `registerProductServices`); otherwise every key reads its default.
final remoteConfigProvider = Provider<RemoteConfig>(
  (ref) => getIt.isRegistered<RemoteConfig>()
      ? getIt<RemoteConfig>()
      : const DefaultsRemoteConfig(),
);

/// Analytics when `ENABLE_ANALYTICS` is on (registered by
/// `registerProductServices`); otherwise a service that does nothing.
final analyticsProvider = Provider<AnalyticsService>(
  (ref) => getIt.isRegistered<AnalyticsService>()
      ? getIt<AnalyticsService>()
      : const DisabledAnalyticsService(),
);

/// In-app review when `ENABLE_IN_APP_REVIEW` is on; otherwise a prompter
/// that never asks.
final reviewPrompterProvider = Provider<ReviewPrompter>(
  (ref) => getIt.isRegistered<ReviewPrompter>()
      ? getIt<ReviewPrompter>()
      : const DisabledReviewPrompter(),
);

/// How the app hides content in the app switcher. `bootstrap` overrides it
/// with the mode `enablePrivacyScreen` returned; `off` everywhere else
/// (docs/security.md#privacy-screen).
final privacyScreenModeProvider = Provider<PrivacyScreenMode>(
  (ref) => PrivacyScreenMode.off,
);
