import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Strongly-typed access to runtime configuration loaded from the active
/// `.env` file.
///
/// [Env.load] is called once during bootstrap with the selected [Flavor];
/// afterwards the rest of the app reads values through the [Env.instance]
/// getters rather than touching [dotenv] directly. This keeps key names in
/// one place and gives us defaults + parsing in a single spot.
class Env {
  Env._({
    required this.flavor,
    required this.apiBaseUrl,
    required this.connectTimeout,
    required this.receiveTimeout,
    required this.enableLogging,
  });

  static Env? _instance;

  /// The loaded environment. Throws if accessed before [load].
  static Env get instance {
    final env = _instance;
    if (env == null) {
      throw StateError('Env.load() must be called before Env.instance.');
    }
    return env;
  }

  /// The loaded environment, or `null` if [load] hasn't run yet — for the rare
  /// caller that must degrade gracefully instead of throwing (e.g. mapping a
  /// DTO in a unit test that didn't bootstrap).
  static Env? get maybeInstance => _instance;

  final Flavor flavor;
  final String apiBaseUrl;
  final Duration connectTimeout;
  final Duration receiveTimeout;
  final bool enableLogging;

  /// Loads and parses the `.env` file for [flavor]. Safe to call once.
  static Future<Env> load(Flavor flavor) async {
    await dotenv.load(fileName: flavor.envFileName);

    _instance = Env._(
      flavor: flavor,
      apiBaseUrl: _string('API_BASE_URL', fallback: ''),
      connectTimeout: Duration(
        milliseconds: _int('CONNECT_TIMEOUT_MS', fallback: 20000),
      ),
      receiveTimeout: Duration(
        milliseconds: _int('RECEIVE_TIMEOUT_MS', fallback: 20000),
      ),
      enableLogging: _bool('ENABLE_LOGGING', fallback: !flavor.isProd),
    );
    return _instance!;
  }

  static String _string(String key, {required String fallback}) {
    final value = dotenv.maybeGet(key);
    return (value == null || value.isEmpty) ? fallback : value;
  }

  static int _int(String key, {required int fallback}) =>
      int.tryParse(dotenv.maybeGet(key) ?? '') ?? fallback;

  static bool _bool(String key, {required bool fallback}) {
    final value = dotenv.maybeGet(key)?.toLowerCase();
    if (value == null) return fallback;
    return value == 'true' || value == '1';
  }
}
