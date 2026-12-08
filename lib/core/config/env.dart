import 'package:flutter_bedrock/core/config/app_capabilities.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/security/pinning/pin_set.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

enum ApiMode { mock, remote }

/// Validated, non-secret application configuration.
class Env {
  Env._({
    required this.flavor,
    required this.apiBaseUrl,
    required this.connectTimeout,
    required this.receiveTimeout,
    required this.enableLogging,
    required this.apiMode,
    required this.capabilities,
    required this.healthCheckPath,
    this.storeUrlAndroid,
    this.storeUrlIos,
    this.analyticsConsentDefault = false,
    this.remoteConfigRefreshInterval = const Duration(minutes: 720),
    this.reviewMinDays = 3,
    this.reviewMinEvents = 3,
    this.reviewCooldownDays = 90,
    this.certPins,
  });

  factory Env.fromMap(Flavor flavor, Map<String, String> values) {
    bool flag(String key, {required bool fallback}) {
      final value = values[key];
      if (value == null || value.isEmpty) return fallback;
      return switch (value.toLowerCase()) {
        'true' || '1' => true,
        'false' || '0' => false,
        _ => throw FormatException('$key must be true or false'),
      };
    }

    int timeout(String key) {
      final raw = values[key];
      if (raw == null) return 20000;
      final value = int.tryParse(raw);
      if (value == null || value <= 0) {
        throw FormatException('$key must be positive');
      }
      return value;
    }

    String healthCheckPath() {
      final raw = values['HEALTH_CHECK_PATH']?.trim() ?? '';
      if (raw.isEmpty) return '/';
      if (!raw.startsWith('/') || raw.startsWith('//')) {
        throw const FormatException(
          'HEALTH_CHECK_PATH must be a path starting with a single /',
        );
      }
      return raw;
    }

    int count(String key, {required int fallback, required int min}) {
      final raw = values[key]?.trim() ?? '';
      if (raw.isEmpty) return fallback;
      final value = int.tryParse(raw);
      if (value == null || value < min) {
        throw FormatException('$key must be a whole number, at least $min');
      }
      return value;
    }

    Uri? storeUrl(String key) {
      final raw = values[key]?.trim();
      if (raw == null || raw.isEmpty) return null;
      final uri = Uri.tryParse(raw);
      if (uri == null ||
          !uri.hasAuthority ||
          !const {'https', 'market', 'itms-apps'}.contains(uri.scheme)) {
        throw FormatException(
          '$key must be an https:, market: or itms-apps: URL',
        );
      }
      return uri;
    }

    final mode = switch (values['API_MODE'] ??
        (flavor.isProd ? 'remote' : 'mock')) {
      'mock' => ApiMode.mock,
      'remote' => ApiMode.remote,
      _ => throw const FormatException('API_MODE must be mock or remote'),
    };
    final certPinning = flag('ENABLE_CERT_PINNING', fallback: false);
    // Parsed only while pinning is on, so a placeholder never blocks startup.
    final certPins = certPinning
        ? PinSet.parse(
            values['CERT_PINS'] ?? '',
            values['CERT_PINS_EXPIRE'] ?? '',
          )
        : null;
    final env = Env._(
      flavor: flavor,
      apiBaseUrl:
          values['API_BASE_URL'] ??
          (mode == ApiMode.mock ? 'https://mock.bedrock.invalid' : ''),
      connectTimeout: Duration(milliseconds: timeout('CONNECT_TIMEOUT_MS')),
      receiveTimeout: Duration(milliseconds: timeout('RECEIVE_TIMEOUT_MS')),
      enableLogging: flag('ENABLE_LOGGING', fallback: !flavor.isProd),
      apiMode: mode,
      storeUrlAndroid: storeUrl('STORE_URL_ANDROID'),
      storeUrlIos: storeUrl('STORE_URL_IOS'),
      healthCheckPath: healthCheckPath(),
      analyticsConsentDefault: flag(
        'ANALYTICS_CONSENT_DEFAULT',
        fallback: false,
      ),
      remoteConfigRefreshInterval: Duration(
        minutes: count('REMOTE_CONFIG_REFRESH_MINUTES', fallback: 720, min: 1),
      ),
      reviewMinDays: count('REVIEW_MIN_DAYS', fallback: 3, min: 0),
      reviewMinEvents: count('REVIEW_MIN_EVENTS', fallback: 3, min: 1),
      reviewCooldownDays: count('REVIEW_COOLDOWN_DAYS', fallback: 90, min: 1),
      certPins: certPins,
      capabilities: AppCapabilities(
        auth: flag('ENABLE_AUTH', fallback: false),
        push: flag('ENABLE_PUSH', fallback: false),
        biometrics: flag('ENABLE_BIOMETRICS', fallback: false),
        database: flag('ENABLE_DATABASE', fallback: false),
        media: flag('ENABLE_MEDIA', fallback: false),
        crashReporting: flag('ENABLE_CRASH_REPORTING', fallback: false),
        appGates: flag('ENABLE_APP_GATES', fallback: true),
        reachabilityCheck: flag('ENABLE_REACHABILITY_CHECK', fallback: true),
        analytics: flag('ENABLE_ANALYTICS', fallback: false),
        remoteConfig: flag('ENABLE_REMOTE_CONFIG', fallback: false),
        inAppReview: flag('ENABLE_IN_APP_REVIEW', fallback: false),
        privacyScreen: flag('ENABLE_PRIVACY_SCREEN', fallback: false),
        certPinning: certPinning,
      ),
    );
    env.validate();
    return env;
  }

