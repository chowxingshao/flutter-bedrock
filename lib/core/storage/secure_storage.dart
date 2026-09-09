import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Builds the [FlutterSecureStorage] configuration used everywhere. Default
/// options are fine for a single-process app; if you later need to share
/// secure-storage items with another process (e.g. an iOS Notification
/// Service Extension, an Android background isolate), configure a shared
/// Keychain access group / App Group here.
FlutterSecureStorage buildSecureStorage() => const FlutterSecureStorage();

/// Keys used in secure storage. Centralised to avoid typos and collisions.
abstract final class SecureStorageKeys {
  /// The opaque session token persisted by [SessionManager]. Swap this out —
  /// or add more keys alongside it (refresh token, expiry, …) — once you know
  /// your backend's token model.
  static const sessionToken = 'session_token';

  /// Remembered sign-in email (saved after a successful login, for prefill).
  static const savedEmail = 'saved_email';

  /// Remembered password, used for biometric quick re-login. Kept across
  /// session expiry; cleared on explicit sign-out.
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
