import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:talker_riverpod_logger/talker_riverpod_logger.dart';

/// Builds a Riverpod [ProviderObserver] that funnels provider lifecycle events
/// and failures into the shared Talker timeline (same one as logs + network),
/// giving a single chronological view of app activity for debugging.
TalkerRiverpodObserver buildProviderObserver(AppLogger logger) {
  return TalkerRiverpodObserver(
    talker: logger.talker,
    settings: const TalkerRiverpodLoggerSettings(
      printStateFullData: false,
    ),
  );
}
