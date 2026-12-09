import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/debug/api_mode_override.dart';
import 'package:flutter_bedrock/debug/debug_providers.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:flutter_bedrock/debug/panels/debug_section.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_banner/app_banner.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Environment tab: flavor, API, version, capabilities and non-secret Env
/// values. A fixed list of fields, never a loop over the env file, so a
/// secret added to an env file cannot appear here.
class EnvironmentPanel extends ConsumerWidget {
  const EnvironmentPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = ref.watch(envProvider);
    if (env == null) return const Center(child: Text('Env is not loaded.'));
    final info = ref.watch(appInfoProvider);
    final stored = readApiModeOverride(
      ref.watch(keyValueStoreProvider).getString(DebugPrefKeys.apiMode),
    );
    final next =
        stored ?? envFileApiMode(env.flavor, ref.watch(envFileValuesProvider));
    final c = env.capabilities;
    String onOff({required bool on}) => on ? 'on' : 'off';
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (next != env.apiMode || stored != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: AppBanner(
              message: next == env.apiMode
                  ? 'API mode override active: ${next.name}.'
                  : 'Next launch: ${next.name}. Close and reopen the app.',
              // MaterialBanner requires one action; this is a disabled
              // status chip, not a control.
              actions: const [
                AppButton(
                  label: 'Restart required',
                  variant: AppButtonVariant.text,
                  fullWidth: false,
                ),
              ],
            ),
          ),
        DebugSection(
          title: 'Build',
          children: [
            DebugValueRow('Flavor', env.flavor.label),
            DebugValueRow(
              'Version',
              info.isKnown
                  ? '${info.version} (${info.buildNumber})'
                  : 'unknown',
            ),
          ],
        ),
        DebugSection(
          title: 'API',
          children: [
            DebugValueRow('API_MODE', env.apiMode.name),
            DebugValueRow('API_BASE_URL', env.apiBaseUrl),
            DebugValueRow('HEALTH_CHECK_PATH', env.healthCheckPath),
            DebugValueRow(
              'Connect timeout',
              '${env.connectTimeout.inMilliseconds} ms',
            ),
            DebugValueRow(
              'Receive timeout',
              '${env.receiveTimeout.inMilliseconds} ms',
            ),
            DebugValueRow('ENABLE_LOGGING', onOff(on: env.enableLogging)),
          ],
        ),
        DebugSection(
          title: 'Capabilities',
          children: [
            DebugValueRow('ENABLE_AUTH', onOff(on: c.auth)),
            DebugValueRow('ENABLE_PUSH', onOff(on: c.push)),
            DebugValueRow('ENABLE_BIOMETRICS', onOff(on: c.biometrics)),
            DebugValueRow('ENABLE_DATABASE', onOff(on: c.database)),
            DebugValueRow('ENABLE_MEDIA', onOff(on: c.media)),
            DebugValueRow(
              'ENABLE_CRASH_REPORTING',
              onOff(on: c.crashReporting),
            ),
            DebugValueRow('ENABLE_APP_GATES', onOff(on: c.appGates)),
            DebugValueRow(
              'ENABLE_REACHABILITY_CHECK',
              onOff(on: c.reachabilityCheck),
            ),
            DebugValueRow('ENABLE_ANALYTICS', onOff(on: c.analytics)),
            DebugValueRow('ENABLE_REMOTE_CONFIG', onOff(on: c.remoteConfig)),
            DebugValueRow('ENABLE_IN_APP_REVIEW', onOff(on: c.inAppReview)),
            DebugValueRow('ENABLE_PRIVACY_SCREEN', onOff(on: c.privacyScreen)),
            DebugValueRow('ENABLE_CERT_PINNING', onOff(on: c.certPinning)),
          ],
        ),
        DebugSection(
          title: 'Settings',
          children: [
            DebugValueRow(
              'STORE_URL_ANDROID',
              env.storeUrlAndroid?.toString() ?? '-',
            ),
            DebugValueRow('STORE_URL_IOS', env.storeUrlIos?.toString() ?? '-'),
            DebugValueRow(
              'ANALYTICS_CONSENT_DEFAULT',
              onOff(on: env.analyticsConsentDefault),
            ),
            DebugValueRow(
              'REMOTE_CONFIG_REFRESH_MINUTES',
              '${env.remoteConfigRefreshInterval.inMinutes}',
            ),
            DebugValueRow('REVIEW_MIN_DAYS', '${env.reviewMinDays}'),
            DebugValueRow('REVIEW_MIN_EVENTS', '${env.reviewMinEvents}'),
            DebugValueRow('REVIEW_COOLDOWN_DAYS', '${env.reviewCooldownDays}'),
          ],
        ),
      ],
    );
  }
}
