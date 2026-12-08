import 'dart:async';

import 'package:flutter_bedrock/core/analytics/analytics_event.dart';
import 'package:flutter_bedrock/core/analytics/analytics_scrubber.dart';
import 'package:flutter_bedrock/core/analytics/analytics_sink.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';

/// What features call to report usage (docs/product-services.md).
///
/// [log] and [screenView] return at once and never throw: validation,
/// scrubbing and delivery happen behind them. Read it through
/// `analyticsProvider`.
abstract interface class AnalyticsService {
  /// `false` for [DisabledAnalyticsService] (`ENABLE_ANALYTICS=false`).
  bool get isEnabled;

  /// Whether the user allows sending (Settings, "Share usage data").
  bool get consented;

  void log(AnalyticsEvent event);

  /// [pattern] is a route pattern such as `/items/:id`, never a filled-in
  /// path.
  void screenView(String pattern);

  /// An opaque backend id, or `null` after sign-out.
  void setUserId(String? id);

  Future<void> setConsent({required bool value});
}

/// `ENABLE_ANALYTICS=false`: does nothing and holds nothing.
class DisabledAnalyticsService implements AnalyticsService {
  const DisabledAnalyticsService();

  @override
  bool get isEnabled => false;

  @override
  bool get consented => false;

  @override
  void log(AnalyticsEvent event) {}

  @override
  void screenView(String pattern) {}

  @override
  void setUserId(String? id) {}

  @override
  Future<void> setConsent({required bool value}) async {}
}

/// Validates and scrubs each event, then hands it to every sink while the
/// user has consented. Each sink call is isolated: a failing sink is logged
/// once and the others still receive the event.
class SinkAnalyticsService implements AnalyticsService {
  SinkAnalyticsService({
    required List<AnalyticsSink> sinks,
    required KeyValueStore store,
    required AppLogger logger,
    required bool consentDefault,
  }) : _sinks = List.unmodifiable(sinks),
       _store = store,
       _logger = logger,
       _consented = store.getBool(PrefKeys.analyticsConsent) ?? consentDefault {
    _each((sink) => sink.setCollectionEnabled(enabled: _consented));
  }

  final List<AnalyticsSink> _sinks;
  final KeyValueStore _store;
  final AppLogger _logger;
  final Set<AnalyticsSink> _failed = Set.identity();
  bool _consented;
  String? _userId;

  @override
  bool get isEnabled => true;

  @override
  bool get consented => _consented;

  @override
  void log(AnalyticsEvent event) {
    if (!_consented) return;
    final result = AnalyticsScrubber.scrub(event);
    final scrubbed = result.event;
    if (scrubbed == null) {
      _logger.warning('Analytics event dropped: ${result.rejected}');
      return;
    }
    if (result.changedKeys.isNotEmpty) {
      _logger.warning(
        'Analytics removed personal data from ${scrubbed.name}: '
        '${result.changedKeys.join(', ')}',
      );
    }
    _each((sink) => sink.logEvent(scrubbed.name, scrubbed.params));
  }

  @override
  void screenView(String pattern) {
    if (!_consented || pattern.isEmpty) return;
    _each((sink) => sink.logScreenView(pattern));
  }

  @override
  void setUserId(String? id) {
    if (id == _userId) return;
    _userId = id;
    if (_consented) _each((sink) => sink.setUserId(id));
  }

  @override
  Future<void> setConsent({required bool value}) async {
    if (value != _consented) {
      _consented = value;
      _each((sink) => sink.setCollectionEnabled(enabled: value));
      // Re-sync identity on a grant, including a sign-out that happened while
      // consent was off (the null was not forwarded then).
      if (value) {
        final id = _userId;
        _each((sink) => sink.setUserId(id));
      }
    }
    try {
      await _store.setBool(PrefKeys.analyticsConsent, value: value);
    } on Object catch (error) {
      _logger.warning(
        'Could not store analytics consent',
        context: {'error': error.runtimeType},
      );
    }
  }

  void _each(Future<void> Function(AnalyticsSink sink) call) {
    for (final sink in _sinks) {
      unawaited(_guard(sink, call));
    }
  }

  Future<void> _guard(
    AnalyticsSink sink,
    Future<void> Function(AnalyticsSink sink) call,
  ) async {
    try {
      await call(sink);
    } on Object catch (error, stack) {
      if (_failed.add(sink)) {
        _logger.handle(
          error,
          stack,
          message: 'Analytics sink ${sink.runtimeType} failed',
        );
      }
    }
  }
}
