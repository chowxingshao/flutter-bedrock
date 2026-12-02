import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_bedrock/core/network/connectivity/connectivity_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockConnectivity extends Mock implements Connectivity {}

class _FakeService implements ConnectivityService {
  _FakeService({this.initial = true});
  final bool initial;
  final _changes = StreamController<bool>.broadcast();
  // A single bool reads clearest here.
  // ignore: avoid_positional_boolean_parameters
  void emit(bool online) => _changes.add(online);
  @override
  Future<bool> isOnline() async => initial;
  @override
  Stream<bool> get onlineChanges => _changes.stream;
}

void main() {
  group('isOnlineResult', () {
    test('none alone is offline; any interface is online', () {
      expect(isOnlineResult([ConnectivityResult.none]), isFalse);
      expect(isOnlineResult([ConnectivityResult.wifi]), isTrue);
      expect(
        isOnlineResult([ConnectivityResult.none, ConnectivityResult.mobile]),
        isTrue,
      );
      expect(isOnlineResult(const []), isTrue, reason: 'unknown = online');
    });
  });

  group('ConnectivityPlusService', () {
    test('maps checks and changes', () async {
      final connectivity = _MockConnectivity();
      when(
        connectivity.checkConnectivity,
      ).thenAnswer((_) async => [ConnectivityResult.none]);
      when(() => connectivity.onConnectivityChanged).thenAnswer(
        (_) => Stream.fromIterable([
          [ConnectivityResult.wifi],
          [ConnectivityResult.none],
        ]),
      );
      final service = ConnectivityPlusService(connectivity);
      expect(await service.isOnline(), isFalse);
      expect(await service.onlineChanges.toList(), [true, false]);
    });

    test('a failing platform check assumes online', () async {
      final connectivity = _MockConnectivity();
      when(connectivity.checkConnectivity).thenThrow(Exception('no plugin'));
      expect(await ConnectivityPlusService(connectivity).isOnline(), isTrue);
    });
  });

  group('onlineStatus', () {
    test('starts from the initial check', () {
      fakeAsync((async) {
        final values = <bool>[];
        onlineStatus(_FakeService()).listen(values.add);
        async.flushMicrotasks();
        expect(values, [true]);
      });
    });

    test('goes offline only after the grace period', () {
      fakeAsync((async) {
        final service = _FakeService();
        final values = <bool>[];
        onlineStatus(service).listen(values.add);
        async.flushMicrotasks();
        service.emit(false);
        async.elapse(const Duration(milliseconds: 1999));
        expect(values, [true]);
        async.elapse(const Duration(milliseconds: 1));
        expect(values, [true, false]);
      });
    });

    test('a flap shorter than the grace period never shows offline', () {
      fakeAsync((async) {
        final service = _FakeService();
        final values = <bool>[];
        onlineStatus(service).listen(values.add);
        async.flushMicrotasks();
        service.emit(false);
        async.elapse(const Duration(milliseconds: 500));
        service.emit(true);
        async.elapse(const Duration(seconds: 5));
        expect(values, [true]);
      });
    });

    test('coming back online is immediate', () {
      fakeAsync((async) {
        final service = _FakeService(initial: false);
        final values = <bool>[];
        onlineStatus(service).listen(values.add);
        async.elapse(const Duration(seconds: 2));
        expect(values, [false]);
        service.emit(true);
        async.flushMicrotasks();
        expect(values, [false, true]);
      });
    });

    test('the assume-online fallback reports online and never changes', () {
      fakeAsync((async) {
        final values = <bool>[];
        onlineStatus(
          const AssumeOnlineConnectivityService(),
        ).listen(values.add);
        async.elapse(const Duration(seconds: 5));
        expect(values, [true]);
      });
    });
  });
}
