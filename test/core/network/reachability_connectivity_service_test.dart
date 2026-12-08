import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_bedrock/core/network/connectivity/connectivity_service.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeInterface implements ConnectivityService {
  _FakeInterface({this.up = true});
  bool up;
  final _changes = StreamController<bool>.broadcast(sync: true);
  // A single bool reads clearest here.
  // ignore: avoid_positional_boolean_parameters
  void set(bool value) {
    up = value;
    _changes.add(value);
  }

  @override
  Future<bool> isOnline() async => up;
  @override
  Stream<bool> get onlineChanges => _changes.stream;
}

class _FakeProbe {
  _FakeProbe({this.result = true});
  bool result;
  int calls = 0;
  Completer<bool>? hold;
  Future<bool> call() {
    calls++;
    return hold?.future ?? Future.value(result);
  }
}

void main() {
  late _FakeInterface interface;
  late _FakeProbe probe;
  late ReachabilityConnectivityService service;
  late List<bool> events;

  void setUpService(FakeAsync async, {bool up = true, bool reachable = true}) {
    interface = _FakeInterface(up: up);
    probe = _FakeProbe(result: reachable);
    service = ReachabilityConnectivityService(
      interface: interface,
      probe: probe.call,
    );
    events = [];
    service.onlineChanges.listen(events.add);
    async.flushMicrotasks();
  }

  bool? read(FakeAsync async) {
    bool? value;
    unawaited(service.isOnline().then((v) => value = v));
    async.flushMicrotasks();
    return value;
  }

  test('constructing it does not touch the interface', () {
    final throwing = _ThrowingInterface();
    ReachabilityConnectivityService(
      interface: throwing,
      probe: () async => true,
    );
    expect(throwing.touched, isFalse);
  });

  test('the first read probes and reports the result', () {
    fakeAsync((async) {
      setUpService(async, reachable: false);
      expect(read(async), isFalse);
      expect(probe.calls, 1);
      expect(events, [false]);
    });
  });

  test('a known result is reused without probing again', () {
    fakeAsync((async) {
      setUpService(async);
      expect(read(async), isTrue);
      expect(read(async), isTrue);
      expect(probe.calls, 1);
    });
  });

  test('unreachable re-probes on the backoff schedule and resets', () {
    fakeAsync((async) {
      setUpService(async, reachable: false);
      read(async);
      async.elapse(const Duration(milliseconds: 1999));
      expect(probe.calls, 1);
      async.elapse(const Duration(milliseconds: 1));
      expect(probe.calls, 2);
      async.elapse(const Duration(seconds: 4));
      expect(probe.calls, 3);
      async.elapse(const Duration(seconds: 8));
      expect(probe.calls, 4);
      probe.result = true;
      async.elapse(const Duration(seconds: 16));
      expect(probe.calls, 5);
      expect(events, [false, true]);
      async.elapse(const Duration(minutes: 10));
      expect(probe.calls, 5, reason: 'no heartbeat while reachable');
      probe.result = false;
      unawaited(service.checkNow());
      async.flushMicrotasks();
      expect(probe.calls, 6);
      async.elapse(const Duration(milliseconds: 1999));
      expect(probe.calls, 6);
      async.elapse(const Duration(milliseconds: 1));
      expect(probe.calls, 7, reason: 'the backoff restarts at 2s');
    });
  });

  test('the backoff caps at 60 seconds', () {
    fakeAsync((async) {
      setUpService(async, reachable: false);
      read(async);
      async.elapse(const Duration(seconds: 2 + 4 + 8 + 16 + 32));
      expect(probe.calls, 6);
      async.elapse(const Duration(seconds: 60));
      expect(probe.calls, 7);
      async.elapse(const Duration(seconds: 60));
      expect(probe.calls, 8);
    });
  });

  test('the interface going down is offline at once and stops probing', () {
    fakeAsync((async) {
      setUpService(async, reachable: false);
      read(async);
      interface.set(false);
      async.flushMicrotasks();
      expect(read(async), isFalse);
      async.elapse(const Duration(minutes: 10));
      expect(probe.calls, 1);
    });
  });

  test('a reachable app goes offline when the interface drops', () {
    fakeAsync((async) {
      setUpService(async);
      read(async);
      interface.set(false);
      async.flushMicrotasks();
      expect(events, [true, false]);
    });
  });

  test('the interface coming up is online only once the probe answers', () {
    fakeAsync((async) {
      setUpService(async, up: false);
      expect(read(async), isFalse);
      expect(probe.calls, 0);
      probe.hold = Completer<bool>();
      interface.set(true);
      async.flushMicrotasks();
      expect(probe.calls, 1);
      expect(events, isEmpty);
      probe.hold!.complete(true);
      async.flushMicrotasks();
      expect(events, [true]);
    });
  });

  test('a probe answer is ignored once the interface has dropped', () {
    fakeAsync((async) {
      setUpService(async);
      probe.hold = Completer<bool>();
      bool? result;
      unawaited(service.isOnline().then((v) => result = v));
      async.flushMicrotasks();
      interface.set(false);
      probe.hold!.complete(true);
      async.flushMicrotasks();
      expect(result, isFalse);
      expect(events.last, isFalse);
    });
  });

  test('pause stops the backoff; resume probes', () {
    fakeAsync((async) {
      setUpService(async, reachable: false);
      read(async);
      service.pause();
      async.elapse(const Duration(minutes: 10));
      expect(probe.calls, 1);
      service.resume();
      async.flushMicrotasks();
      expect(probe.calls, 2);
    });
  });

  test('checkNow joins a probe already running', () {
    fakeAsync((async) {
      setUpService(async);
      probe.hold = Completer<bool>();
      unawaited(service.checkNow());
      unawaited(service.checkNow());
      unawaited(service.isOnline());
      async.flushMicrotasks();
      expect(probe.calls, 1);
      probe.hold!.complete(true);
      async.flushMicrotasks();
    });
  });

  test('reportSuccess is online at once and stops the backoff', () {
    fakeAsync((async) {
      setUpService(async, reachable: false);
      read(async);
      service.reportSuccess();
      async.flushMicrotasks();
      expect(events, [false, true]);
      expect(read(async), isTrue);
      async.elapse(const Duration(minutes: 10));
      expect(probe.calls, 1);
    });
  });

  test('a throwing probe counts as unreachable', () {
    fakeAsync((async) {
      interface = _FakeInterface();
      service = ReachabilityConnectivityService(
        interface: interface,
        probe: () async => throw Exception('boom'),
      );
      expect(read(async), isFalse);
      unawaited(service.dispose());
      async.flushMicrotasks();
    });
  });

  test('a stale probe cannot overwrite reportSuccess', () {
    fakeAsync((async) {
      setUpService(async, reachable: false);
      read(async);
      probe.hold = Completer<bool>();
      unawaited(service.checkNow());
      async.flushMicrotasks();
      expect(probe.calls, 2);
      service.reportSuccess();
      async.flushMicrotasks();
      probe.hold!.complete(false);
      async.flushMicrotasks();
      expect(events, [false, true]);
      async.elapse(const Duration(minutes: 10));
      expect(probe.calls, 2, reason: 'no backoff probe is scheduled');
    });
  });

  test('interface up starts a fresh probe, not one begun before the drop', () {
    fakeAsync((async) {
      setUpService(async);
      final a = Completer<bool>();
      probe.hold = a;
      unawaited(service.isOnline());
      async.flushMicrotasks();
      expect(probe.calls, 1);
      interface.set(false);
      final b = Completer<bool>();
      probe.hold = b;
      interface.set(true);
      async.flushMicrotasks();
      expect(probe.calls, 2);
      a.complete(false);
      async.flushMicrotasks();
      expect(events, [false]);
      b.complete(true);
      async.flushMicrotasks();
      expect(events, [false, true]);
      async.elapse(const Duration(minutes: 10));
      expect(probe.calls, 2);
    });
  });

  test('interface up while paused does not probe until resume', () {
    fakeAsync((async) {
      setUpService(async);
      read(async);
      expect(probe.calls, 1);
      service.pause();
      interface.set(false);
      interface.set(true);
      async.flushMicrotasks();
      expect(probe.calls, 1);
      service.resume();
      async.flushMicrotasks();
      expect(probe.calls, 2);
    });
  });

  test('a repeated interface-up event joins the probe already running', () {
    // connectivity_plus on Android sends its current state on listen, after
    // the first read has already started a probe.
    fakeAsync((async) {
      interface = _FakeInterface();
      final probes = <Completer<bool>>[];
      service = ReachabilityConnectivityService(
        interface: interface,
        probe: () {
          final c = Completer<bool>();
          probes.add(c);
          return c.future;
        },
      );
      events = [];
      service.onlineChanges.listen(events.add);
      bool? first;
      unawaited(service.isOnline().then((v) => first = v));
      async.flushMicrotasks();
      expect(probes, hasLength(1));
      interface.set(true);
      async.flushMicrotasks();
      expect(probes, hasLength(1), reason: 'no second probe');
      probes.single.complete(true);
      async.flushMicrotasks();
      expect(first, isTrue);
      expect(events, [true]);
      async.elapse(const Duration(minutes: 10));
      expect(probes, hasLength(1));
    });
  });

  test('a caller of a probe made stale by a flap gets the fresh answer', () {
    fakeAsync((async) {
      interface = _FakeInterface();
      final probes = <Completer<bool>>[];
      service = ReachabilityConnectivityService(
        interface: interface,
        probe: () {
          final c = Completer<bool>();
          probes.add(c);
          return c.future;
        },
      );
      events = [];
      service.onlineChanges.listen(events.add);
      bool? result;
      unawaited(service.isOnline().then((v) => result = v));
      async.flushMicrotasks();
      expect(probes, hasLength(1));
      interface
        ..set(false)
        ..set(true);
      async.flushMicrotasks();
      expect(probes, hasLength(2));
      probes.first.complete(false);
      async.flushMicrotasks();
      expect(result, isNull, reason: 'it waits for the fresh probe');
      probes.last.complete(true);
      async.flushMicrotasks();
      expect(result, isTrue);
      expect(probes, hasLength(2));
      expect(events, [false, true]);
    });
  });

  test('resume without a pause does not probe', () {
    fakeAsync((async) {
      setUpService(async);
      read(async);
      expect(probe.calls, 1);
      service.resume();
      async.flushMicrotasks();
      expect(probe.calls, 1, reason: 'inactive -> resumed is not a return');
      service
        ..pause()
        ..resume();
      async.flushMicrotasks();
      expect(probe.calls, 2);
    });
  });

  test('an empty backoff is rejected', () {
    expect(
      () => ReachabilityConnectivityService(
        interface: _FakeInterface(),
        probe: () async => true,
        backoff: const [],
      ),
      throwsAssertionError,
    );
  });

  test('isOnline after dispose is false and does not probe', () {
    fakeAsync((async) {
      setUpService(async);
      unawaited(service.dispose());
      async.flushMicrotasks();
      expect(read(async), isFalse);
      expect(probe.calls, 0);
    });
  });

  test('dispose cancels the backoff and runs onDispose', () async {
    var disposed = false;
    late Future<void> disposing;
    fakeAsync((async) {
      interface = _FakeInterface();
      probe = _FakeProbe(result: false);
      service = ReachabilityConnectivityService(
        interface: interface,
        probe: probe.call,
        onDispose: () => disposed = true,
      );
      read(async);
      disposing = service.dispose();
      async.elapse(const Duration(minutes: 10));
      expect(probe.calls, 1);
    });
    // Cancelling the subscription completes on the real microtask queue,
    // outside fakeAsync's reach.
    await disposing;
    expect(disposed, isTrue);
  });
}

class _ThrowingInterface implements ConnectivityService {
  bool touched = false;
  @override
  Future<bool> isOnline() {
    touched = true;
    throw StateError('touched');
  }

  @override
  Stream<bool> get onlineChanges {
    touched = true;
    throw StateError('touched');
  }
}
