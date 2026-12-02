import 'package:flutter/foundation.dart';
import 'package:flutter_bedrock/core/logging/log_entry.dart';
import 'package:flutter_bedrock/core/logging/log_transport.dart';
import 'package:flutter_bedrock/core/logging/redactor.dart';
import 'package:talker_flutter/talker_flutter.dart' hide LogLevel;

/// Centralised logging facade for the whole app.
///
/// Wraps a single [Talker] instance so the rest of the codebase depends on a
/// small, stable interface instead of Talker directly. The same [talker]
/// instance is shared with the Dio and Riverpod integrations (see
/// `LoggingInterceptor` and the app's `ProviderObserver`) so every log,
/// network call, and provider event lands in one timeline — viewable in-app
/// via Talker's built-in screen.
///
/// Every call through this class is redacted once (see [Redactor]); the
/// redacted text goes to Talker and, as a [LogEntry], to each registered
/// [LogTransport]. Provider failures are routed through [handle]; the Dio
/// logger writes to [talker] directly (it hides sensitive headers and never
/// logs bodies, but logs URLs as-is) and does not reach transports. Stack
/// traces are not redacted.
class AppLogger {
  AppLogger({
    Talker? talker,
    Redactor redactor = const Redactor(),
    DateTime Function()? now,
  }) : talker =
           talker ??
           TalkerFlutter.init(
             settings: TalkerSettings(),
           ),
       _redactor = redactor,
       _now = now ?? DateTime.now;

  /// The underlying Talker instance (pass to TalkerScreen / interceptors).
  final Talker talker;
  final Redactor _redactor;
  final DateTime Function() _now;
  final List<LogTransport> _transports = [];

  /// Highest level each error object has been reported at.
  final Expando<int> _reportedAt = Expando<int>('AppLogger.reportedAt');

  void debug(String message, {Map<String, Object?>? context}) =>
      _log(LogLevel.debug, message, context: context);

  void info(String message, {Map<String, Object?>? context}) =>
      _log(LogLevel.info, message, context: context);

  void warning(String message, {Map<String, Object?>? context}) =>
      _log(LogLevel.warning, message, context: context);

  void error(
    String message, {
    Object? error,
    StackTrace? stackTrace,
    Map<String, Object?>? context,
  }) => _log(
    LogLevel.error,
    message,
    error: error,
    stackTrace: stackTrace,
    context: context,
  );

  /// Reports a caught error/exception with its stack trace. Use this from the
  /// global error handlers and `catch` blocks.
  void handle(
    Object error,
    StackTrace? stackTrace, {
    String? message,
    Map<String, Object?>? context,
  }) => _log(
    LogLevel.error,
    message ?? error.runtimeType.toString(),
    error: error,
    stackTrace: stackTrace,
    context: context,
  );

  /// Adds [transport]; the returned callback removes it again.
  void Function() addTransport(LogTransport transport) {
    _transports.add(transport);
    return () => _transports.remove(transport);
  }

  void _log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
    Map<String, Object?>? context,
  }) {
    if (error != null && _isRepeat(error, level)) return;

    final cleanMessage = _redactor.redactText(message);
    final redactedContext = context == null || context.isEmpty
        ? null
        : _redactor.redactValue(context);
    final cleanContext = redactedContext is Map<String, Object?>
        ? redactedContext
        : redactedContext == null
        ? const <String, Object?>{}
        : <String, Object?>{'context': redactedContext};
    final redactedError = error == null
        ? null
        : RedactedError(
            error.runtimeType.toString(),
            _redactor.redactValue(error).toString(),
          );

    final talkerText = cleanContext.isEmpty
        ? cleanMessage
        : '$cleanMessage $cleanContext';
    switch (level) {
      case LogLevel.debug:
        talker.debug(talkerText);
      case LogLevel.info:
        talker.info(talkerText);
      case LogLevel.warning:
        talker.warning(talkerText);
      case LogLevel.error:
        if (redactedError == null) {
          talker.error(talkerText, null, stackTrace);
        } else {
          talker.handle(redactedError, stackTrace, talkerText);
        }
    }

    if (_transports.isEmpty) return;
    final entry = LogEntry(
      level: level,
      message: cleanMessage,
      timestamp: _now(),
      context: cleanContext,
      errorType: redactedError?.type,
      errorMessage: redactedError?.message,
      stackTrace: stackTrace,
    );
    for (final transport in List.of(_transports)) {
      if (level.index < transport.minLevel.index) continue;
      try {
        transport.log(entry);
      } on Object catch (e) {
        // Never route this back through the logger: a failing transport
        // would recurse. The error's type only, never its message.
        debugPrint(
          'LogTransport ${transport.runtimeType} threw ${e.runtimeType}',
        );
      }
    }
  }

  /// Whether [error] was already reported at [level] or higher. Values an
  /// [Expando] cannot hold (strings, numbers, booleans, records) are never
  /// treated as repeats.
  bool _isRepeat(Object error, LogLevel level) {
    try {
      final previous = _reportedAt[error];
      if (previous != null && previous >= level.index) return true;
      _reportedAt[error] = level.index;
      return false;
      // Expando rejects strings, numbers, booleans and records by design.
      // ignore: avoid_catching_errors
    } on ArgumentError {
      return false;
    }
  }
}
