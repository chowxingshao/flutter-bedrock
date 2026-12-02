import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/logging/log_transport.dart';

/// Builds the crash-reporting transports. Called only when
/// `ENABLE_CRASH_REPORTING=true`.
///
/// The template ships none. To add Sentry or Crashlytics, initialise the SDK
/// here and return its transport — copy-paste examples are in
/// docs/error-handling-and-logging.md. Initialising inside this function (not
/// in `bootstrap.dart`) keeps the SDK off while the flag is off.
Future<List<LogTransport>> buildCrashTransports(Env env) async => const [];

/// Adds the transports from [factory] to [logger] when crash reporting is
/// enabled. With the flag off, [factory] is never called.
Future<void> registerCrashTransports(
  AppLogger logger,
  Env env, {
  Future<List<LogTransport>> Function(Env env) factory = buildCrashTransports,
}) async {
  if (!env.capabilities.crashReporting) return;
  final transports = await factory(env);
  if (transports.isEmpty) {
    logger.info(
      'ENABLE_CRASH_REPORTING is on but no LogTransport is registered '
      '(lib/app/composition/crash_reporting.dart).',
    );
    return;
  }
  transports.forEach(logger.addTransport);
}
