import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/logging/log_entry.dart';
import 'package:flutter_bedrock/core/logging/log_transport.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart' hide LogLevel;

class _RecordingTransport implements LogTransport {
  _RecordingTransport([this.minLevel = LogLevel.debug]);
  @override
  final LogLevel minLevel;
  final entries = <LogEntry>[];
  @override
  void log(LogEntry entry) => entries.add(entry);
}

class _ThrowingTransport implements LogTransport {
  @override
  LogLevel get minLevel => LogLevel.debug;
  @override
  void log(LogEntry entry) => throw StateError('transport down');
}

class _LeakyError implements Exception {
  @override
  String toString() => 'failed with password=hunter2 and Bearer abc123';
}

class _ThrowingKey {
  @override
  String toString() => throw StateError('no string');
}

AppLogger _logger() => AppLogger(
  talker: Talker(settings: TalkerSettings(useConsoleLogs: false)),
  now: () => DateTime.utc(2026, 12, 2),
);

String _talkerText(AppLogger logger) => logger.talker.history
    .map((entry) => entry.generateTextMessage())
    .join('\n');

void main() {
  test('no secret reaches a transport or Talker', () {
    final logger = _logger();
    final transport = _RecordingTransport();
    logger
      ..addTransport(transport)
      ..info(
        'login token=abc123',
        context: {
          'password': 'hunter2',
          'nested': {'apiKey': 'k-1'},
        },
      )
      ..handle(_LeakyError(), StackTrace.current, message: 'Bearer abc123');

    final dump = [
      for (final e in transport.entries)
        '${e.message} ${e.context} ${e.errorType} ${e.errorMessage}',
    ].join('\n');
    for (final secret in ['abc123', 'hunter2', 'k-1']) {
      expect(dump, isNot(contains(secret)));
      expect(_talkerText(logger), isNot(contains(secret)));
    }
    final error = transport.entries.last;
    expect(error.level, LogLevel.error);
    expect(error.errorType, '_LeakyError');
    expect(error.stackTrace, isNotNull);
    expect(error.timestamp, DateTime.utc(2026, 12, 2));
  });

  test('transports only receive entries at or above their minLevel', () {
    final logger = _logger();
    final warnings = _RecordingTransport(LogLevel.warning);
    logger
      ..addTransport(warnings)
      ..debug('d')
      ..info('i')
      ..warning('w')
      ..error('e');
    expect(warnings.entries.map((e) => e.message), ['w', 'e']);
  });

  test('a throwing transport does not stop the others', () {
    final logger = _logger();
    final healthy = _RecordingTransport();
    logger
      ..addTransport(_ThrowingTransport())
      ..addTransport(healthy)
      ..info('still delivered');
    expect(healthy.entries.single.message, 'still delivered');
  });

  test('the same error object is reported once', () {
    final logger = _logger();
    final transport = _RecordingTransport();
    final error = StateError('x');
    logger
      ..addTransport(transport)
      ..handle(error, null)
      ..handle(error, null)
      ..error('again', error: error);
    expect(transport.entries, hasLength(1));
  });

  test('primitive errors are not deduplicated and do not throw', () {
    final logger = _logger();
    final transport = _RecordingTransport();
    logger
      ..addTransport(transport)
      ..handle('plain string error', null)
      ..handle('plain string error', null);
    expect(transport.entries, hasLength(2));
  });

  test('addTransport returns a remover', () {
    final logger = _logger();
    final transport = _RecordingTransport();
    final remove = logger.addTransport(transport);
    logger.info('one');
    remove();
    logger.info('two');
    expect(transport.entries.map((e) => e.message), ['one']);
  });

  test('handle without a message uses the error type', () {
    final logger = _logger();
    final transport = _RecordingTransport();
    logger
      ..addTransport(transport)
      ..handle(StateError('x'), null);
    expect(transport.entries.single.message, 'StateError');
  });

  test('a context whose map key cannot be stringified still delivers', () {
    final logger = _logger();
    final transport = _RecordingTransport();
    logger
      ..addTransport(transport)
      ..info(
        'hello',
        context: {
          'bad': {_ThrowingKey(): 1},
        },
      );
    expect(transport.entries, hasLength(1));
    expect(transport.entries.single.message, 'hello');
  });
}
