import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_bedrock/core/network/connectivity/connectivity_service.dart';

/// What the network layer tells the reachability check about real requests.
abstract interface class ReachabilityReporter {
  /// Probes now, or joins a probe already running. Call it when a request
  /// fails to connect or times out.
  Future<void> checkNow();

  /// A request got an HTTP reply, so the backend is reachable.
  void reportSuccess();
}

/// What the reachability check knows right now (read-only; the debug
/// drawer shows it).
@immutable
class ReachabilitySnapshot {
  const ReachabilitySnapshot({
    required this.interfaceUp,
    required this.reachable,
    required this.lastProbeAt,
    required this.backoffStep,
  });

  /// `null` until the interface was first read.
  final bool? interfaceUp;

  /// `null` until a probe finished (or after the interface dropped).
  final bool? reachable;
  final DateTime? lastProbeAt;

  /// Retries scheduled since the backend was last reachable.
  final int backoffStep;
}

/// Online only when a network interface is up **and** the backend answers.
///
/// Wraps the interface-level [ConnectivityService] (Wi-Fi without internet
/// reads as online there) and confirms reachability with [probe]: at the
/// first read, when the interface comes up, on [resume], on [checkNow], and
/// while unreachable on a backoff schedule (2s, 4s, 8s, 16s, 32s, then every
/// 60s). Nothing probes while reachable or after [pause]. The interface
/// stream is subscribed on first use, so constructing it touches no plugin.
class ReachabilityConnectivityService
    implements ConnectivityService, ReachabilityReporter {
  ReachabilityConnectivityService({
    required ConnectivityService interface,
    required Future<bool> Function() probe,
    List<Duration> backoff = defaultBackoff,
    void Function()? onDispose,
    DateTime Function()? now,
  }) : assert(backoff.isNotEmpty, 'backoff needs at least one delay'),
       _interface = interface,
       _probe = probe,
       _backoff = backoff,
       _onDispose = onDispose,
       _now = now ?? DateTime.now;

  static const defaultBackoff = <Duration>[
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
    Duration(seconds: 16),
    Duration(seconds: 32),
    Duration(seconds: 60),
  ];

  final ConnectivityService _interface;
  final Future<bool> Function() _probe;
  final List<Duration> _backoff;
  final void Function()? _onDispose;
  final DateTime Function() _now;
  final StreamController<bool> _changes = StreamController<bool>.broadcast();

  StreamSubscription<bool>? _interfaceSubscription;
  bool? _interfaceUp;
  bool? _reachable;
  DateTime? _lastProbeAt;
  bool? _lastEmitted;
  bool _foreground = true;
  bool _disposed = false;
  Future<bool>? _inFlight;
  int _inFlightEpoch = 0;
  // Bumped when the interface changes or a request proves the backend is
  // reachable; a probe that started in an older epoch is stale and dropped.
  int _epoch = 0;
  Timer? _retry;
  int _step = 0;

  /// The current reachability state, for diagnostics.
  ReachabilitySnapshot get snapshot => ReachabilitySnapshot(
    interfaceUp: _interfaceUp,
    reachable: _reachable,
    lastProbeAt: _lastProbeAt,
    backoffStep: _step,
  );

  @override
  Stream<bool> get onlineChanges {
    _start();
    return _changes.stream;
  }

  @override
  Future<bool> isOnline() async {
    if (_disposed) return false;
    _start();
    if (_interfaceUp == null) {
      final up = await _interfaceOnline();
      _interfaceUp ??= up;
    }
    if (_interfaceUp == false) return false;
    return _reachable ?? await _runProbe();
  }

  @override
  Future<void> checkNow() async {
    _start();
    if (_disposed || _interfaceUp == false) return;
    await _runProbe();
  }

  @override
  void reportSuccess() {
    if (_disposed || _interfaceUp == false) return;
    _epoch++;
    if (_reachable == true) return;
    _resetBackoff();
    _reachable = true;
    _emit();
  }

  /// The app went to the background: stop the backoff.
  void pause() {
    _foreground = false;
    _retry?.cancel();
    _retry = null;
  }

  /// The app came back from [pause]: probe again if anything is listening.
  /// A resume without a pause (the notification shade or a system dialog
  /// only made the app inactive) does nothing.
  void resume() {
    final wasPaused = !_foreground;
    _foreground = true;
    if (!wasPaused || _disposed || _interfaceSubscription == null) return;
    if (_interfaceUp == false) return;
    unawaited(_runProbe());
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _retry?.cancel();
    _retry = null;
    try {
      await _interfaceSubscription?.cancel();
    } finally {
      // Not awaited: a listener that is paused would otherwise hold dispose
      // open.
      unawaited(_changes.close());
      _onDispose?.call();
    }
  }

  void _start() {
    if (_disposed || _interfaceSubscription != null) return;
    _interfaceSubscription = _interface.onlineChanges.listen(
      _onInterface,
      onError: (Object _) {},
    );
  }

  Future<bool> _interfaceOnline() async {
    try {
      return await _interface.isOnline();
    } on Object {
      return true;
    }
  }

  void _onInterface(bool up) {
    if (up == _interfaceUp) {
      // No change, e.g. connectivity_plus's initial event on Android, which
      // arrives after the first read started a probe: join it, do not
      // invalidate it.
      if (up && _reachable != true && _foreground) unawaited(_runProbe());
      return;
    }
    _interfaceUp = up;
    _epoch++;
    if (!up) {
      _resetBackoff();
      _reachable = null;
      _emit();
      return;
    }
    if (_foreground) unawaited(_runProbe());
  }

  Future<bool> _runProbe() {
    final running = _inFlight;
    if (running != null && _inFlightEpoch == _epoch) return running;
    final epoch = _inFlightEpoch = _epoch;
    late final Future<bool> started;
    started = _probeOnce(epoch).whenComplete(() {
      if (identical(_inFlight, started)) _inFlight = null;
    });
    return _inFlight = started;
  }

  Future<bool> _probeOnce(int epoch) async {
    bool reachable;
    try {
      reachable = await _probe();
    } on Object {
      reachable = false;
    }
    if (_disposed || _interfaceUp == false) return false;
    // Stale: answer with what a newer probe or reportSuccess found, or wait
    // for the probe of the current epoch. Each wait follows a real interface
    // change, so this cannot loop on its own.
    if (epoch != _epoch) return _reachable ?? await _runProbe();
    _lastProbeAt = _now();
    _reachable = reachable;
    if (reachable) {
      _resetBackoff();
    } else {
      _scheduleRetry();
    }
    _emit();
    return reachable;
  }

  void _scheduleRetry() {
    if (!_foreground || _retry != null || _disposed) return;
    final delay = _backoff[math.min(_step, _backoff.length - 1)];
    _step++;
    _retry = Timer(delay, () {
      _retry = null;
      unawaited(_runProbe());
    });
  }

  void _resetBackoff() {
    _retry?.cancel();
    _retry = null;
    _step = 0;
  }

  void _emit() {
    final bool online;
    if (_interfaceUp == false) {
      online = false;
    } else if (_reachable != null) {
      online = _reachable!;
    } else {
      return;
    }
    if (online == _lastEmitted || _changes.isClosed) return;
    _lastEmitted = online;
    _changes.add(online);
  }
}
