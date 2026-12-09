import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/debug/pin_mismatch_log.dart';
import 'package:flutter_bedrock/debug/recording_analytics_sink.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// The local database comes from `appDatabaseProvider`
// (lib/app/database/database_providers.dart).

final recordingAnalyticsSinkProvider = Provider<RecordingAnalyticsSink?>(
  (ref) => getIt.isRegistered<RecordingAnalyticsSink>()
      ? getIt<RecordingAnalyticsSink>()
      : null,
);

final pinMismatchLogProvider = Provider<PinMismatchLog?>(
  (ref) =>
      getIt.isRegistered<PinMismatchLog>() ? getIt<PinMismatchLog>() : null,
);

/// The env file's own values (before overrides). Read by the API-mode
/// switch for `REMOTE_API_BASE_URL` and to validate a switch.
final envFileValuesProvider = Provider<Map<String, String>>(
  (ref) => dotenv.isInitialized ? Map.unmodifiable(dotenv.env) : const {},
);
