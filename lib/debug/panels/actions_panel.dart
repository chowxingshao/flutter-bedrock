import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/database/database_providers.dart';
import 'package:flutter_bedrock/app/router/app_router.dart';
import 'package:flutter_bedrock/app/router/push_tap_location.dart';
import 'package:flutter_bedrock/app/router/push_tap_router.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/session/auth_status_provider.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/debug/api_mode_override.dart';
import 'package:flutter_bedrock/debug/clear_app_data.dart';
import 'package:flutter_bedrock/debug/debug_providers.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:flutter_bedrock/debug/panels/debug_section.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/demo/reset_demo.dart';
import 'package:flutter_bedrock/features/app_gate/data/app_gate_providers.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_bedrock/features/items/config/items_config.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_segmented_button/app_segmented_button.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_switch.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter_bedrock/shared/widgets/overlays/app_confirm_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Developer actions: mock-backend controls, a test notification tap, the
/// API-mode switch (applied next launch), data resets and drawer controls.
/// English-only (the drawer never ships in prod).
class ActionsPanel extends ConsumerStatefulWidget {
  const ActionsPanel({this.onClose, this.onHideButton, super.key});

  /// Closes the drawer (after a test notification tap).
  final VoidCallback? onClose;

  /// Hides the bug button until restart.
  final VoidCallback? onHideButton;

  @override
  ConsumerState<ActionsPanel> createState() => _ActionsPanelState();
}

class _ActionsPanelState extends ConsumerState<ActionsPanel> {
  final _link = TextEditingController();
  String? _linkMessage;
  String? _apiModeMessage;
  String? _dataMessage;

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _clear() => clearAppData(
    session: ref.read(sessionManagerProvider),
    store: ref.read(keyValueStoreProvider),
    secureStorage: ref.read(secureStorageProvider),
    database: ref.read(appDatabaseProvider),
  );

  void _openLink() {
    final location = pushTapLocation({'deepLink': _link.text.trim()});
    if (location == null) {
      ref
          .read(loggerProvider)
          .info(
            'Deep link refused: '
            '${PushTapRouter.describeForLog(_link.text.trim())}',
          );
      setState(() => _linkMessage = 'Refused: not an app link');
      return;
    }
    setState(() => _linkMessage = null);
    widget.onClose?.call();
    PushTapRouter.openLocation(ref.read(goRouterProvider), location);
  }

  Future<void> _switchApiMode(ApiMode mode) async {
    final env = ref.read(envProvider)!;
    final file = ref.read(envFileValuesProvider);
    final store = ref.read(keyValueStoreProvider);
    final fileMode = envFileApiMode(env.flavor, file);
    final next =
        readApiModeOverride(store.getString(DebugPrefKeys.apiMode)) ?? fileMode;
    if (mode == next) {
      setState(() => _apiModeMessage = null);
      return;
    }
    final refusal = apiModeRefusal(env.flavor, file, mode);
    if (refusal != null) {
      setState(() => _apiModeMessage = refusal);
      return;
    }
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Switch to ${mode.name}?',
      message:
          'Switching signs you out and clears cached data. Close and '
          'reopen the app to use ${mode.name}.',
      confirmLabel: 'Switch',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _clear();
    if (mode == fileMode) {
      await store.remove(DebugPrefKeys.apiMode);
    } else {
      await store.setString(DebugPrefKeys.apiMode, mode.name);
    }
    if (!mounted) return;
    setState(
      () => _apiModeMessage = 'Close and reopen the app to use ${mode.name}.',
    );
  }

  Future<void> _resetReview() async {
    final store = ref.read(keyValueStoreProvider);
    await store.remove(PrefKeys.reviewFirstSeen);
    await store.remove(PrefKeys.reviewSignificantEvents);
    await store.remove(PrefKeys.reviewLastRequested);
    if (!mounted) return;
    setState(() => _dataMessage = 'Review state reset.');
  }

