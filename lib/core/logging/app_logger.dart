import 'package:talker_flutter/talker_flutter.dart';

/// Centralised logging facade for the whole app.
///
/// Wraps a single [Talker] instance so the rest of the codebase depends on a
/// small, stable interface instead of Talker directly. The same [talker]
/// instance is shared with the Dio and Riverpod integrations (see
/// `LoggingInterceptor` and the app's `ProviderObserver`) so every log,
/// network call, and provider event lands in one timeline — viewable in-app
/// via Talker's built-in screen.
class AppLogger {
  AppLogger({Talker? talker})
    : talker =
          talker ??
          TalkerFlutter.init(
            settings: TalkerSettings(),
          );

  /// The underlying Talker instance (pass to TalkerScreen / interceptors).
  final Talker talker;

  void debug(String message) => talker.debug(message);

  void info(String message) => talker.info(message);

  void warning(String message) => talker.warning(message);

  void error(String message, [Object? error, StackTrace? stackTrace]) =>
      talker.error(message, error, stackTrace);

  /// Reports a caught error/exception with its stack trace. Use this from the
  /// global error handlers and `catch` blocks.
  void handle(Object error, [StackTrace? stackTrace, String? message]) =>
      talker.handle(error, stackTrace, message);
}
