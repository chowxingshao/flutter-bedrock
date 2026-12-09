import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_bedrock/core/analytics/analytics_sink.dart';

@immutable
class RecordedAnalyticsEvent {
  const RecordedAnalyticsEvent({
    required this.name,
    required this.params,
    required this.at,
  });

  final String name;
  final Map<String, Object> params;
  final DateTime at;
}

/// Keeps the most recent analytics events for the debug drawer. Registered
/// only in dev and staging (`registerDebugTools`); `SinkAnalyticsService`
/// hands it what every sink gets: consented, scrubbed events.
class RecordingAnalyticsSink extends ChangeNotifier implements AnalyticsSink {
  RecordingAnalyticsSink({this.capacity = 50, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final int capacity;
  final DateTime Function() _now;
  final ListQueue<RecordedAnalyticsEvent> _events = ListQueue();

  /// Newest first.
  List<RecordedAnalyticsEvent> get events =>
      List.unmodifiable(_events.toList().reversed);

  void _add(String name, Map<String, Object> params) {
    _events.addLast(
      RecordedAnalyticsEvent(
        name: name,
        params: Map.unmodifiable(params),
        at: _now(),
      ),
    );
    while (_events.length > capacity) {
      _events.removeFirst();
    }
    notifyListeners();
  }

  @override
  Future<void> logEvent(String name, Map<String, Object> params) async =>
      _add(name, params);

  @override
  Future<void> logScreenView(String screenName) async =>
      _add('screen_view', {'screen': screenName});

  /// Not recorded: the drawer never shows user ids.
  @override
  Future<void> setUserId(String? id) async {}

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {}
}
