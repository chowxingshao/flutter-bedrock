import 'package:flutter_bedrock/core/storage/secure_storage.dart';

/// Remembered sign-in credentials, persisted in [SecureStorage] (platform
/// keystore, encrypted at rest).
///
/// "Remember me" is always on: a successful login saves the email and password
/// here. The email enables prefill; the password enables biometric quick
/// re-login — both after a session expiry and after an explicit sign-out
/// (Instagram-style), so the biometric button keeps working. [clearPassword] is
/// available to disable biometric login explicitly (e.g. a future setting).
class CredentialStore {
  CredentialStore(this._secure);

  final SecureStorage _secure;

  /// Saves both the [email] and [password] after a successful login.
  Future<void> save({required String email, required String password}) async {
    await _secure.write(SecureStorageKeys.savedEmail, email);
    await _secure.write(SecureStorageKeys.savedPassword, password);
  }

  /// The remembered email, if any (for prefilling the login field).
  Future<String?> readEmail() => _secure.read(SecureStorageKeys.savedEmail);

  /// The full saved credentials, or `null` if either part is missing — the
  /// signal that biometric quick-login is available.
  Future<({String email, String password})?> read() async {
    final email = await _secure.read(SecureStorageKeys.savedEmail);
    final password = await _secure.read(SecureStorageKeys.savedPassword);
    if (email == null || password == null) return null;
    return (email: email, password: password);
  }

  /// Forgets the password (disabling biometric auto-login) while keeping the
  /// email for prefill. Used on explicit sign-out.
  Future<void> clearPassword() =>
      _secure.delete(SecureStorageKeys.savedPassword);

  /// Forgets both email and password.
  Future<void> clear() async {
    await _secure.delete(SecureStorageKeys.savedEmail);
    await _secure.delete(SecureStorageKeys.savedPassword);
  }
}
