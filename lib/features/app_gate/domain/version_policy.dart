import 'package:flutter/foundation.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/app_gate/domain/app_version.dart';

/// What the backend says about this platform's builds
/// (`GET /app/version-policy`, docs/app-gates.md).
@immutable
class VersionPolicy {
  const VersionPolicy({
    required this.minimum,
    required this.recommended,
    this.maintenance = false,
    this.storeUrl,
  });

  /// Parses a response or a stored copy. Any missing or malformed field
  /// throws [FormatException]: a policy is used whole or not at all.
  factory VersionPolicy.fromJson(Json json) {
    AppVersion version(String key) {
      final value = json[key];
      final parsed = value is String ? AppVersion.tryParse(value) : null;
      if (parsed == null) {
        throw FormatException('$key must be major.minor.patch');
      }
      return parsed;
    }

    final maintenance = json['maintenance'];
    if (maintenance is! bool) {
      throw const FormatException('maintenance must be true or false');
    }
    final rawUrl = json['storeUrl'];
    Uri? storeUrl;
    if (rawUrl != null) {
      final parsed = rawUrl is String ? Uri.tryParse(rawUrl) : null;
      if (parsed == null || !parsed.hasScheme) {
        throw const FormatException('storeUrl must be an absolute URL');
      }
      storeUrl = parsed;
    }
    return VersionPolicy(
      minimum: version('minimumVersion'),
      recommended: version('recommendedVersion'),
      maintenance: maintenance,
      storeUrl: storeUrl,
    );
  }

  final AppVersion minimum;
  final AppVersion recommended;

  /// Planned maintenance: the whole app shows the maintenance screen.
  final bool maintenance;

  /// Where the Update button goes; falls back to `STORE_URL_*` in `.env`.
  final Uri? storeUrl;

  Json toJson() => {
    'minimumVersion': '$minimum',
    'recommendedVersion': '$recommended',
    'maintenance': maintenance,
    if (storeUrl != null) 'storeUrl': '$storeUrl',
  };
}
