import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_bedrock/core/network/connectivity/connectivity_service.dart';

/// What the network layer tells the reachability check about real requests.
abstract interface class ReachabilityReporter {
  /// Probes now, or joins a probe already running. Call it when a request
  /// fails to connect or times out.
  Future<void> checkNow();

  /// A request got an HTTP reply, so the backend is reachable.
  void reportSuccess();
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
  }) : _interface = interface,
       _probe = probe,
       _backoff = backoff,
       _onDispose = onDispose;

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
  final StreamController<bool> _changes = StreamController<bool>.broadcast();

  StreamSubscription<bool>? _interfaceSubscription;
  bool? _interfaceUp;
  bool? _reachable;
  bool? _lastEmitted;
  bool _foreground = true;
  bool _disposed = false;
  Future<bool>? _inFlight;
  Timer? _retry;
  int _step = 0;

  @override
  Stream<bool> get onlineChanges {
    _start();
    return _changes.stream;
  }

  @override
  Future<bool> isOnline() async {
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
    if (_disposed || _interfaceUp == false || _reachable == true) return;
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

  /// The app came back: probe again if anything is listening.
  void resume() {
    _foreground = true;
    if (_disposed || _interfaceSubscription == null) return;
    if (_interfaceUp == false) return;
    unawaited(_runProbe());
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _retry?.cancel();
    _retry = null;
    await _interfaceSubscription?.cancel();
    // Not awaited: close() on a never-listened broadcast controller never
    // completes, which would skip onDispose.
    unawaited(_changes.close());
    _onDispose?.call();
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
    _interfaceUp = up;
    if (!up) {
      _resetBackoff();
      _reachable = null;
      _emit();
      return;
    }
    unawaited(_runProbe());
  }

  Future<bool> _runProbe() =>
      _inFlight ??= _probeOnce().whenComplete(() => _inFlight = null);

  Future<bool> _probeOnce() async {
    bool reachable;
    try {
      reachable = await _probe();
    } on Object {
      reachable = false;
    }
    if (_disposed || _interfaceUp == false) return false;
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
