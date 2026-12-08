import 'package:flutter_bedrock/core/analytics/analytics_sink.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';

/// Writes analytics to the app log at debug level, so dev and staging
/// builds show what would be sent. Never added in prod. The user id itself
/// is never written.
class DebugAnalyticsSink implements AnalyticsSink {
  const DebugAnalyticsSink(this._logger);

  final AppLogger _logger;

  @override
  Future<void> logEvent(String name, Map<String, Object> params) async =>
      _logger.debug(
        'analytics: $name',
        context: params.isEmpty ? null : params,
      );

  @override
  Future<void> logScreenView(String screenName) async =>
      _logger.debug('analytics: screen_view $screenName');

  @override
  Future<void> setUserId(String? id) async =>
      _logger.debug('analytics: user id ${id == null ? 'cleared' : 'set'}');

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async =>
      _logger.debug('analytics: collection ${enabled ? 'on' : 'off'}');
}
