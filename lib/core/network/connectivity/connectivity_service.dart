import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Whether the device has a network interface up. Interface-level, like the
/// browser's `navigator.onLine`: Wi-Fi without internet still reads as
/// online, and failed requests still surface as `NetworkException`.
abstract interface class ConnectivityService {
  Future<bool> isOnline();
  Stream<bool> get onlineChanges;
}

/// `connectivity_plus` result → online. An empty list (unknown) counts as
/// online so a platform quirk never shows a false offline banner.
bool isOnlineResult(List<ConnectivityResult> results) =>
    results.isEmpty || results.any((r) => r != ConnectivityResult.none);

class ConnectivityPlusService implements ConnectivityService {
  ConnectivityPlusService(this._connectivity);

  final Connectivity _connectivity;

  @override
  Future<bool> isOnline() async {
    try {
      return isOnlineResult(await _connectivity.checkConnectivity());
    } on Object {
      // No plugin (unit tests) or a platform error: assume online rather
      // than block retries or show a false banner.
      return true;
    }
  }

  @override
  Stream<bool> get onlineChanges =>
      _connectivity.onConnectivityChanged.map(isOnlineResult);
}

/// Used when no [ConnectivityService] is registered (widget tests that pump
/// `App` with provider overrides only, the catalog). Always online.
class AssumeOnlineConnectivityService implements ConnectivityService {
  const AssumeOnlineConnectivityService();

  @override
  Future<bool> isOnline() async => true;

  @override
  Stream<bool> get onlineChanges => const Stream.empty();
}

/// Online status with a grace period before going offline: Android briefly
/// reports no network during a Wi-Fi ↔ mobile handoff. Going online is
/// immediate and cancels a pending offline. Emits only on change.
Stream<bool> onlineStatus(
  ConnectivityService service, {
  Duration offlineGrace = const Duration(seconds: 2),
}) {
  late final StreamController<bool> controller;
  StreamSubscription<bool>? subscription;
  Timer? pendingOffline;
  bool? last;
  var sawChange = false;

  // A single bool reads clearest here.
  // ignore: avoid_positional_boolean_parameters
  void emit(bool online) {
    if (online == last) return;
    last = online;
    controller.add(online);
  }

  // A single bool reads clearest here.
  // ignore: avoid_positional_boolean_parameters
  void apply(bool online) {
    if (online) {
      pendingOffline?.cancel();
      pendingOffline = null;
      emit(true);
    } else if (last != false && pendingOffline == null) {
      pendingOffline = Timer(offlineGrace, () {
        pendingOffline = null;
        emit(false);
      });
    }
  }

  controller = StreamController<bool>(
    onListen: () {
      subscription = service.onlineChanges.listen(
        (online) {
          sawChange = true;
          apply(online);
        },
        onError: (Object _) {},
      );
      unawaited(
        service.isOnline().then(
          (online) {
            if (!sawChange) apply(online);
          },
          onError: (Object _) {
            if (!sawChange) apply(true);
          },
        ),
      );
    },
    onCancel: () async {
      pendingOffline?.cancel();
      await subscription?.cancel();
    },
  );
  return controller.stream;
}
