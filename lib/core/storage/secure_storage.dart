import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Builds the [FlutterSecureStorage] configuration used everywhere. Default
/// options are fine for a single-process app; if you later need to share
/// secure-storage items with another process (e.g. an iOS Notification
/// Service Extension, an Android background isolate), configure a shared
/// Keychain access group / App Group here.
FlutterSecureStorage buildSecureStorage() => const FlutterSecureStorage();

/// Keys used in secure storage. Centralised to avoid typos and collisions.
abstract final class SecureStorageKeys {
  /// The opaque session token persisted by [SessionManager]. The access token
  /// sent as the bearer token.
  static const sessionToken = 'flutter_bedrock.session_token';

  /// The refresh token persisted by [SessionManager], when the backend issues
  /// one. Read only by the auth repository's `SessionRefresher`.
  static const refreshToken = 'flutter_bedrock.refresh_token';

  /// Remembered sign-in email (saved after a successful login, for prefill).
  static const savedEmail = 'saved_email';

  /// Legacy password key, retained only to delete obsolete credentials.
  static const savedPassword = 'saved_password';
}

/// Thin wrapper over [FlutterSecureStorage] for sensitive values that must be
/// encrypted at rest (session token, remembered credentials).
///
/// Non-sensitive preferences belong in `KeyValueStore` instead — secure
/// storage is comparatively slow and backed by the platform keystore.
class SecureStorage {
  SecureStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? buildSecureStorage();

  final FlutterSecureStorage _storage;

  Future<String?> read(String key) => _storage.read(key: key);

  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  Future<void> delete(String key) => _storage.delete(key: key);

  Future<void> clear() => _storage.deleteAll();
}
