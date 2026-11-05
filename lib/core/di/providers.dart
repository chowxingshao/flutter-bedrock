import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/notifications/push_notification_service.dart';
import 'package:flutter_bedrock/core/security/biometric_service.dart';
import 'package:flutter_bedrock/core/session/credential_store.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/app_database.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Riverpod entry points for the GetIt-owned services.
///
/// These bridge the two DI systems: widgets/controllers `ref.watch`/`ref.read`
/// these providers, keeping them decoupled from GetIt and trivially
/// overridable in tests via `ProviderScope(overrides: [...])`.

final loggerProvider = Provider<AppLogger>((ref) => getIt<AppLogger>());

final sessionManagerProvider = Provider<SessionManager>(
  (ref) => getIt<SessionManager>(),
);

final credentialStoreProvider = Provider<CredentialStore>(
  (ref) => getIt<CredentialStore>(),
);

final biometricServiceProvider = Provider<BiometricService>(
  (ref) => getIt<BiometricService>(),
);

final keyValueStoreProvider = Provider<KeyValueStore>(
  (ref) => getIt<KeyValueStore>(),
);

final baseApiProvider = Provider<BaseApi>((ref) => getIt<BaseApi>());

final pushNotificationServiceProvider = Provider<PushNotificationService>(
  (ref) => getIt<PushNotificationService>(),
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

final appDatabaseProvider = Provider<AppDatabase>(
  (ref) => getIt<AppDatabase>(),
);

final secureStorageProvider = Provider<SecureStorage>(
  (ref) => getIt<SecureStorage>(),
);
