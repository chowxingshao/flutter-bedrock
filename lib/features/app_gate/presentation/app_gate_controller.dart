import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/features/app_gate/data/app_gate_providers.dart';
import 'package:flutter_bedrock/features/app_gate/domain/app_version.dart';
import 'package:flutter_bedrock/features/app_gate/domain/gate_state.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The gate to show, and whether a check is running (the maintenance
/// screen's Try again shows loading).
@immutable
class AppGateStatus {
  const AppGateStatus(this.gate, {this.checking = false});

  final GateState gate;
  final bool checking;

  AppGateStatus copyWith({GateState? gate, bool? checking}) =>
      AppGateStatus(gate ?? this.gate, checking: checking ?? this.checking);
}

/// Read only while app gates are on (`appGatesEnabledProvider`).
final appGateProvider = NotifierProvider<AppGateController, AppGateStatus>(
  AppGateController.new,
);

/// Applies the stored policy at once, then checks the backend in the
/// background; re-checks on resume and on retry (docs/app-gates.md).
class AppGateController extends Notifier<AppGateStatus> {
  static const resumeInterval = Duration(minutes: 5);

  VersionPolicy? _policy;
  DateTime? _lastAttempt;
  Future<void>? _inFlight;
  int _latest = 0;

  @override
  AppGateStatus build() {
    _policy = ref.read(versionPolicyStoreProvider).readPolicy();
    unawaited(Future.microtask(_refresh));
    return AppGateStatus(_evaluate());
  }

  /// When the last check started (null before the first). Read-only.
  DateTime? get lastCheckedAt => _lastAttempt;

  /// Checks now. A check already running is superseded: its answer is
  /// discarded.
  Future<void> retry() => _start();

  /// Checks after the app resumes: always while blocked, otherwise when the
  /// last check was [resumeInterval] ago or more. Joins a running check.
  Future<void> onResume() {
    final last = _lastAttempt;
    final due =
        state.gate.blocking ||
        last == null ||
        ref.read(appGateClockProvider)().difference(last) >= resumeInterval;
    return due ? _refresh() : Future<void>.value();
  }

  /// Later on the update prompt: remember this recommended version.
  Future<void> dismissUpdate() async {
    final gate = state.gate;
    if (gate is! GateUpdateAvailable) return;
    await ref.read(versionPolicyStoreProvider).writeDismissed(gate.recommended);
    if (!ref.mounted) return;
    state = state.copyWith(gate: _evaluate());
  }

  GateState _evaluate() => evaluateGate(
    policy: _policy,
    installed: AppVersion.tryParse(ref.read(appInfoProvider).version),
    dismissedRecommended: ref.read(versionPolicyStoreProvider).readDismissed(),
    fallbackStoreUrl: ref.read(fallbackStoreUrlProvider),
  );

  Future<void> _refresh() {
    if (!ref.mounted) return Future<void>.value();
    return _inFlight ?? _start();
  }

  Future<void> _start() {
    final id = ++_latest;
    _lastAttempt = ref.read(appGateClockProvider)();
    state = state.copyWith(checking: true);
    late final Future<void> run;
    run = _fetch(id).whenComplete(() {
      if (identical(_inFlight, run)) _inFlight = null;
    });
    _inFlight = run;
    return run;
  }

  Future<void> _fetch(int id) async {
    try {
      final Result<VersionPolicy> result;
      try {
        result = await ref.read(versionPolicyRepositoryProvider).fetch();
      } on Object catch (error) {
        // A source that throws instead of returning a Failure (for example a
        // remote-config SDK) counts as a failed check.
        _warnFailed(error);
        return;
      }
      if (!ref.mounted || id != _latest) return;
      switch (result) {
        case Success(:final value):
          _policy = value;
          try {
            await ref.read(versionPolicyStoreProvider).writePolicy(value);
          } on Object catch (error) {
            // Best effort: the new policy still applies to this process.
            _log.warning(
              'Could not store the app gate policy',
              context: {'error': error.runtimeType.toString()},
            );
          }
        case Failure(:final error):
          _warnFailed(error);
      }
    } finally {
      // Always settle the latest check, so `checking` never sticks.
      if (ref.mounted && id == _latest) state = AppGateStatus(_evaluate());
    }
  }

  AppLogger get _log => ref.read(loggerProvider);

  /// Type and status only: never the message, body or URL.
  void _warnFailed(Object error) => _log.warning(
    'App gate check failed; keeping the last known policy',
    context: {
      'error': error.runtimeType.toString(),
      if (error is ServerException && error.statusCode != null)
        'status': '${error.statusCode}',
    },
  );
}
