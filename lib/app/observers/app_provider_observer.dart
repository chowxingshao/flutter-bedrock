import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:talker_riverpod_logger/talker_riverpod_logger.dart';

/// Builds a Riverpod [ProviderObserver] that funnels provider lifecycle events
/// and failures into the shared Talker timeline (same one as logs + network),
/// giving a single chronological view of app activity for debugging.
///
/// Failure payloads are never printed by the Talker observer (they would
/// bypass redaction); [AppProviderFailureObserver] reports them instead.
TalkerRiverpodObserver buildProviderObserver(AppLogger logger) {
  return TalkerRiverpodObserver(
    talker: logger.talker,
    settings: const TalkerRiverpodLoggerSettings(
      printStateFullData: false,
      printFailFullData: false,
      printProviderFailed: false,
    ),
  );
}

/// Routes provider failures through [AppLogger.handle], so they are redacted
/// and also reach the registered crash-report transports.
base class AppProviderFailureObserver extends ProviderObserver {
  AppProviderFailureObserver(this._logger);

  final AppLogger _logger;

  @override
  void providerDidFail(
    ProviderObserverContext context,
    Object error,
    StackTrace stackTrace,
  ) {
    final provider = context.provider;
    _logger.handle(
      error,
      stackTrace,
      message: '${provider.name ?? provider.runtimeType} failed',
    );
  }
}
