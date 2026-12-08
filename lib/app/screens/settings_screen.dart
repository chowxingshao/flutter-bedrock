import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/localization/locale_controller.dart';
import 'package:flutter_bedrock/core/session/auth_status_provider.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/store/store_launcher.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/app_gate/data/app_gate_providers.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_bedrock/features/auth/data/auth_providers.dart';
import 'package:flutter_bedrock/features/items/config/items_config.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/theme/theme_mode_controller.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_switch.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Minimal preferences; branding is a developer configuration, not a product feature.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final user = ref.watch(currentUserProvider);
    final signedIn = ref.watch(authStatusProvider) == AuthStatus.authenticated;
    final authEnabled = ref.watch(authEnabledProvider);
    final backend = ref.watch(mockBackendProvider);
    final adapter = ref.watch(mockDioAdapterProvider);
    final reachability = ref.watch(reachabilityProvider);
    final info = ref.watch(appInfoProvider);
    final gatesEnabled = ref.watch(appGatesEnabledProvider);
    final mode = ref.watch(themeModeControllerProvider);
    final locale = ref.watch(localeControllerProvider);
    final analytics = ref.watch(analyticsProvider);
    final review = ref.watch(reviewPrompterProvider);
    final storeUrl = ref.watch(appStoreUrlProvider);
    final remoteConfig = ref.watch(remoteConfigProvider);
    return AppScaffold(
      title: l.settingsTitle,
      body: ListView(
        children: [
          AppDropdownField<ThemeMode>(
            value: mode,
            label: l.settingsTheme,
            items: [
              AppDropdownItem(
                value: ThemeMode.system,
                label: l.appearanceSystem,
              ),
              AppDropdownItem(value: ThemeMode.light, label: l.appearanceLight),
              AppDropdownItem(value: ThemeMode.dark, label: l.appearanceDark),
            ],
            onChanged: (value) {
              if (value != null) {
                ref.read(themeModeControllerProvider.notifier).setMode(value);
              }
            },
          ),
          const SizedBox(height: AppSpacing.lg),
          AppDropdownField<String>(
            value: locale?.languageCode ?? 'system',
            label: l.settingsLanguage,
            items: [
              AppDropdownItem(value: 'system', label: l.languageSystem),
              AppDropdownItem(value: 'en', label: l.languageEnglish),
              AppDropdownItem(value: 'ms', label: l.languageMalay),
              AppDropdownItem(value: 'zh', label: l.languageChinese),
            ],
            onChanged: (value) => ref
                .read(localeControllerProvider.notifier)
                .setLocale(value == 'system' ? null : Locale(value!)),
          ),
          if (analytics.isEnabled) ...[
            const SizedBox(height: AppSpacing.lg),
            _UsageConsent(analytics: analytics),
          ],
          if (review.isEnabled && storeUrl != null) ...[
            const SizedBox(height: AppSpacing.sm),
            AppListTile(
              title: l.settingsRateApp,
              onTap: () => ref.read(storeLauncherProvider)(storeUrl),
            ),
          ],
          if (authEnabled) ...[
            const SizedBox(height: AppSpacing.lg),
            if (signedIn && user == null) ...[
              Text(l.settingsSignedInOffline),
              const SizedBox(height: AppSpacing.md),
            ],
            AppButton(
              label: signedIn ? l.logout : l.loginSignIn,
              onPressed: () async {
                if (signedIn) {
                  await ref.read(authRepositoryProvider).signOut();
                } else {
                  await context.push<void>(Routes.login);
                }
              },
            ),
            if (backend != null && signedIn) ...[
              const SizedBox(height: AppSpacing.lg),
              AppButton(
                label: l.settingsDevExpireAccess,
                variant: AppButtonVariant.outlined,
                onPressed: backend.expireAccessTokens,
              ),
              const SizedBox(height: AppSpacing.sm),
              AppButton(
                label: l.settingsDevExpireSession,
                variant: AppButtonVariant.outlined,
                onPressed: backend.expireAllSessions,
              ),
            ],
          ],
          if (backend != null && gatesEnabled) ...[
            const SizedBox(height: AppSpacing.lg),
            _GateSimulator(backend: backend),
          ],
          if (adapter != null && reachability != null) ...[
            const SizedBox(height: AppSpacing.lg),
            _ReachabilitySimulator(adapter: adapter),
          ],
          if (backend != null && remoteConfig.isEnabled) ...[
            const SizedBox(height: AppSpacing.lg),
            _RemoteConfigSimulator(backend: backend),
          ],
          const SizedBox(height: AppSpacing.xl),
          Text(
            info.isKnown
                ? l.settingsVersion(info.version, info.buildNumber)
                : l.settingsVersionUnknown,
            textAlign: TextAlign.center,
            style: context.appText.bodySmall.copyWith(
              color: context.appColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Mock backend only: picks what `/app/version-policy` answers and re-checks
/// at once, so each gate can be seen without a backend.
class _GateSimulator extends ConsumerStatefulWidget {
  const _GateSimulator({required this.backend});

  final MockBackend backend;

  @override
  ConsumerState<_GateSimulator> createState() => _GateSimulatorState();
}

class _GateSimulatorState extends ConsumerState<_GateSimulator> {
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // The scenario can change elsewhere ("Dev: reset demo" on a gate
    // screen), so it is read from the backend on every build, and a gate
    // change triggers one.
    ref.watch(appGateProvider.select((s) => s.gate));
    return AppDropdownField<GateScenario>(
      value: widget.backend.gateScenario,
      label: l.settingsDevGate,
      items: [
        AppDropdownItem(
          value: GateScenario.normal,
          label: l.settingsDevGateNormal,
        ),
        AppDropdownItem(
          value: GateScenario.updateAvailable,
          label: l.settingsDevGateUpdateAvailable,
        ),
        AppDropdownItem(
          value: GateScenario.forceUpdate,
          label: l.settingsDevGateForceUpdate,
        ),
        AppDropdownItem(
          value: GateScenario.maintenance,
          label: l.settingsDevGateMaintenance,
        ),
      ],
      onChanged: (value) {
        if (value == null) return;
        setState(() => widget.backend.gateScenario = value);
        unawaited(ref.read(appGateProvider.notifier).retry());
      },
    );
  }
}

/// Mock backend only: makes every request (and the reachability probe) fail
/// with a connection error, then re-checks at once so the offline banner
/// follows without waiting for the next backoff probe.
class _ReachabilitySimulator extends ConsumerStatefulWidget {
  const _ReachabilitySimulator({required this.adapter});

  final MockDioAdapter adapter;

  @override
  ConsumerState<_ReachabilitySimulator> createState() =>
      _ReachabilitySimulatorState();
}

class _ReachabilitySimulatorState
    extends ConsumerState<_ReachabilitySimulator> {
  @override
  Widget build(BuildContext context) {
    return AppSwitch(
      label: context.l10n.settingsDevUnreachable,
      value: widget.adapter.scenario == MockScenario.offline,
      onChanged: (unreachable) {
        setState(
          () => widget.adapter.scenario = unreachable
              ? MockScenario.offline
              : MockScenario.normal,
        );
        unawaited(ref.read(reachabilityProvider)?.checkNow());
      },
    );
  }
}

/// Analytics consent. The service persists the choice; this rebuilds to
/// show it.
class _UsageConsent extends StatefulWidget {
  const _UsageConsent({required this.analytics});

  final AnalyticsService analytics;

  @override
  State<_UsageConsent> createState() => _UsageConsentState();
}

class _UsageConsentState extends State<_UsageConsent> {
  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSwitch(
          label: l.settingsShareUsage,
          value: widget.analytics.consented,
          onChanged: (value) async {
            await widget.analytics.setConsent(value: value);
            if (mounted) setState(() {});
          },
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          l.settingsShareUsageHint,
          style: context.appText.bodySmall.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// Mock backend only: flips the demo remote config so the Items list's New
/// item button disappears (and comes back) without a restart.
class _RemoteConfigSimulator extends ConsumerStatefulWidget {
  const _RemoteConfigSimulator({required this.backend});

  final MockBackend backend;

  @override
  ConsumerState<_RemoteConfigSimulator> createState() =>
      _RemoteConfigSimulatorState();
}

class _RemoteConfigSimulatorState
    extends ConsumerState<_RemoteConfigSimulator> {
  @override
  Widget build(BuildContext context) {
    final key = ItemsConfig.createEnabled.name;
    return AppSwitch(
      label: context.l10n.settingsDevRemoteConfig,
      value: widget.backend.remoteConfig[key] == false,
      onChanged: (hide) {
        setState(() => widget.backend.remoteConfig[key] = !hide);
        unawaited(ref.read(remoteConfigProvider).refresh(force: true));
      },
    );
  }
}
