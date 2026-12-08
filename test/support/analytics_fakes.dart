import 'package:flutter_bedrock/core/analytics/analytics_event.dart';
import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:flutter_bedrock/core/analytics/analytics_sink.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:talker_flutter/talker_flutter.dart';

/// A logger that keeps its history in memory and prints nothing.
AppLogger quietLogger() =>
    AppLogger(talker: Talker(settings: TalkerSettings(useConsoleLogs: false)));

/// Everything [logger] has logged, as one string.
String logText(AppLogger logger) =>
    logger.talker.history.map((e) => e.generateTextMessage()).join('\n');

/// Records every sink call as a readable string.
class RecordingAnalyticsSink implements AnalyticsSink {
  final calls = <String>[];

  @override
  Future<void> logEvent(String name, Map<String, Object> params) async =>
      calls.add('event $name $params');

  @override
  Future<void> logScreenView(String screenName) async =>
      calls.add('screen $screenName');

  @override
  Future<void> setUserId(String? id) async => calls.add('user $id');

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async =>
      calls.add('collection $enabled');
}

/// A sink whose every call throws.
class ThrowingAnalyticsSink implements AnalyticsSink {
  int calls = 0;

  Never _fail() {
    calls++;
    throw StateError('sink down');
  }

  @override
  Future<void> logEvent(String name, Map<String, Object> params) async =>
      _fail();

  @override
  Future<void> logScreenView(String screenName) async => _fail();

  @override
  Future<void> setUserId(String? id) async => _fail();

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async => _fail();
}

/// An enabled [AnalyticsService] that records what reaches it.
class RecordingAnalyticsService implements AnalyticsService {
  final events = <AnalyticsEvent>[];
  final screens = <String>[];
  final userIds = <String?>[];

  @override
  bool consented = true;

  @override
  bool get isEnabled => true;

  @override
  void log(AnalyticsEvent event) => events.add(event);

  @override
  void screenView(String pattern) => screens.add(pattern);

  @override
  void setUserId(String? id) => userIds.add(id);

  @override
  Future<void> setConsent({required bool value}) async => consented = value;
}
