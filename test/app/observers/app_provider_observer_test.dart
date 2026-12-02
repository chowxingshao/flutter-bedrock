import 'package:flutter_bedrock/app/observers/app_provider_observer.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/logging/log_entry.dart';
import 'package:flutter_bedrock/core/logging/log_transport.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart' hide LogLevel;

class _Recording implements LogTransport {
  final entries = <LogEntry>[];
  @override
  LogLevel get minLevel => LogLevel.debug;
  @override
  void log(LogEntry entry) => entries.add(entry);
}

class _LeakyError implements Exception {
  @override
  String toString() => 'failed with password=hunter2';
}

void main() {
  test('provider failures are redacted and reach transports', () {
    final logger = AppLogger(
      talker: Talker(settings: TalkerSettings(useConsoleLogs: false)),
    );
    final transport = _Recording();
    logger.addTransport(transport);
    final failing = Provider<int>(
      (ref) => throw _LeakyError(),
      name: 'failing',
    );
    final container = ProviderContainer(
      observers: [
        buildProviderObserver(logger),
        AppProviderFailureObserver(logger),
      ],
    );
    addTearDown(container.dispose);

    expect(() => container.read(failing), throwsA(isA<Object>()));

    final text = logger.talker.history
        .map((e) => e.generateTextMessage())
        .join('\n');
    expect(text, isNot(contains('hunter2')));
    expect(text, contains('failing failed'));
    final errors = transport.entries.where((e) => e.level == LogLevel.error);
    expect(errors, isNotEmpty);
    expect(errors.first.errorMessage, isNot(contains('hunter2')));
    expect(errors.first.message, 'failing failed');
  });
}
