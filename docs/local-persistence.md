# Local persistence

KeyValueStore wraps SharedPreferences for nonsecret locale/appearance preferences. Active keys are namespaced to flutter_bedrock; the setup tool updates that prefix for a new package name. Changing a bundle/application ID creates a separate installed app and does not migrate data automatically. Obsolete unnamespaced theme/font/session values are not treated as current identity.

SecureStorage stores the access token and, when the backend issues one, the refresh token (`SecureStorageKeys.refreshToken`) through the platform keystore/keychain. Both are cleared on sign-out and on session expiry. No account password is persisted. Legacy saved-email/password key names remain only so logout can delete obsolete values. Define your backend's token lifecycle, expiry and refresh policy in AuthRepository; storage presence alone is not proof of a valid remote session.

Drift AppDatabase is optional (ENABLE_DATABASE=false by default). Register it only after deciding the product needs structured local data. Add actual tables and migrations with tests; cache behavior, offline reconciliation and conflict handling belong to the feature using them. Regenerate database sources after schema changes.

Runtime capability flags do not remove plugin dependencies or native binaries. Follow [optional capabilities](optional-capabilities.md) when removing SQLite, biometrics or secure storage.
