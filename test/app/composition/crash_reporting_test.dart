import 'package:flutter_bedrock/app/composition/crash_reporting.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/logging/log_entry.dart';
import 'package:flutter_bedrock/core/logging/log_transport.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart' hide LogLevel;

class _Recording implements LogTransport {
  final entries = <LogEntry>[];
  @override
  LogLevel get minLevel => LogLevel.debug;
  @override
  void log(LogEntry entry) => entries.add(entry);
}

AppLogger _logger() =>
    AppLogger(talker: Talker(settings: TalkerSettings(useConsoleLogs: false)));

void main() {
  test('disabled: the transport factory is never called', () async {
    var calls = 0;
    await registerCrashTransports(
      _logger(),
      Env.fromMap(Flavor.dev, const {}),
      factory: (_) async {
        calls++;
        return const [];
      },
    );
    expect(calls, 0);
  });

  test('enabled: factory transports receive log entries', () async {
    final logger = _logger();
    final transport = _Recording();
    await registerCrashTransports(
      logger,
      Env.fromMap(Flavor.dev, const {'ENABLE_CRASH_REPORTING': 'true'}),
      factory: (_) async => [transport],
    );
    logger.error('boom');
    expect(transport.entries.single.message, 'boom');
  });

  test('enabled with no transports logs one notice', () async {
    final logger = _logger();
    await registerCrashTransports(
      logger,
      Env.fromMap(Flavor.dev, const {'ENABLE_CRASH_REPORTING': 'true'}),
    );
    expect(
      logger.talker.history.map((e) => e.generateTextMessage()).join(),
      contains('no LogTransport is registered'),
    );
  });

  test('a throwing factory is logged and does not propagate', () async {
    final logger = _logger();
    final transport = _Recording();
    final remove = logger.addTransport(transport);
    remove();
    await registerCrashTransports(
      logger,
      Env.fromMap(Flavor.dev, const {'ENABLE_CRASH_REPORTING': 'true'}),
      factory: (_) async => throw StateError('bad dsn'),
    );
    expect(
      logger.talker.history.map((e) => e.generateTextMessage()).join(),
      contains('Crash reporting setup failed; continuing without it'),
    );
    logger.error('later');
    expect(transport.entries, isEmpty);
  });
}
