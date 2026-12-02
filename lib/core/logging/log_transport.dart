import 'package:flutter_bedrock/core/logging/log_entry.dart';

/// A destination for log entries beyond the in-app Talker timeline — a crash
/// reporter, a remote log sink. Register with `AppLogger.addTransport`.
///
/// [log] is synchronous: queue or send internally, never block the caller.
/// A transport that throws is isolated; the logger reports the failure with
/// `debugPrint` and carries on. See docs/error-handling-and-logging.md.
abstract interface class LogTransport {
  /// Entries below this level are not delivered to this transport.
  LogLevel get minLevel;

  void log(LogEntry entry);
}