  static Env? _instance;
  static Env get instance =>
      _instance ?? (throw StateError('Env.load() must be called first.'));
  static Env? get maybeInstance => _instance;
  final Flavor flavor;
  final String apiBaseUrl;
  final Duration connectTimeout;
  final Duration receiveTimeout;
  final bool enableLogging;
  final ApiMode apiMode;
  final AppCapabilities capabilities;

  /// Fallback store links for the app gate's Update button when the policy
  /// response has none (`STORE_URL_ANDROID`, `STORE_URL_IOS`).
  final Uri? storeUrlAndroid;
  final Uri? storeUrlIos;

  /// Path the reachability probe requests on [apiBaseUrl]
  /// (`HEALTH_CHECK_PATH`, default `/`). Any HTTP reply counts as reachable.
  final String healthCheckPath;

  /// Whether analytics may send before the user has chosen in Settings
  /// (`ANALYTICS_CONSENT_DEFAULT`, default `false`).
  final bool analyticsConsentDefault;

  /// Minimum time between remote-config fetches on resume
  /// (`REMOTE_CONFIG_REFRESH_MINUTES`, default 720).
  final Duration remoteConfigRefreshInterval;

  /// In-app review policy (`REVIEW_MIN_DAYS`, `REVIEW_MIN_EVENTS`,
  /// `REVIEW_COOLDOWN_DAYS`; docs/product-services.md).
  final int reviewMinDays;
  final int reviewMinEvents;
  final int reviewCooldownDays;

  /// Certificate pins (`CERT_PINS`, `CERT_PINS_EXPIRE`); `null` unless
  /// `ENABLE_CERT_PINNING` is on (docs/security.md#certificate-pinning).
  final PinSet? certPins;

  void validate() {
    if (flavor.isProd && apiMode == ApiMode.mock) {
      throw const FormatException('Production cannot use mock transport.');
    }
    if (capabilities.auth && apiMode == ApiMode.remote) {
      throw const FormatException(
        'Configure a real AuthRepository and its restoration policy before enabling remote auth.',
      );
    }
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri == null ||
        !uri.hasAuthority ||
        !{'https', 'http'}.contains(uri.scheme)) {
      throw const FormatException(
        'API_BASE_URL must be an absolute HTTP(S) URL.',
      );
    }
    if (flavor.isProd && uri.scheme != 'https') {
      throw const FormatException('Production API_BASE_URL must use HTTPS.');
    }
    final pins = certPins;
    if (pins != null && apiMode == ApiMode.remote && uri.scheme != 'https') {
      throw const FormatException(
        'API_BASE_URL must use HTTPS while ENABLE_CERT_PINNING is on',
      );
    }
    if (pins != null &&
        apiMode == ApiMode.remote &&
        pins.pinsFor(uri.host) == null) {
      throw FormatException(
        'CERT_PINS must include the API_BASE_URL host (${uri.host}) '
        'while ENABLE_CERT_PINNING is on',
      );
    }
  }

  static Future<Env> load(
    Flavor flavor, {
    Map<String, String> overrides = const {},
  }) async {
    await dotenv.load(fileName: flavor.envFileName);
    return _instance = Env.fromMap(flavor, {...dotenv.env, ...overrides});
  }
}
