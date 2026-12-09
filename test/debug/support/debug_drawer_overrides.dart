import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_bedrock/debug/debug_providers.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../../support/fakes.dart';

/// Secure storage in memory (sign-in writes tokens there).
class MemorySecureStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
  @override
  Future<void> clear() async => values.clear();
}

/// The dev env the drawer tests run with (mock API, auth as given).
Env debugDrawerTestEnv({bool auth = false}) => Env.fromMap(Flavor.dev, {
  'API_MODE': 'mock',
  'ENABLE_AUTH': '$auth',
});

/// Everything the drawer's five panels read, with every optional service
/// off (none is registered in GetIt in a widget test): app gates, remote
/// config, analytics, review, reachability, pinning and push. Turn one on by
/// adding its override to the list (for gates use `gateOverrides` with
/// [logger] false: it overrides the logger itself).
List<Override> debugDrawerTestOverrides({
  required KeyValueStore store,
  SessionManager? session,
  SecureStorage? secureStorage,
  bool auth = false,
  MockBackend? backend,
  bool logger = true,
}) {
  final storage = secureStorage ?? MemorySecureStorage();
  final env = debugDrawerTestEnv(auth: auth);
  return [
    keyValueStoreProvider.overrideWithValue(store),
    secureStorageProvider.overrideWithValue(storage),
    sessionManagerProvider.overrideWithValue(
      session ?? SessionManager(storage),
    ),
    authEnabledProvider.overrideWithValue(auth),
    envProvider.overrideWithValue(env),
    envFileValuesProvider.overrideWithValue(const {
      'API_MODE': 'mock',
      'REMOTE_API_BASE_URL': '',
    }),
    mockBackendProvider.overrideWithValue(backend),
    mockDioAdapterProvider.overrideWithValue(null),
    if (logger) loggerProvider.overrideWithValue(fakeLogger),
  ];
}
