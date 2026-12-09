import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/review/review_policy.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/debug/debug_format.dart';
import 'package:flutter_bedrock/debug/debug_providers.dart';
import 'package:flutter_bedrock/debug/panels/debug_section.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_bedrock/features/app_gate/data/app_gate_providers.dart';
import 'package:flutter_bedrock/features/app_gate/domain/gate_state.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One card per service; each is hidden while its service is off.
class ServicesPanel extends ConsumerWidget {
  const ServicesPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListView(
    padding: const EdgeInsets.all(AppSpacing.md),
    children: const [
      _GateCard(),
      _ConnectivityCard(),
      _RemoteConfigCard(),
      _AnalyticsCard(),
      _ReviewCard(),
      _PrivacyCard(),
      _PinningCard(),
    ],
  );
}

String _yesNo(bool? value) => switch (value) {
  true => 'yes',
  false => 'no',
  null => '—',
};

String _date(DateTime? date) => date == null
    ? 'never'
    : '${date.year.toString().padLeft(4, '0')}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';

class _GateCard extends ConsumerWidget {
  const _GateCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(appGatesEnabledProvider)) return const SizedBox.shrink();
    final status = ref.watch(appGateProvider);
    final lastChecked = ref.read(appGateProvider.notifier).lastCheckedAt;
    final backend = ref.watch(mockBackendProvider);
    final gate = switch (status.gate) {
      GateOpen() => 'open',
      GateUpdateAvailable() => 'update available',
      GateForceUpdate() => 'force update',
      GateMaintenance() => 'maintenance',
    };
    return DebugSection(
      title: 'App gate',
      children: [
        DebugValueRow('Gate', gate),
        DebugValueRow('Checking', _yesNo(status.checking)),
        DebugValueRow('Last checked', formatDebugTime(lastChecked)),
        if (backend != null)
          DebugValueRow('Mock scenario', backend.gateScenario.name),
      ],
    );
  }
}

class _ConnectivityCard extends ConsumerStatefulWidget {
  const _ConnectivityCard();

  @override
  ConsumerState<_ConnectivityCard> createState() => _ConnectivityCardState();
}

class _ConnectivityCardState extends ConsumerState<_ConnectivityCard> {
  Future<void> _refresh() async {
    await ref.read(reachabilityProvider)?.checkNow();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final online = ref.watch(onlineStatusProvider).value;
    final snapshot = ref.watch(reachabilityProvider)?.snapshot;
    return DebugSection(
      title: 'Connectivity',
      children: [
        DebugValueRow('Online', online == null ? 'checking' : _yesNo(online)),
        if (snapshot != null) ...[
          DebugValueRow('Interface up', _yesNo(snapshot.interfaceUp)),
          DebugValueRow('Reachable', _yesNo(snapshot.reachable)),
          DebugValueRow('Last probe', formatDebugTime(snapshot.lastProbeAt)),
          DebugValueRow('Backoff step', '${snapshot.backoffStep}'),
          const SizedBox(height: AppSpacing.sm),
          AppButton(
            label: 'Refresh',
            variant: AppButtonVariant.outlined,
            onPressed: _refresh,
          ),
        ],
      ],
    );
  }
}

class _RemoteConfigCard extends ConsumerWidget {
  const _RemoteConfigCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(remoteConfigProvider);
    if (!config.isEnabled) return const SizedBox.shrink();
    return StreamBuilder<Set<String>>(
      stream: config.changes,
      builder: (context, _) {
        final entries = config.values.entries.toList()
          ..sort((a, b) => a.key.compareTo(b.key));
        return DebugSection(
          title: 'Remote config',
          children: [
            DebugValueRow(
              'Last fetched',
              formatDebugTime(config.lastFetchedAt),
            ),
            if (entries.isEmpty) const DebugValueRow('Values', 'No values'),
            for (final entry in entries)
              DebugValueRow(entry.key, '${entry.value}'),
          ],
        );
      },
    );
  }
}

class _AnalyticsCard extends ConsumerWidget {
  const _AnalyticsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analytics = ref.watch(analyticsProvider);
    if (!analytics.isEnabled) return const SizedBox.shrink();
    final recorder = ref.watch(recordingAnalyticsSinkProvider);
    return DebugSection(
      title: 'Analytics',
      children: [
        DebugValueRow('Consent', analytics.consented ? 'on' : 'off'),
        if (recorder != null)
          ListenableBuilder(
            listenable: recorder,
            builder: (context, _) {
              final events = recorder.events;
              if (events.isEmpty) {
                return const DebugValueRow('Events', 'No events yet');
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final event in events)
                    DebugValueRow(
                      event.name,
                      '${formatDebugTime(event.at)}  '
                      '${event.params.entries.map((e) => "${e.key}: ${e.value}").join(", ")}',
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _ReviewCard extends ConsumerWidget {
  const _ReviewCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(reviewPrompterProvider).isEnabled) {
      return const SizedBox.shrink();
    }
    final store = ref.watch(keyValueStoreProvider);
    final env = ref.watch(envProvider);
    final now = DateTime.now();
    final firstSeen = DateTime.tryParse(
      store.getString(PrefKeys.reviewFirstSeen) ?? '',
    );
    final events = store.getInt(PrefKeys.reviewSignificantEvents) ?? 0;
    final lastRequested = DateTime.tryParse(
      store.getString(PrefKeys.reviewLastRequested) ?? '',
    );
    final eligible = env == null
        ? null
        : ReviewPolicy(
            minDaysInstalled: env.reviewMinDays,
            minSignificantEvents: env.reviewMinEvents,
            cooldownDays: env.reviewCooldownDays,
          ).isEligible(
            ReviewState(
              firstSeen: firstSeen ?? now,
              significantEvents: events,
              lastRequested: lastRequested,
            ),
            now,
          );
    return DebugSection(
      title: 'Review',
      children: [
        DebugValueRow('First seen', formatDebugTime(firstSeen)),
        DebugValueRow('Significant events', '$events'),
        DebugValueRow('Last requested', formatDebugTime(lastRequested)),
        DebugValueRow('Eligible now', _yesNo(eligible)),
      ],
    );
  }
}

class _PrivacyCard extends ConsumerWidget {
  const _PrivacyCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) => DebugSection(
    title: 'Privacy screen',
    children: [
      DebugValueRow('Mode', ref.watch(privacyScreenModeProvider).name),
    ],
  );
}

class _PinningCard extends ConsumerWidget {
  const _PinningCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = ref.watch(envProvider);
    final pins = env?.certPins;
    if (env == null || !env.capabilities.certPinning || pins == null) {
      return const SizedBox.shrink();
    }
    final log = ref.watch(pinMismatchLogProvider);
    final status = pins.isExpired(DateTime.now())
        ? 'expired (not enforced)'
        : 'enforced';
    final hosts = pins.hosts.toList()..sort();
    return DebugSection(
      title: 'Certificate pinning',
      children: [
        DebugValueRow('Status', status),
        for (final host in hosts)
          DebugValueRow(host, '${pins.pinsFor(host)?.length ?? 0} pins'),
        DebugValueRow('Expires', _date(pins.expiresOn)),
        if (log != null)
          ListenableBuilder(
            listenable: log,
            builder: (context, _) {
              final entries = log.entries;
              if (entries.isEmpty) {
                return const DebugValueRow('Mismatches', 'None');
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final entry in entries)
                    DebugValueRow(
                      entry.host,
                      '${formatDebugTime(entry.at)}  '
                      'received ${entry.receivedPin}',
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}
