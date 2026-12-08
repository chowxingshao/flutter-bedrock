import 'package:shared_preferences/shared_preferences.dart';

/// Keys used in the key-value store. Centralised to avoid typos/collisions.
abstract final class PrefKeys {
  static const localeCode = 'flutter_bedrock.locale_code';
  static const themeColor = 'flutter_bedrock.theme_color';
  static const appFont = 'flutter_bedrock.app_font';
  static const onboardingComplete = 'flutter_bedrock.onboarding_complete';

  /// The last version policy the app gate fetched (JSON), applied at the next
  /// cold start and whenever a check fails (docs/app-gates.md).
  static const appGatePolicy = 'flutter_bedrock.app_gate_policy';

  /// The recommended version whose update prompt the user dismissed.
  static const appGateDismissed = 'flutter_bedrock.app_gate_dismissed';

  /// The resolved API base URL, mirrored here at startup so the FCM background
  /// isolate — which has no loaded `Env` — can build requests when running a
  /// notification action from the tray. See `notification_action_executor.dart`.
  static const apiBaseUrl = 'flutter_bedrock.api_base_url';

  /// Set while `composeDatabase` wipes user data; a leftover value means the
  /// wipe did not finish, and the next launch wipes before reading.
  static const databaseWipePending = 'flutter_bedrock.database_wipe_pending';

  /// The user's analytics consent from Settings ("Share usage data").
  static const analyticsConsent = 'flutter_bedrock.analytics_consent';

  /// The last fetched remote-config values (JSON object) and when they were
  /// fetched (ISO-8601 UTC).
  static const remoteConfigValues = 'flutter_bedrock.remote_config_values';
  static const remoteConfigFetchedAt =
      'flutter_bedrock.remote_config_fetched_at';

  /// In-app review policy state (docs/product-services.md): first launch
  /// with review on, significant events since the last ask, last ask.
  static const reviewFirstSeen = 'flutter_bedrock.review_first_seen';
  static const reviewSignificantEvents =
      'flutter_bedrock.review_significant_events';
  static const reviewLastRequested = 'flutter_bedrock.review_last_requested';
}

/// Lightweight wrapper over [SharedPreferences] for small, non-sensitive
/// values (selected locale, theme mode, feature flags, "seen onboarding").
///
/// For sensitive data use `SecureStorage`; for structured/relational offline
/// data use the Drift `AppDatabase`.
class KeyValueStore {
  KeyValueStore(this._prefs);

  final SharedPreferences _prefs;

  /// Creates a store with the platform-backed [SharedPreferences] instance.
  static Future<KeyValueStore> create() async =>
      KeyValueStore(await SharedPreferences.getInstance());

  String? getString(String key) => _prefs.getString(key);

  Future<void> setString(String key, String value) =>
      _prefs.setString(key, value);

  bool? getBool(String key) => _prefs.getBool(key);

  Future<void> setBool(String key, {required bool value}) =>
      _prefs.setBool(key, value);

  int? getInt(String key) => _prefs.getInt(key);

  Future<void> setInt(String key, int value) => _prefs.setInt(key, value);

  Future<void> remove(String key) => _prefs.remove(key);

  Future<void> clear() => _prefs.clear();
}
