import 'package:flutter/foundation.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/features/app_gate/data/version_policy_repository_impl.dart';
import 'package:flutter_bedrock/features/app_gate/data/version_policy_store.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

bool get _isIos => defaultTargetPlatform == TargetPlatform.iOS;

/// Whether app gates are on (`ENABLE_APP_GATES`). A provider so tests can turn
/// them on without loading `Env`; off when `Env` is not loaded.
final appGatesEnabledProvider = Provider<bool>(
  (ref) => Env.maybeInstance?.capabilities.appGates ?? false,
);

final versionPolicyRepositoryProvider = Provider<VersionPolicyRepository>(
  (ref) => VersionPolicyRepositoryImpl(
    ref.watch(baseApiProvider),
    platform: _isIos ? 'ios' : 'android',
  ),
);

final versionPolicyStoreProvider = Provider<VersionPolicyStore>(
  (ref) => VersionPolicyStore(ref.watch(keyValueStoreProvider)),
);

/// `STORE_URL_IOS` or `STORE_URL_ANDROID` for this platform, if set.
final fallbackStoreUrlProvider = Provider<Uri?>((ref) {
  final env = Env.maybeInstance;
  if (env == null) return null;
  return _isIos ? env.storeUrlIos : env.storeUrlAndroid;
});

/// The gate's clock (resume throttling); replaced in tests.
final appGateClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);
