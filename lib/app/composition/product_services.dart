import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:flutter_bedrock/core/analytics/analytics_sink.dart';
import 'package:flutter_bedrock/core/analytics/debug_analytics_sink.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config_source.dart';
import 'package:flutter_bedrock/core/review/review_platform.dart';
import 'package:flutter_bedrock/core/review/review_policy.dart';
import 'package:flutter_bedrock/core/review/review_prompter.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:flutter_bedrock/debug/recording_analytics_sink.dart';
import 'package:flutter_bedrock/demo/mock_remote_config_source.dart';

/// Builds the analytics sinks. Called only when `ENABLE_ANALYTICS=true`.
///
/// The template ships none. To add Firebase Analytics or another backend,
/// initialise its SDK here and return its sink — a copy-paste example is in
/// docs/product-services.md. Initialising inside this function keeps the
/// SDK off while the flag is off. Dev and staging also log every event
/// (`DebugAnalyticsSink`).
Future<List<AnalyticsSink>> buildAnalyticsSinks(Env env) async => const [];

/// Where remote config values come from. Called only when
/// `ENABLE_REMOTE_CONFIG=true`. `null` means cached values and defaults
/// only. Mock mode reads the demo backend; replace the remote branch with
/// your source (docs/product-services.md).
RemoteConfigSource? buildRemoteConfigSource(Env env, BaseApi api) =>
    env.apiMode == ApiMode.mock ? MockRemoteConfigSource(api) : null;

/// Registers analytics, remote config and in-app review in [getIt] for the
/// flags that are on. A factory that throws is logged and leaves its service
/// off; startup continues. Off services are never constructed, so they read
/// and write nothing.
Future<void> registerProductServices({
  required Env env,
  required AppLogger logger,
  required KeyValueStore store,
  required BaseApi api,
  Future<List<AnalyticsSink>> Function(Env env) sinkFactory =
      buildAnalyticsSinks,
  RemoteConfigSource? Function(Env env, BaseApi api) sourceFactory =
      buildRemoteConfigSource,
  ReviewPlatform reviewPlatform = const InAppReviewPlatform(),
}) async {
  final capabilities = env.capabilities;

  if (capabilities.analytics) {
    try {
      final sinks = await sinkFactory(env);
      if (sinks.isEmpty && env.flavor.isProd) {
        logger.info(
          'ENABLE_ANALYTICS is on but no AnalyticsSink is registered '
          '(lib/app/composition/product_services.dart).',
        );
      }
      getIt.registerSingleton<AnalyticsService>(
        SinkAnalyticsService(
          sinks: [
            ...sinks,
            if (!env.flavor.isProd) DebugAnalyticsSink(logger),
            if (debugToolsAvailable &&
                getIt.isRegistered<RecordingAnalyticsSink>())
              getIt<RecordingAnalyticsSink>(),
          ],
          store: store,
          logger: logger,
          consentDefault: env.analyticsConsentDefault,
        ),
      );
    } on Object catch (error, stack) {
      logger.handle(
        error,
        stack,
        message: 'Analytics setup failed; continuing without it',
      );
    }
  }

  if (capabilities.remoteConfig) {
    try {
      getIt.registerSingleton<RemoteConfig>(
        CachedRemoteConfig(
          store: store,
          logger: logger,
          source: sourceFactory(env, api),
          refreshInterval: env.remoteConfigRefreshInterval,
        ),
      );
    } on Object catch (error, stack) {
      logger.handle(
        error,
        stack,
        message: 'Remote config setup failed; continuing with defaults',
      );
    }
  }

  if (capabilities.inAppReview) {
    try {
      getIt.registerSingleton<ReviewPrompter>(
        PolicyReviewPrompter(
          policy: ReviewPolicy(
            minDaysInstalled: env.reviewMinDays,
            minSignificantEvents: env.reviewMinEvents,
            cooldownDays: env.reviewCooldownDays,
          ),
          platform: reviewPlatform,
          store: store,
          logger: logger,
        ),
      );
    } on Object catch (error, stack) {
      logger.handle(
        error,
        stack,
        message: 'In-app review setup failed; continuing without it',
      );
    }
  }
}
