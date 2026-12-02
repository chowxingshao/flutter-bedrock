/// Severity of a log entry, lowest first. Compare with [index].
enum LogLevel { debug, info, warning, error }

/// One redacted log record, as handed to every `LogTransport`.
///
/// Every string and context value is already redacted by `AppLogger`. The raw
/// error object is deliberately absent: its `toString()` or fields can hold
/// secrets. A transport that needs an exception (for example Sentry) builds a
/// [RedactedError] from [errorType] and [errorMessage] and passes
/// [stackTrace].
class LogEntry {
  const LogEntry({
    required this.level,
    required this.message,
    required this.timestamp,
    this.context = const {},
    this.errorType,
    this.errorMessage,
    this.stackTrace,
  });

  final LogLevel level;
  final String message;
  final DateTime timestamp;
  final Map<String, Object?> context;

  /// The original error's `runtimeType` name, e.g. `DioException`.
  final String? errorType;

  /// The original error's redacted `toString()`.
  final String? errorMessage;
  final StackTrace? stackTrace;
}

/// Stands in for an error after redaction: carries only the type name and
/// the redacted message. Talker receives this instead of the original error.
final class RedactedError implements Exception {
  const RedactedError(this.type, this.message);

  final String type;
  final String message;

  @override
  String toString() => '$type: $message';
}
