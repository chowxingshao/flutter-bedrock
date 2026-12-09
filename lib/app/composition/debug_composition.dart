import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:flutter_bedrock/debug/pin_mismatch_log.dart';
import 'package:flutter_bedrock/debug/recording_analytics_sink.dart';

/// Registers the debug drawer's recorders (docs/debug-drawer.md). Dev and
/// staging only; compiled out of prod. Call before
/// `registerProductServices`, which adds the analytics recorder as a sink.
void registerDebugTools(Env env) {
  if (!debugToolsAvailable || env.flavor.isProd) return;
  if (!getIt.isRegistered<RecordingAnalyticsSink>()) {
    getIt.registerSingleton(RecordingAnalyticsSink());
  }
  if (!getIt.isRegistered<PinMismatchLog>()) {
    getIt.registerSingleton(PinMismatchLog());
  }
}
