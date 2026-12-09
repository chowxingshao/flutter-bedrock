import 'dart:async';

import 'package:flutter_bedrock/core/network/connectivity/connectivity_service.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _Interface implements ConnectivityService {
  final controller = StreamController<bool>.broadcast();
  @override
  Future<bool> isOnline() async => true;
  @override
  Stream<bool> get onlineChanges => controller.stream;
}

void main() {
  test('snapshot reports the last probe and the backoff step', () async {
    var reachable = false;
    final now = DateTime.utc(2026, 12, 9, 10);
    final service = ReachabilityConnectivityService(
      interface: _Interface(),
      probe: () async => reachable,
      backoff: const [Duration(hours: 1)],
      now: () => now,
    );
    addTearDown(service.dispose);

    expect(service.snapshot.lastProbeAt, isNull);
    expect(service.snapshot.backoffStep, 0);

    expect(await service.isOnline(), isFalse);
    var snapshot = service.snapshot;
    expect(snapshot.interfaceUp, isTrue);
    expect(snapshot.reachable, isFalse);
    expect(snapshot.lastProbeAt, now);
    expect(snapshot.backoffStep, 1);

    reachable = true;
    await service.checkNow();
    snapshot = service.snapshot;
    expect(snapshot.reachable, isTrue);
    expect(snapshot.backoffStep, 0);
  });
}