  Future<void> _clearAll() async {
    final confirmed = await showAppConfirmDialog(
      context,
      title: 'Clear app data?',
      message:
          'Signs out and deletes preferences, secure storage and the local '
          'database.',
      confirmLabel: 'Clear',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _clear();
    if (!mounted) return;
    setState(() => _dataMessage = 'Close and reopen the app.');
  }

  @override
  Widget build(BuildContext context) {
    final backend = ref.watch(mockBackendProvider);
    final adapter = ref.watch(mockDioAdapterProvider);
    final reachability = ref.watch(reachabilityProvider);
    final remoteConfig = ref.watch(remoteConfigProvider);
    final gatesEnabled = ref.watch(appGatesEnabledProvider);
    final signedIn = ref.watch(authStatusProvider) == AuthStatus.authenticated;
    final authEnabled = ref.watch(authEnabledProvider);
    final review = ref.watch(reviewPrompterProvider);
    final env = ref.watch(envProvider);
    final file = ref.watch(envFileValuesProvider);
    final store = ref.watch(keyValueStoreProvider);
    final colors = context.appColors;
    final hint = context.appText.bodySmall.copyWith(
      color: colors.textSecondary,
    );
    final mode = env == null
        ? null
        : readApiModeOverride(store.getString(DebugPrefKeys.apiMode)) ??
              envFileApiMode(env.flavor, file);
    final remoteUrlMissing =
        (file['REMOTE_API_BASE_URL']?.trim() ?? '').isEmpty;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (backend != null)
          DebugSection(
            title: 'Mock backend',
            children: [
              if (authEnabled && signedIn) ...[
                AppButton(
                  label: 'Expire access token',
                  variant: AppButtonVariant.outlined,
                  onPressed: backend.expireAccessTokens,
                ),
                const SizedBox(height: AppSpacing.sm),
                AppButton(
                  label: 'Expire whole session',
                  variant: AppButtonVariant.outlined,
                  onPressed: backend.expireAllSessions,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              if (gatesEnabled) ...[
                _GateSimulator(backend: backend),
                const SizedBox(height: AppSpacing.md),
              ],
              if (adapter != null && reachability != null) ...[
                _ReachabilitySimulator(adapter: adapter),
                const SizedBox(height: AppSpacing.sm),
              ],
              if (remoteConfig.isEnabled) ...[
                _RemoteConfigSimulator(backend: backend),
                const SizedBox(height: AppSpacing.sm),
              ],
              AppButton(
                label: 'Reset demo',
                variant: AppButtonVariant.outlined,
                onPressed: () {
                  resetDemo(ref);
                  setState(() {});
                },
              ),
            ],
          ),
        DebugSection(
          title: 'Notifications',
          children: [
            AppTextField(
              controller: _link,
              label: 'Deep link',
              hint: '/items/1',
              errorText: _linkMessage,
              onSubmitted: (_) => _openLink(),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Opens the link the way a notification tap does (works with '
              'push off).',
              style: hint,
            ),
            const SizedBox(height: AppSpacing.sm),
            AppButton(
              label: 'Open',
              variant: AppButtonVariant.outlined,
              onPressed: _openLink,
            ),
          ],
        ),
        if (mode != null)
          DebugSection(
            title: 'API mode',
            children: [
              AppSegmentedButton<ApiMode>(
                segments: const [
                  ButtonSegment(value: ApiMode.mock, label: Text('Mock')),
                  ButtonSegment(value: ApiMode.remote, label: Text('Remote')),
                ],
                selected: {mode},
                onSelectionChanged: (s) => unawaited(_switchApiMode(s.first)),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text('Applied at the next launch.', style: hint),
              if (remoteUrlMissing) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Remote needs REMOTE_API_BASE_URL in '
                  '${env!.flavor.envFileName}.',
                  style: hint,
                ),
              ],
              if (_apiModeMessage != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  _apiModeMessage!,
                  style: hint.copyWith(color: colors.error),
                ),
              ],
            ],
          ),
        DebugSection(
          title: 'Data',
          children: [
            if (review.isEnabled) ...[
              AppButton(
                label: 'Reset review state',
                variant: AppButtonVariant.outlined,
                onPressed: () => unawaited(_resetReview()),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            AppButton(
              label: 'Clear app data',
              variant: AppButtonVariant.outlined,
              onPressed: () => unawaited(_clearAll()),
            ),
            if (_dataMessage != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(_dataMessage!, style: hint),
            ],
          ],
        ),
        DebugSection(
          title: 'Drawer',
          children: [
            AppButton(
              label: 'Hide bug button until restart',
              variant: AppButtonVariant.outlined,
              onPressed: widget.onHideButton,
            ),
          ],
        ),
      ],
    );
  }
}

/// Picks what `/app/version-policy` answers and re-checks at once.
class _GateSimulator extends ConsumerStatefulWidget {
  const _GateSimulator({required this.backend});

  final MockBackend backend;

  @override
  ConsumerState<_GateSimulator> createState() => _GateSimulatorState();
}

class _GateSimulatorState extends ConsumerState<_GateSimulator> {
  @override
  Widget build(BuildContext context) {
    // The scenario can change elsewhere (a gate screen's reset), so it is
    // read from the backend on every build, and a gate change triggers one.
    ref.watch(appGateProvider.select((s) => s.gate));
    return AppDropdownField<GateScenario>(
      value: widget.backend.gateScenario,
      label: 'Simulate app gate',
      items: const [
        AppDropdownItem(value: GateScenario.normal, label: 'Normal'),
        AppDropdownItem(
          value: GateScenario.updateAvailable,
          label: 'Update available',
        ),
        AppDropdownItem(
          value: GateScenario.forceUpdate,
          label: 'Force update',
        ),
        AppDropdownItem(
          value: GateScenario.maintenance,
          label: 'Maintenance',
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

/// Makes every request (and the reachability probe) fail, then re-checks.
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
  Widget build(BuildContext context) => AppSwitch(
    label: 'Simulate unreachable backend',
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

/// Flips the demo remote config so the Items list's New item button
/// disappears (and comes back) without a restart.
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
      label: 'Remote config hides New item',
      value: widget.backend.remoteConfig[key] == false,
      onChanged: (hide) {
        setState(() => widget.backend.remoteConfig[key] = !hide);
        unawaited(ref.read(remoteConfigProvider).refresh(force: true));
      },
    );
  }
}
