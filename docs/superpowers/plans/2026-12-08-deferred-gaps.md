# Closing Deferred Gaps Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Notification taps open the page their `deepLink` names through the route policy, and the offline banner means "the backend can't be reached" rather than "no network interface".

**Architecture:** Push: `PushNotificationService` implements a small `PushTapSource` interface that buffers a tap nobody is listening for; a pure `pushTapLocation()` turns a payload into an app-relative location; a `PushTapRouter`, started by `App` after the first frame, `go`es to shell tabs and `push`es everything else, leaving sign-in and permissions to the existing `bedrockRedirect`. Reachability: `ReachabilityConnectivityService` decorates the interface-level `ConnectivityService`, confirming reachability with an `HttpReachabilityProbe` (any HTTP reply = reachable) and backoff while unreachable; a `ReachabilityInterceptor` on the main Dio feeds it real request outcomes. Every existing consumer sees reachability through the unchanged `ConnectivityService` interface.

**Tech Stack:** Flutter 3.44.6, Riverpod 3.2.1 (manual providers), go_router 17.3.0, Dio 5, GetIt, `connectivity_plus` 7.3.1, `fake_async` 1.3.3 and `mocktail` (tests). No new dependencies.

**Spec:** `docs/superpowers/specs/2026-12-08-deferred-gaps-design.md`

## Global Constraints

- Android/iOS only. `lib/core` must not import `features/`, `demo/`, `catalog/` or `app/` (`dart run tool/check_architecture.dart`). Demo wiring (the mock adapter provider, the Settings switch, Reset demo) lives in `lib/demo` and `lib/app`.
- No dependency changes.
- Every user-facing string goes in `lib/l10n/app_en.arb`, `app_ms.arb` and `app_zh.arb`, then `flutter gen-l10n`. Unused ARB keys fail `test/l10n_test.dart`.
- App UI uses shared widgets from `lib/shared/widgets` (`AppSwitch`, not a raw `Switch`), semantic tokens and `AppIcons`.
- `ENABLE_REACHABILITY_CHECK` defaults to `true` in `Env.fromMap`; `AppCapabilities.reachabilityCheck` defaults to `false` in its constructor (direct construction in tests stays inert). `HEALTH_CHECK_PATH` defaults to `/`.
- Off switches: with `ENABLE_PUSH=false` nothing push-related is created (no `init()`, no `PushTapRouter`); with `ENABLE_REACHABILITY_CHECK=false` the registered `ConnectivityService` is the plain `ConnectivityPlusService` and no `ReachabilityInterceptor` is added.
- Push `deepLink` accepted only as an app-relative path that matches a `RoutePolicy`; every absolute URL is refused.
- Reachability backoff: 2s, 4s, 8s, 16s, 32s, then 60s repeatedly. Probe timeout 5 seconds. No probing while paused.
- Never log tokens or response bodies. The ignored-tap log line contains the raw `deepLink` only.
- Commits: Conventional Commits, through hooks with `git -c core.hooksPath=.githooks commit ...`, ending with `Co-Authored-By: Claude <your model name> <noreply@anthropic.com>` (name the model that wrote the commit).
- Never delete or rename `// bedrock:anchor` markers. Do not push.
- `lib/l10n/generated/*.dart` may get CRLF-only changes from Flutter builds on Windows; restore them with `git checkout -- lib/l10n/generated` if `git diff` shows only line-ending changes.
- Pixel goldens skip on Windows; they are compared on Linux CI. The Settings goldens are expected **not** to change (see deviations); if CI shows a Settings golden diff, regenerate through the `update-goldens` label (controller's job).
- Work on branch `feat/deferred-gaps` (already created; the spec is committed there as `301fea1`).

## Deviations from the spec (decided while planning)

1. The spec's `reportFailure()` is named `checkNow()`: the interceptor calls it on a connection failure and the Settings switch calls it so the banner reacts at once instead of waiting for the next backoff probe.
2. `ReachabilityInterceptor` also reports success for an error that carries a response (a 404 or 500 is a reply, so the backend is reachable), consistent with "any reply counts".
3. `ReachabilityConnectivityService` subscribes to the interface stream lazily (first `isOnline`, `onlineChanges`, `checkNow`). Construction in `configureDependencies` therefore touches no platform channel, which keeps `test/app/composition/app_services_test.dart` (no binding) working.
4. `PushTapSource` also carries `init()`, so `App` starts push through the interface and tests can count the call without Firebase.
5. `PushTap` moves from `push_notification_service.dart` to the new `push_tap_source.dart` (no Firebase import), so fakes don't pull in Firebase.
6. `PushTapRouter` waits for the router's first parsed route (`routerDelegate.currentConfiguration.isEmpty`) before navigating a cold-start tap; until then it holds one location (latest wins).
7. `pumpRouter`'s `location` becomes nullable (`null` = stay on the initial location) so a cold-start test isn't overwritten by the helper's `go`.
8. The Settings switch label is "Dev: simulate unreachable backend", matching the other dev controls' "Dev:" prefix.
9. The Settings goldens should not change: the switch shows only when a `MockDioAdapter` is registered and reachability is on, and the golden harness registers neither.

---

### Task 1: Config — the reachability flag and health-check path

**Files:**
- Modify: `lib/core/config/app_capabilities.dart`
- Modify: `lib/core/config/env.dart`
- Modify: `.env.example`, `.env.dev`, `.env.staging`, `.env.prod`
- Test: `test/core/config/env_test.dart`

**Interfaces:**
- Produces: `AppCapabilities.reachabilityCheck` (`bool`, constructor default `false`); `Env.healthCheckPath` (`String`, starts with `/`).

- [ ] **Step 1: Write the failing tests** — append inside `main()` of `test/core/config/env_test.dart`:

```dart
  test('the reachability check is on unless turned off', () {
    expect(
      Env.fromMap(Flavor.dev, const {}).capabilities.reachabilityCheck,
      isTrue,
    );
    expect(
      Env.fromMap(Flavor.dev, const {
        'ENABLE_REACHABILITY_CHECK': 'false',
      }).capabilities.reachabilityCheck,
      isFalse,
    );
    expect(const AppCapabilities().reachabilityCheck, isFalse);
  });

  test('the health-check path defaults to / and must be a path', () {
    expect(Env.fromMap(Flavor.dev, const {}).healthCheckPath, '/');
    expect(
      Env.fromMap(Flavor.dev, const {'HEALTH_CHECK_PATH': ''}).healthCheckPath,
      '/',
    );
    expect(
      Env.fromMap(Flavor.dev, const {
        'HEALTH_CHECK_PATH': ' /health ',
      }).healthCheckPath,
      '/health',
    );
    for (final bad in ['health', 'https://x.example/health', '//x']) {
      expect(
        () => Env.fromMap(Flavor.dev, {'HEALTH_CHECK_PATH': bad}),
        throwsFormatException,
        reason: bad,
      );
    }
  });
```

- [ ] **Step 2: Run them to see them fail**

Run: `flutter test --no-pub test/core/config/env_test.dart`
Expected: FAIL — `reachabilityCheck` and `healthCheckPath` are not defined.

- [ ] **Step 3: Implement**

In `lib/core/config/app_capabilities.dart` add the constructor parameter `this.reachabilityCheck = false,` after `this.appGates = false,` and the field after `appGates`:

```dart
  /// Confirms the backend answers before reporting online
  /// (`ReachabilityConnectivityService`, docs/error-handling-and-logging.md).
  /// `Env` turns it on unless `ENABLE_REACHABILITY_CHECK=false`; off, online
  /// means "a network interface is up".
  final bool reachabilityCheck;
```

In `lib/core/config/env.dart`:
- Add `required this.healthCheckPath,` to the `Env._` constructor parameters.
- In `Env.fromMap`, next to `storeUrl`, add:

```dart
    String healthCheckPath() {
      final raw = values['HEALTH_CHECK_PATH']?.trim() ?? '';
      if (raw.isEmpty) return '/';
      if (!raw.startsWith('/') || raw.startsWith('//')) {
        throw const FormatException(
          'HEALTH_CHECK_PATH must be a path starting with a single /',
        );
      }
      return raw;
    }
```

- Pass `healthCheckPath: healthCheckPath(),` in the `Env._(...)` call and `reachabilityCheck: flag('ENABLE_REACHABILITY_CHECK', fallback: true),` in `AppCapabilities(...)` after `appGates`.
- Add the field after `storeUrlIos`:

```dart
  /// Path the reachability probe requests on [apiBaseUrl]
  /// (`HEALTH_CHECK_PATH`, default `/`). Any HTTP reply counts as reachable.
  final String healthCheckPath;
```

In each of `.env.example`, `.env.dev`, `.env.staging` and `.env.prod`, add after the `ENABLE_APP_GATES=true` line:

```
# Confirm the backend answers before reporting online (docs/networking-and-api.md).
# Any HTTP reply on API_BASE_URL + HEALTH_CHECK_PATH counts as reachable.
ENABLE_REACHABILITY_CHECK=true
HEALTH_CHECK_PATH=/
```

- [ ] **Step 4: Run the tests**

Run: `flutter test --no-pub test/core/config`
Expected: PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/core/config .env.example .env.dev .env.staging .env.prod test/core/config/env_test.dart
git -c core.hooksPath=.githooks commit -m "feat: add the reachability flag and health-check path"
```

---

### Task 2: `ReachabilityConnectivityService`

**Files:**
- Create: `lib/core/network/connectivity/reachability_connectivity_service.dart`
- Test: `test/core/network/reachability_connectivity_service_test.dart`

**Interfaces:**
- Consumes: `ConnectivityService` (`lib/core/network/connectivity/connectivity_service.dart`): `Future<bool> isOnline()`, `Stream<bool> get onlineChanges`.
- Produces:
  - `abstract interface class ReachabilityReporter { Future<void> checkNow(); void reportSuccess(); }`
  - `class ReachabilityConnectivityService implements ConnectivityService, ReachabilityReporter` with constructor `({required ConnectivityService interface, required Future<bool> Function() probe, List<Duration> backoff = ReachabilityConnectivityService.defaultBackoff, void Function()? onDispose})`, methods `pause()`, `resume()`, `Future<void> dispose()`.

- [ ] **Step 1: Write the failing tests** — `test/core/network/reachability_connectivity_service_test.dart`:

```dart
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

  test('dispose cancels the backoff and runs onDispose', () {
    fakeAsync((async) {
      var disposed = false;
      interface = _FakeInterface();
      probe = _FakeProbe(result: false);
      service = ReachabilityConnectivityService(
        interface: interface,
        probe: probe.call,
        onDispose: () => disposed = true,
      );
      read(async);
      unawaited(service.dispose());
      async.elapse(const Duration(minutes: 10));
      expect(probe.calls, 1);
      expect(disposed, isTrue);
    });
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
```

- [ ] **Step 2: Run them to see them fail**

Run: `flutter test --no-pub test/core/network/reachability_connectivity_service_test.dart`
Expected: FAIL — the import does not exist.

- [ ] **Step 3: Implement** — `lib/core/network/connectivity/reachability_connectivity_service.dart`:

```dart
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
    await _changes.close();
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

  // A single bool reads clearest here.
  // ignore: avoid_positional_boolean_parameters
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
```

- [ ] **Step 4: Run the tests**

Run: `flutter test --no-pub test/core/network/reachability_connectivity_service_test.dart`
Expected: PASS (14 tests). If a test that expects `events` fails because the broadcast stream delivers asynchronously, add `async.flushMicrotasks()` before the expectation; do not change the service to a sync controller.

- [ ] **Step 5: Analyze and commit**

Run: `flutter analyze --fatal-infos --fatal-warnings lib/core/network test/core/network`
Expected: No issues found.

```bash
git add lib/core/network/connectivity/reachability_connectivity_service.dart test/core/network/reachability_connectivity_service_test.dart
git -c core.hooksPath=.githooks commit -m "feat: add a reachability check over the interface connectivity"
```

---

### Task 3: The HTTP probe and the reachability interceptor

**Files:**
- Create: `lib/core/network/connectivity/http_reachability_probe.dart`
- Create: `lib/core/network/interceptors/reachability_interceptor.dart`
- Test: `test/core/network/http_reachability_probe_test.dart`
- Test: `test/core/network/reachability_interceptor_test.dart`

**Interfaces:**
- Consumes: `ReachabilityReporter` (Task 2).
- Produces:
  - `class HttpReachabilityProbe({required String baseUrl, required String path, HttpClientAdapter? adapter, Duration timeout = const Duration(seconds: 5)})` with `Future<bool> call()` and `void close()`.
  - `bool isConnectionFailure(DioException error)`.
  - `class ReachabilityInterceptor extends Interceptor` with constructor `ReachabilityInterceptor(ReachabilityReporter reporter)`.

- [ ] **Step 1: Write the failing probe test** — `test/core/network/http_reachability_probe_test.dart`:

```dart
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/network/connectivity/http_reachability_probe.dart';
import 'package:flutter_test/flutter_test.dart';

class _Adapter implements HttpClientAdapter {
  _Adapter(this.reply);
  final Future<ResponseBody> Function(RequestOptions options) reply;
  RequestOptions? last;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    last = options;
    return reply(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('any HTTP reply is reachable, 404 and 500 included', () async {
    for (final status in [200, 404, 500, 503]) {
      final adapter = _Adapter(
        (_) async => ResponseBody.fromString('<html>', status),
      );
      final probe = HttpReachabilityProbe(
        baseUrl: 'https://api.example.test',
        path: '/health',
        adapter: adapter,
      );
      expect(await probe.call(), isTrue, reason: '$status');
      expect(adapter.last!.uri.toString(), 'https://api.example.test/health');
    }
  });

  test('a connection error or timeout is unreachable', () async {
    for (final error in [
      (RequestOptions o) =>
          DioException.connectionError(requestOptions: o, reason: 'down'),
      (RequestOptions o) => DioException.connectionTimeout(
        requestOptions: o,
        timeout: const Duration(seconds: 5),
      ),
    ]) {
      final probe = HttpReachabilityProbe(
        baseUrl: 'https://api.example.test',
        path: '/',
        adapter: _Adapter((o) async => throw error(o)),
      );
      expect(await probe.call(), isFalse);
    }
  });
}
```

- [ ] **Step 2: Write the failing interceptor test** — `test/core/network/reachability_interceptor_test.dart`:

```dart
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_bedrock/core/network/interceptors/reachability_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';

class _Reporter implements ReachabilityReporter {
  int checks = 0;
  int successes = 0;
  @override
  Future<void> checkNow() async => checks++;
  @override
  void reportSuccess() => successes++;
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this.reply);
  final Future<ResponseBody> Function(RequestOptions options) reply;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => reply(options);
  @override
  void close({bool force = false}) {}
}

Dio _dio(_Reporter reporter, _Adapter adapter) =>
    Dio(BaseOptions(baseUrl: 'https://api.example.test'))
      ..httpClientAdapter = adapter
      ..interceptors.add(ReachabilityInterceptor(reporter));

void main() {
  test('a reply reports success', () async {
    final reporter = _Reporter();
    await _dio(
      reporter,
      _Adapter((_) async => ResponseBody.fromString('{}', 200)),
    ).get<dynamic>('/items');
    expect(reporter.successes, 1);
    expect(reporter.checks, 0);
  });

  test('an error with a response is still a reply', () async {
    final reporter = _Reporter();
    await expectLater(
      _dio(
        reporter,
        _Adapter((_) async => ResponseBody.fromString('{}', 500)),
      ).get<dynamic>('/items'),
      throwsA(isA<DioException>()),
    );
    expect(reporter.successes, 1);
    expect(reporter.checks, 0);
  });

  test('a connection error or timeout asks for a check', () async {
    for (final make in [
      (RequestOptions o) =>
          DioException.connectionError(requestOptions: o, reason: 'down'),
      (RequestOptions o) => DioException.receiveTimeout(
        requestOptions: o,
        timeout: const Duration(seconds: 5),
      ),
    ]) {
      final reporter = _Reporter();
      await expectLater(
        _dio(reporter, _Adapter((o) async => throw make(o))).get<dynamic>('/'),
        throwsA(isA<DioException>()),
      );
      expect(reporter.checks, 1);
      expect(reporter.successes, 0);
    }
  });

  test('a cancelled request reports nothing', () async {
    final reporter = _Reporter();
    await expectLater(
      _dio(
        reporter,
        _Adapter(
          (o) async => throw DioException.requestCancelled(
            requestOptions: o,
            reason: 'x',
          ),
        ),
      ).get<dynamic>('/'),
      throwsA(isA<DioException>()),
    );
    expect(reporter.checks, 0);
    expect(reporter.successes, 0);
  });
}
```

- [ ] **Step 3: Run both to see them fail**

Run: `flutter test --no-pub test/core/network/http_reachability_probe_test.dart test/core/network/reachability_interceptor_test.dart`
Expected: FAIL — imports do not exist.

- [ ] **Step 4: Implement the probe** — `lib/core/network/connectivity/http_reachability_probe.dart`:

```dart
import 'package:dio/dio.dart';

/// Asks the backend for [path] and reports whether **any** HTTP reply came
/// back. A 404 or a 500 still proves the backend is reachable; only a
/// connection error, a timeout or a TLS failure does not.
///
/// Uses its own [Dio] with no interceptors (no auth, retry or logging) and a
/// short timeout. Pass the main Dio's adapter so mock mode probes the mock.
class HttpReachabilityProbe {
  HttpReachabilityProbe({
    required String baseUrl,
    required String path,
    HttpClientAdapter? adapter,
    Duration timeout = const Duration(seconds: 5),
  }) : _path = path,
       _dio = Dio(
         BaseOptions(
           baseUrl: baseUrl,
           connectTimeout: timeout,
           receiveTimeout: timeout,
           responseType: ResponseType.plain,
           validateStatus: (_) => true,
         ),
       ) {
    if (adapter != null) _dio.httpClientAdapter = adapter;
  }

  final Dio _dio;
  final String _path;

  Future<bool> call() async {
    try {
      await _dio.get<String>(_path);
      return true;
    } on Object {
      return false;
    }
  }

  void close() => _dio.close();
}
```

- [ ] **Step 5: Implement the interceptor** — `lib/core/network/interceptors/reachability_interceptor.dart`:

```dart
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';

/// Failures that say nothing answered: the request never got a reply.
bool isConnectionFailure(DioException error) => switch (error.type) {
  DioExceptionType.connectionError ||
  DioExceptionType.connectionTimeout ||
  DioExceptionType.sendTimeout ||
  DioExceptionType.receiveTimeout => true,
  _ => false,
};

/// Tells the reachability check what real requests saw: any reply (even an
/// error status) means reachable; a connection failure asks for a probe.
/// First in the main Dio's chain, so it sees the raw [DioException].
class ReachabilityInterceptor extends Interceptor {
  ReachabilityInterceptor(this._reporter);

  final ReachabilityReporter _reporter;

  @override
  void onResponse(
    Response<dynamic> response,
    ResponseInterceptorHandler handler,
  ) {
    _reporter.reportSuccess();
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (err.response != null) {
      _reporter.reportSuccess();
    } else if (isConnectionFailure(err)) {
      unawaited(_reporter.checkNow());
    }
    handler.next(err);
  }
}
```

- [ ] **Step 6: Run the tests**

Run: `flutter test --no-pub test/core/network/http_reachability_probe_test.dart test/core/network/reachability_interceptor_test.dart`
Expected: PASS.

- [ ] **Step 7: Commit**

```bash
git add lib/core/network/connectivity/http_reachability_probe.dart lib/core/network/interceptors/reachability_interceptor.dart test/core/network/http_reachability_probe_test.dart test/core/network/reachability_interceptor_test.dart
git -c core.hooksPath=.githooks commit -m "feat: add the reachability probe and interceptor"
```

---

### Task 4: Wire reachability into DI, Dio and the app lifecycle

**Files:**
- Modify: `lib/core/di/injector.dart` (`configureDependencies`, `disposeDependencies`)
- Modify: `lib/core/network/dio_client.dart` (`buildInterceptors`, `buildDio`)
- Modify: `lib/core/di/providers.dart`
- Modify: `lib/app/app.dart` (the `AppLifecycleListener` in `initState`)
- Test: `test/app/composition/app_services_test.dart`
- Test: `test/app/online_status_wiring_test.dart`

**Interfaces:**
- Consumes: Task 1 `env.capabilities.reachabilityCheck`, `env.healthCheckPath`; Task 2 `ReachabilityConnectivityService`, `ReachabilityReporter`; Task 3 `HttpReachabilityProbe`, `ReachabilityInterceptor`.
- Produces: `reachabilityProvider` — `Provider<ReachabilityConnectivityService?>` in `lib/core/di/providers.dart`; `buildInterceptors(..., ReachabilityReporter? reachability)` and `buildDio(..., ReachabilityReporter? reachability)`.

- [ ] **Step 1: Write the failing DI tests** — in `test/app/composition/app_services_test.dart`, add imports for `connectivity_service.dart`, `reachability_connectivity_service.dart`, `reachability_interceptor.dart` and `package:dio/dio.dart` (already imported), then add inside `main()`:

```dart
  test('the reachability check wraps connectivity and joins the Dio chain', () async {
    SharedPreferences.setMockInitialValues({});
    await configureDependencies(
      Env.fromMap(Flavor.dev, {}),
      adapter: TrackingAdapter(),
    );
    expect(getIt<ConnectivityService>(), isA<ReachabilityConnectivityService>());
    expect(
      getIt<Dio>().interceptors.first,
      isA<ReachabilityInterceptor>(),
    );
    await disposeDependencies();
  });

  test('turned off, connectivity is interface-level only', () async {
    SharedPreferences.setMockInitialValues({});
    await configureDependencies(
      Env.fromMap(Flavor.dev, {'ENABLE_REACHABILITY_CHECK': 'false'}),
      adapter: TrackingAdapter(),
    );
    expect(
      getIt<ConnectivityService>(),
      isNot(isA<ReachabilityConnectivityService>()),
    );
    expect(
      getIt<Dio>().interceptors.whereType<ReachabilityInterceptor>(),
      isEmpty,
    );
    await disposeDependencies();
  });
```

- [ ] **Step 2: Write the failing wiring test** — append to `main()` in `test/app/online_status_wiring_test.dart` (add imports for `reachability_connectivity_service.dart`):

```dart
  testWidgets('an unreachable backend on an up interface shows the banner', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = await KeyValueStore.create();
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) =>
              const AppScaffold(title: 'Probe', body: Text('probe')),
        ),
      ],
    );
    addTearDown(router.dispose);
    final reachability = ReachabilityConnectivityService(
      interface: const AssumeOnlineConnectivityService(),
      probe: () async => false,
    );
    addTearDown(reachability.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          keyValueStoreProvider.overrideWithValue(store),
          goRouterProvider.overrideWithValue(router),
          connectivityServiceProvider.overrideWithValue(reachability),
        ],
        child: const App(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    expect(
      find.text("You're offline. Some things may not load."),
      findsOneWidget,
    );
    // Leave no backoff timer pending at the end of the test.
    await reachability.dispose();
  });
```

- [ ] **Step 3: Run them to see them fail**

Run: `flutter test --no-pub test/app/composition/app_services_test.dart test/app/online_status_wiring_test.dart`
Expected: the DI tests FAIL (`ConnectivityPlusService` is registered, no `ReachabilityInterceptor`). The widget test already passes, because the decorator itself exists (Task 2); keep it as the end-to-end guard.

- [ ] **Step 4: Thread the reporter through Dio** — in `lib/core/network/dio_client.dart`:
- Import `package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart` and `package:flutter_bedrock/core/network/interceptors/reachability_interceptor.dart`.
- Add `ReachabilityReporter? reachability,` as a named parameter to both `buildInterceptors` and `buildDio`; `buildDio` passes `reachability: reachability` on.
- Make the list in `buildInterceptors` start with `if (reachability != null) ReachabilityInterceptor(reachability),` before `AuthInterceptor(...)`.
- Extend the doc comment on `buildInterceptors` (or add one) with: "`ReachabilityInterceptor` comes first so it sees raw `DioException`s."

- [ ] **Step 5: Register the decorator** — in `lib/core/di/injector.dart`:
- Import `http_reachability_probe.dart` and `reachability_connectivity_service.dart`.
- Replace the `..registerSingleton<ConnectivityService>(connectivity ?? ConnectivityPlusService(Connectivity()));` part of the first cascade with a local built before it:

```dart
  final interfaceConnectivity =
      connectivity ?? ConnectivityPlusService(Connectivity());
  ReachabilityConnectivityService? reachability;
  if (env.capabilities.reachabilityCheck) {
    final probe = HttpReachabilityProbe(
      baseUrl: env.apiBaseUrl,
      path: env.healthCheckPath,
      adapter: adapter,
    );
    reachability = ReachabilityConnectivityService(
      interface: interfaceConnectivity,
      probe: probe.call,
      onDispose: probe.close,
    );
  }
  getIt
    ..registerSingleton<Env>(env)
    ..registerSingleton<AppLogger>(AppLogger())
    ..registerSingleton<SecureStorage>(SecureStorage())
    ..registerSingleton<ConnectivityService>(
      reachability ?? interfaceConnectivity,
    );
```

- In the `buildDio(...)` call add `reachability: reachability,`.
- In `disposeDependencies`, before `getIt.reset()`:

```dart
  if (getIt.isRegistered<ConnectivityService>()) {
    final connectivity = getIt<ConnectivityService>();
    if (connectivity is ReachabilityConnectivityService) {
      await connectivity.dispose();
    }
  }
```

- [ ] **Step 6: Expose it to the app** — in `lib/core/di/providers.dart`, import `reachability_connectivity_service.dart` and add after `onlineStatusProvider`:

```dart
/// The reachability check when `ENABLE_REACHABILITY_CHECK` is on (it is the
/// registered [ConnectivityService]); otherwise `null`. `App` pauses and
/// resumes it with the app lifecycle.
final reachabilityProvider = Provider<ReachabilityConnectivityService?>((ref) {
  final service = ref.watch(connectivityServiceProvider);
  return service is ReachabilityConnectivityService ? service : null;
});
```

- [ ] **Step 7: Pause and resume with the app** — in `lib/app/app.dart`, change the `AppLifecycleListener(...)` in `initState` to:

```dart
    _lifecycle = AppLifecycleListener(
      onPause: () => ref.read(reachabilityProvider)?.pause(),
      onResume: () {
        ref.read(reachabilityProvider)?.resume();
        if (Env.maybeInstance?.capabilities.auth ?? false) {
          unawaited(ref.read(sessionManagerProvider).reload());
        }
        if (ref.read(appGatesEnabledProvider)) {
          unawaited(ref.read(appGateProvider.notifier).onResume());
        }
      },
    );
```

- [ ] **Step 8: Run the tests**

Run: `flutter test --no-pub test/app/composition test/app/online_status_wiring_test.dart test/core/network`
Expected: PASS.

- [ ] **Step 9: Run the whole suite**

Run: `flutter test --no-pub`
Expected: all pass (≈ 930 passed, 70 skipped). A widget test that pumps `App` never registers DI, so `connectivityServiceProvider` still falls back to `AssumeOnlineConnectivityService`; if any test fails with "A Timer is still pending", it registered the decorator; dispose it in that test's teardown.

- [ ] **Step 10: Commit**

```bash
git add lib/core/di lib/core/network/dio_client.dart lib/app/app.dart test/app/composition/app_services_test.dart test/app/online_status_wiring_test.dart
git -c core.hooksPath=.githooks commit -m "feat: report online only when the backend is reachable"
```

---

### Task 5: Demo — simulate an unreachable backend from Settings

**Files:**
- Modify: `lib/demo/mock_backend_provider.dart`
- Modify: `lib/bootstrap.dart`
- Modify: `integration_test/bedrock_test.dart` (`launch` only)
- Modify: `lib/app/screens/settings_screen.dart`
- Modify: `lib/app/app.dart` (`resetDemo`)
- Modify: `lib/l10n/app_en.arb`, `app_ms.arb`, `app_zh.arb` (then `flutter gen-l10n`)
- Test: `test/app/screens/settings_screen_test.dart`

**Interfaces:**
- Consumes: Task 4 `reachabilityProvider`; Task 2 `checkNow()`.
- Produces: `mockDioAdapterProvider` — `Provider<MockDioAdapter?>` in `lib/demo/mock_backend_provider.dart`; ARB key `settingsDevUnreachable`.

- [ ] **Step 1: Write the failing tests** — in `test/app/screens/settings_screen_test.dart` add imports:

```dart
import 'package:flutter_bedrock/core/network/connectivity/connectivity_service.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_switch.dart';
```

and inside `main()`:

```dart
  testWidgets('the dev switch makes the mock backend unreachable', (
    tester,
  ) async {
    final adapter = MockDioAdapter(MockBackend());
    var probes = 0;
    final reachability = ReachabilityConnectivityService(
      interface: const AssumeOnlineConnectivityService(),
      probe: () async {
        probes++;
        return true;
      },
    );
    addTearDown(reachability.dispose);
    await pump(
      tester,
      backend: MockBackend(),
      extra: [
        mockDioAdapterProvider.overrideWithValue(adapter),
        reachabilityProvider.overrideWithValue(reachability),
      ],
    );
    expect(find.text('Dev: simulate unreachable backend'), findsOneWidget);
    final toggle = find.byWidgetPredicate((w) => w is AppSwitch);

    await tester.ensureVisible(toggle);
    await tester.tap(toggle);
    await tester.pump();
    expect(adapter.scenario, MockScenario.offline);
    expect(probes, 1);

    await tester.tap(toggle);
    await tester.pump();
    expect(adapter.scenario, MockScenario.normal);
  });

  testWidgets('no unreachable switch without the mock adapter', (
    tester,
  ) async {
    await pump(tester, backend: MockBackend());
    expect(find.text('Dev: simulate unreachable backend'), findsNothing);
  });
```

- [ ] **Step 2: Run them to see them fail**

Run: `flutter test --no-pub test/app/screens/settings_screen_test.dart`
Expected: FAIL — `mockDioAdapterProvider` is not defined.

- [ ] **Step 3: Add the provider** — append to `lib/demo/mock_backend_provider.dart` (add `import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';`):

```dart
/// The mock transport, when the app runs on mocks (bootstrap registers it);
/// otherwise `null`. Settings flips its scenario to simulate an unreachable
/// backend.
final mockDioAdapterProvider = Provider<MockDioAdapter?>(
  (ref) =>
      getIt.isRegistered<MockDioAdapter>() ? getIt<MockDioAdapter>() : null,
);
```

- [ ] **Step 4: Register the adapter** — in `lib/bootstrap.dart` replace the `configureDependencies(...)` call and the `registerSingleton(mockBackend)` line with:

```dart
      final mockAdapter = mockBackend == null
          ? null
          : MockDioAdapter(mockBackend);
      await configureDependencies(env, adapter: mockAdapter);
      if (mockBackend != null) getIt.registerSingleton(mockBackend);
      if (mockAdapter != null) getIt.registerSingleton(mockAdapter);
```

In `integration_test/bedrock_test.dart` `launch`, replace the `configureDependencies(...)` call and `getIt.registerSingleton(backend);` with:

```dart
    final adapter = MockDioAdapter(backend, scenario: scenario);
    await configureDependencies(env, adapter: adapter);
    getIt
      ..registerSingleton(backend)
      ..registerSingleton(adapter);
```

- [ ] **Step 5: Add the string** — in `lib/l10n/app_en.arb` after the `settingsDevGate...` entries:

```json
  "settingsDevUnreachable": "Dev: simulate unreachable backend",
  "@settingsDevUnreachable": {
    "description": "Mock-only Settings switch that makes every request fail as if the backend could not be reached, to show the offline banner."
  },
```

In `app_ms.arb`: `"settingsDevUnreachable": "Dev: simulasi pelayan tidak dapat dicapai",`
In `app_zh.arb`: `"settingsDevUnreachable": "开发:模拟无法连接后端",` — copy the exact `开发` prefix and colon character from that file's `settingsDevGate` value so the two match.

Run: `flutter gen-l10n`

- [ ] **Step 6: Add the switch** — in `lib/app/screens/settings_screen.dart`:
- Import `package:flutter_bedrock/demo/mock_dio_adapter.dart` and `package:flutter_bedrock/shared/widgets/forms/app_switch.dart`.
- In `build`, add `final adapter = ref.watch(mockDioAdapterProvider);` and `final reachability = ref.watch(reachabilityProvider);` beside the other watches.
- After the `_GateSimulator` block, add:

```dart
          if (adapter != null && reachability != null) ...[
            const SizedBox(height: AppSpacing.lg),
            _ReachabilitySimulator(adapter: adapter),
          ],
```

- Add at the end of the file:

```dart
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
```

- [ ] **Step 7: Reset demo clears it** — in `lib/app/app.dart` `build`, change `resetDemo` to:

```dart
    final resetDemo = backend == null
        ? null
        : () {
            backend.gateScenario = GateScenario.normal;
            ref.read(mockDioAdapterProvider)?.scenario = MockScenario.normal;
            unawaited(ref.read(reachabilityProvider)?.checkNow());
            unawaited(ref.read(appGateProvider.notifier).retry());
          };
```

and import `package:flutter_bedrock/demo/mock_dio_adapter.dart` (for `MockScenario`).

- [ ] **Step 8: Run the tests and checks**

Run: `flutter test --no-pub test/app/screens test/l10n_test.dart test/tool`
Expected: PASS.
Run: `dart run tool/check_architecture.dart` and `dart run tool/check_design_tokens.dart`
Expected: both pass.

- [ ] **Step 9: Commit**

```bash
git add lib/demo/mock_backend_provider.dart lib/bootstrap.dart integration_test/bedrock_test.dart lib/app/screens/settings_screen.dart lib/app/app.dart lib/l10n test/app/screens/settings_screen_test.dart
git -c core.hooksPath=.githooks commit -m "feat: simulate an unreachable backend from Settings"
```

---

### Task 6: Push — buffer the tap nobody is listening for

**Files:**
- Create: `lib/core/notifications/push_tap_source.dart`
- Modify: `lib/core/notifications/push_notification_service.dart`
- Modify: `lib/core/di/providers.dart`
- Test: `test/core/notifications/pending_tap_stream_test.dart`

**Interfaces:**
- Produces (in `push_tap_source.dart`):
  - `class PushTap { const PushTap(this.data); final Map<String, dynamic> data; }` (moved here unchanged)
  - `abstract interface class PushTapSource { Future<void> init(); PushTap? takePendingTap(); Stream<PushTap> get onNotificationTap; }`
  - `class PendingTapStream` with `Stream<PushTap> get stream`, `void add(PushTap tap)`, `PushTap? takePending()`.
- Produces (in `providers.dart`): `pushTapSourceProvider` — `Provider<PushTapSource?>`.

- [ ] **Step 1: Write the failing test** — `test/core/notifications/pending_tap_stream_test.dart`:

```dart
import 'package:flutter_bedrock/core/notifications/push_tap_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a tap with no listener is kept, latest wins', () {
    final taps = PendingTapStream()
      ..add(const PushTap({'deepLink': '/items/1'}))
      ..add(const PushTap({'deepLink': '/items/2'}));
    expect(taps.takePending()?.data['deepLink'], '/items/2');
    expect(taps.takePending(), isNull, reason: 'taking clears it');
  });

  test('a tap with a listener is delivered, not kept', () async {
    final taps = PendingTapStream();
    final received = <PushTap>[];
    final subscription = taps.stream.listen(received.add);
    taps.add(const PushTap({'deepLink': '/items/1'}));
    await Future<void>.delayed(Duration.zero);
    expect(received.single.data['deepLink'], '/items/1');
    expect(taps.takePending(), isNull);
    await subscription.cancel();
  });
}
```

- [ ] **Step 2: Run it to see it fail**

Run: `flutter test --no-pub test/core/notifications/pending_tap_stream_test.dart`
Expected: FAIL — the import does not exist.

- [ ] **Step 3: Create the interface file** — `lib/core/notifications/push_tap_source.dart`:

```dart
import 'dart:async';

/// A notification the user tapped, carrying the message `data` payload so the
/// app can open its `deepLink` (docs/deep-links.md#notification-taps).
class PushTap {
  const PushTap(this.data);
  final Map<String, dynamic> data;
}

/// Where the app gets notification taps from. [PushNotificationService]
/// implements it; tests use a fake with no Firebase.
abstract interface class PushTapSource {
  /// Starts push: permission prompt, handlers, and the cold-start tap.
  Future<void> init();

  /// The tap that arrived while nothing listened (a cold start), once.
  PushTap? takePendingTap();

  /// Taps from now on.
  Stream<PushTap> get onNotificationTap;
}

/// Taps for the app to route: delivered while someone listens, otherwise
/// kept (latest wins) until [takePending]. A broadcast stream alone would
/// drop the cold-start tap fired during `init()` before the app listens.
class PendingTapStream {
  final StreamController<PushTap> _controller =
      StreamController<PushTap>.broadcast();
  PushTap? _pending;

  Stream<PushTap> get stream => _controller.stream;

  void add(PushTap tap) {
    if (_controller.hasListener) {
      _controller.add(tap);
    } else {
      _pending = tap;
    }
  }

  PushTap? takePending() {
    final tap = _pending;
    _pending = null;
    return tap;
  }
}
```

- [ ] **Step 4: Use it in the service** — in `lib/core/notifications/push_notification_service.dart`:
- Add `import 'package:flutter_bedrock/core/notifications/push_tap_source.dart';`.
- Delete the `PushTap` class (now in `push_tap_source.dart`).
- `class PushNotificationService implements PushTapSource {`.
- Replace `final StreamController<PushTap> _taps = StreamController<PushTap>.broadcast();` with `final PendingTapStream _taps = PendingTapStream();`.
- Replace the `onNotificationTap` getter with:

```dart
  /// Stream of notification taps, for the app to deep-link on.
  @override
  Stream<PushTap> get onNotificationTap => _taps.stream;

  /// The tap that fired before anything listened (cold start), once.
  @override
  PushTap? takePendingTap() => _taps.takePending();
```

- Add `@override` above `Future<void> init() async {`.
- The two `_taps.add(PushTap(data));` calls stay as they are.

- [ ] **Step 5: Add the provider** — in `lib/core/di/providers.dart`, import `push_tap_source.dart` and add after `pushNotificationServiceProvider`:

```dart
/// Where `App` gets notification taps; `null` when push is off
/// (`ENABLE_PUSH=false` registers no [PushNotificationService]).
final pushTapSourceProvider = Provider<PushTapSource?>(
  (ref) => getIt.isRegistered<PushNotificationService>()
      ? getIt<PushNotificationService>()
      : null,
);
```

Any file that used `PushTap` through `push_notification_service.dart` (only `providers.dart` today: `pushNotificationTapProvider`) now gets it from `push_tap_source.dart`; run `flutter analyze` to find any other.

- [ ] **Step 6: Run tests and analyze**

Run: `flutter test --no-pub test/core/notifications test/app/composition`
Expected: PASS.
Run: `flutter analyze --fatal-infos --fatal-warnings`
Expected: No issues found.

- [ ] **Step 7: Commit**

```bash
git add lib/core/notifications lib/core/di/providers.dart test/core/notifications/pending_tap_stream_test.dart
git -c core.hooksPath=.githooks commit -m "feat: keep a notification tap that arrives before the app listens"
```

---

### Task 7: Push — turn a payload into a location

**Files:**
- Create: `lib/app/router/push_tap_location.dart`
- Test: `test/app/router/push_tap_location_test.dart`

**Interfaces:**
- Consumes: `policyFor(String path)` from `lib/app/router/route_policy.dart`.
- Produces: `String? pushTapLocation(Map<String, dynamic> data)`.

- [ ] **Step 1: Write the failing test** — `test/app/router/push_tap_location_test.dart`:

```dart
import 'package:flutter_bedrock/app/router/push_tap_location.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? location(Object? deepLink) =>
      pushTapLocation({'type': 'x', 'deepLink': ?deepLink});

  test('app-relative paths with a route are accepted, query kept', () {
    expect(location('/items/42'), '/items/42');
    expect(location('/items/42/edit'), '/items/42/edit');
    expect(location('/home?q=lamp'), '/home?q=lamp');
    expect(location('/settings'), '/settings');
  });

  test('anything else is refused', () {
    for (final bad in <Object?>[
      null,
      '',
      42,
      'items/42',
      '//evil.example/items/1',
      'https://links.example.com/items/1',
      'bedrock://app/items/1',
      'javascript:alert(1)',
      '/nowhere',
      '/forbidden',
      '/login',
      '%',
    ]) {
      expect(location(bad), isNull, reason: '$bad');
    }
  });
}
```

If the null-aware map element (`'deepLink': ?deepLink`) does not compile with the project's Dart version, write `if (deepLink != null) 'deepLink': deepLink`.

- [ ] **Step 2: Run it to see it fail**

Run: `flutter test --no-pub test/app/router/push_tap_location_test.dart`
Expected: FAIL — the import does not exist.

- [ ] **Step 3: Implement** — `lib/app/router/push_tap_location.dart`:

```dart
import 'package:flutter_bedrock/app/router/route_policy.dart';

/// The router location a notification tap opens, or `null` to ignore it.
///
/// Only an app-relative path whose route is in [routePolicies] is accepted
/// (`/items/42`, query kept). A missing or malformed `deepLink`, any absolute
/// URL (this app's scheme and link host included) and a path with no policy
/// return `null` (docs/deep-links.md#notification-taps).
String? pushTapLocation(Map<String, dynamic> data) {
  final raw = data['deepLink'];
  if (raw is! String || raw.isEmpty) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null ||
      uri.hasScheme ||
      uri.hasAuthority ||
      !uri.path.startsWith('/') ||
      uri.path.startsWith('//')) {
    return null;
  }
  if (policyFor(uri.path) == null) return null;
  return uri.toString();
}
```

- [ ] **Step 4: Run the test**

Run: `flutter test --no-pub test/app/router/push_tap_location_test.dart`
Expected: PASS. (`/forbidden` and `/login` have no `RoutePolicy`, so they are refused.)

- [ ] **Step 5: Commit**

```bash
git add lib/app/router/push_tap_location.dart test/app/router/push_tap_location_test.dart
git -c core.hooksPath=.githooks commit -m "feat: resolve a notification tap to an app route"
```

---

### Task 8: Push — route taps and start push after the first frame

**Files:**
- Create: `lib/app/router/push_tap_router.dart`
- Modify: `lib/app/app.dart`
- Modify: `test/support/pump_router.dart` (`location` nullable)
- Test: `test/app/router/push_tap_routing_test.dart`

**Interfaces:**
- Consumes: Task 6 `PushTapSource`, `PushTap`, `PendingTapStream`, `pushTapSourceProvider`; Task 7 `pushTapLocation`; `policyFor`; `loggerProvider`; `goRouterProvider`.
- Produces: `class PushTapRouter({required PushTapSource source, required GoRouter router, required AppLogger logger})` with `void start()` and `void dispose()`.

- [ ] **Step 1: Let `pumpRouter` stay on the initial location** — in `test/support/pump_router.dart` change the parameter to `String? location,` and the navigation to:

```dart
  if (location != null) router.go(location);
  await tester.pumpAndSettle();
```

Update its doc comment: "`location` `null` stays on the router's initial location (`/home`)."

- [ ] **Step 2: Write the failing tests** — `test/app/router/push_tap_routing_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/notifications/push_tap_source.dart';
import 'package:flutter_bedrock/core/session/current_user.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_router.dart';

class _FakeTapSource implements PushTapSource {
  final _taps = PendingTapStream();
  int initCalls = 0;

  void tap(String? deepLink) =>
      _taps.add(PushTap({'type': 'x', 'deepLink': ?deepLink}));

  @override
  Future<void> init() async => initCalls++;
  @override
  PushTap? takePendingTap() => _taps.takePending();
  @override
  Stream<PushTap> get onNotificationTap => _taps.stream;
}

class _MemoryStorage extends SecureStorage {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

void main() {
  late _FakeTapSource source;
  late AppLogger logger;

  setUp(() {
    source = _FakeTapSource();
    logger = AppLogger();
  });

  List<Override> overrides() => [
    pushTapSourceProvider.overrideWithValue(source),
    loggerProvider.overrideWithValue(logger),
  ];

  testWidgets('push starts once after the first frame', (tester) async {
    await pumpRouter(tester, '/home', overrides: overrides());
    expect(source.initCalls, 1);
  });

  testWidgets('a warm tap pushes over the current page; Back returns', (
    tester,
  ) async {
    final router = await pumpRouter(
      tester,
      '/settings',
      overrides: overrides(),
    );
    source.tap('/items/2');
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/items/2');
    expect(find.text('Notebook'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/settings');
  });

  testWidgets('a tap to a tab switches to it', (tester) async {
    final router = await pumpRouter(
      tester,
      '/items/1',
      overrides: overrides(),
    );
    source.tap('/settings');
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/settings');
    expect(router.canPop(), isFalse);
  });

  testWidgets('a cold-start tap opens over Home', (tester) async {
    source.tap('/items/1');
    final router = await pumpRouter(
      tester,
      null,
      overrides: overrides(),
    );
    expect(currentLocation(router), '/items/1');
    expect(find.text('Desk lamp'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/home');
  });

  testWidgets('signed out: sign in first, then the tapped page', (
    tester,
  ) async {
    final router = await pumpRouter(
      tester,
      '/home',
      authEnabled: true,
      overrides: overrides(),
    );
    source.tap('/items/new');
    await tester.pumpAndSettle();
    expect(
      currentLocation(router),
      '/login?from=${Uri.encodeComponent('/items/new')}',
    );

    await tester.enterText(
      find.byType(TextFormField).first,
      'admin@example.com',
    );
    await tester.enterText(find.byType(TextFormField).last, 'demo1234');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/items/new');
  });

  testWidgets('without the permission, the forbidden page', (tester) async {
    final session = SessionManager(_MemoryStorage());
    await session.markAuthenticated(
      sessionToken: 'a',
      refreshToken: 'r',
      user: const CurrentUser(id: 'v', roles: {'items.read'}),
    );
    final router = await pumpRouter(
      tester,
      '/home',
      authEnabled: true,
      session: session,
      overrides: overrides(),
    );
    source.tap('/items/new');
    await tester.pumpAndSettle();
    expect(currentLocation(router), '/forbidden');
  });

  testWidgets('a link the app cannot open is ignored and logged', (
    tester,
  ) async {
    final router = await pumpRouter(
      tester,
      '/home',
      overrides: overrides(),
    );
    for (final link in [
      'https://evil.example/items/1',
      '/nowhere',
      null,
    ]) {
      source.tap(link);
      await tester.pumpAndSettle();
      expect(currentLocation(router), '/home', reason: '$link');
    }
    final log = logger.talker.history
        .map((e) => e.generateTextMessage())
        .join('\n');
    expect(log, contains('Push tap ignored: https://evil.example/items/1'));
    expect(log, contains('Push tap ignored: /nowhere'));
    expect(log, contains('Push tap ignored: (no deepLink)'));
  });

  test('push off: no tap source', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(pushTapSourceProvider), isNull);
  });
}
```

Notes for the implementer:
- The sign-in button: check `lib/features/auth/presentation/screens/login_screen.dart` for the actual button widget (`AppButton` wraps a Material button). If `find.widgetWithText(FilledButton, 'Sign in')` finds nothing, use `find.widgetWithText(AppButton, 'Sign in')` or `find.text('Sign in').last`.
- If `CurrentUser`'s constructor needs other required fields, copy them from `test/support/fakes.dart`.

- [ ] **Step 3: Run them to see them fail**

Run: `flutter test --no-pub test/app/router/push_tap_routing_test.dart`
Expected: FAIL — taps are not routed (`initCalls` is 0, locations unchanged).

- [ ] **Step 4: Implement the router** — `lib/app/router/push_tap_router.dart`:

```dart
import 'dart:async';

import 'package:flutter_bedrock/app/router/push_tap_location.dart';
import 'package:flutter_bedrock/app/router/route_policy.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/notifications/push_tap_source.dart';
import 'package:go_router/go_router.dart';

/// Opens the page a tapped notification names (docs/deep-links.md).
///
/// Tabs are opened with `go`; any other route is pushed over the current
/// page, so Back returns and an open form is kept. Sign-in and permissions
/// are left to the router's redirect. A link [pushTapLocation] refuses is
/// logged and ignored. A tap that arrives before the router has parsed its
/// first route (cold start) waits for it.
class PushTapRouter {
  PushTapRouter({
    required PushTapSource source,
    required GoRouter router,
    required AppLogger logger,
  }) : _source = source,
       _router = router,
       _logger = logger;

  final PushTapSource _source;
  final GoRouter _router;
  final AppLogger _logger;
  StreamSubscription<PushTap>? _subscription;
  String? _queued;

  void start() {
    final pending = _source.takePendingTap();
    if (pending != null) _handle(pending);
    _subscription = _source.onNotificationTap.listen(_handle);
  }

  void dispose() {
    unawaited(_subscription?.cancel());
    if (_queued != null) {
      _router.routerDelegate.removeListener(_openQueued);
      _queued = null;
    }
  }

  void _handle(PushTap tap) {
    final location = pushTapLocation(tap.data);
    if (location == null) {
      final raw = tap.data['deepLink'];
      _logger.info('Push tap ignored: ${raw ?? '(no deepLink)'}');
      return;
    }
    if (_router.routerDelegate.currentConfiguration.isEmpty) {
      if (_queued == null) _router.routerDelegate.addListener(_openQueued);
      _queued = location;
      return;
    }
    _open(location);
  }

  void _openQueued() {
    final location = _queued;
    if (location == null || _router.routerDelegate.currentConfiguration.isEmpty) {
      return;
    }
    _router.routerDelegate.removeListener(_openQueued);
    _queued = null;
    _open(location);
  }

  void _open(String location) {
    if (policyFor(Uri.parse(location).path)?.shellTab ?? false) {
      _router.go(location);
    } else {
      unawaited(_router.push<void>(location));
    }
  }
}
```

- [ ] **Step 5: Start it from `App`** — in `lib/app/app.dart`:
- Import `package:flutter_bedrock/app/router/push_tap_router.dart`, `package:flutter_bedrock/core/logging/app_logger.dart` and `package:flutter_bedrock/core/notifications/push_tap_source.dart`.
- Add a field `PushTapRouter? _pushTaps;` to `_AppState`.
- At the end of `initState` add:

```dart
    // Push starts after the first frame, so its permission prompt shows over
    // the first screen and the router is listening before init() fires the
    // cold-start tap (docs/optional-capabilities.md). Move this call if a
    // project wants an explanation screen before the prompt.
    WidgetsBinding.instance.addPostFrameCallback((_) => _startPush());
```

- Add to `_AppState`:

```dart
  void _startPush() {
    if (!mounted) return;
    final source = ref.read(pushTapSourceProvider);
    if (source == null) return;
    final logger = ref.read(loggerProvider);
    _pushTaps = PushTapRouter(
      source: source,
      router: ref.read(goRouterProvider),
      logger: logger,
    )..start();
    unawaited(_initPush(source, logger));
  }

  Future<void> _initPush(PushTapSource source, AppLogger logger) async {
    try {
      await source.init();
    } on Object catch (error, stack) {
      logger.handle(error, stack, message: 'Push notifications failed to start');
    }
  }
```

- In `dispose`, before `super.dispose()`, add `_pushTaps?.dispose();`.

- [ ] **Step 6: Run the tests**

Run: `flutter test --no-pub test/app/router`
Expected: PASS. If the cold-start test lands on `/home` only, the tap was handled before the router parsed its first route and `_router.go/push` was lost: confirm `currentConfiguration.isEmpty` is `true` at that moment and the queued path runs; do not add delays.

- [ ] **Step 7: Run the whole suite and analyze**

Run: `flutter test --no-pub`
Expected: all pass.
Run: `flutter analyze --fatal-infos --fatal-warnings` and `dart run tool/check_architecture.dart`
Expected: clean.

- [ ] **Step 8: Commit**

```bash
git add lib/app/router/push_tap_router.dart lib/app/app.dart test/support/pump_router.dart test/app/router/push_tap_routing_test.dart
git -c core.hooksPath=.githooks commit -m "feat: open the page a tapped notification names"
```

---

### Task 9: Emulator flow — the banner follows an unreachable backend

**Files:**
- Modify: `integration_test/bedrock_test.dart` (one new `testWidgets`, after the app gates flow)
- Modify: `docs/ci-cd.md` (flow count)

**Interfaces:**
- Consumes: Task 5 the Settings switch ("Dev: simulate unreachable backend", an `AppSwitch`); the existing `launch`, `tap` and `settleOn` helpers.

- [ ] **Step 1: Add the flow** — append inside `main()` of `integration_test/bedrock_test.dart` (import `package:flutter_bedrock/shared/widgets/forms/app_switch.dart`):

```dart
  testWidgets('an unreachable backend shows the offline banner', (
    tester,
  ) async {
    await launch(tester);
    await tap(tester, find.text('Settings'));
    const banner = "You're offline. Some things may not load.";
    final simulate = find.byWidgetPredicate((widget) => widget is AppSwitch);
    expect(find.text(banner), findsNothing);

    await tap(tester, simulate);
    await settleOn(tester, find.text(banner));
    expect(find.text(banner), findsOneWidget);

    await tap(tester, simulate);
    await settleOn(tester, find.text(banner), gone: true);
    expect(find.text(banner), findsNothing);
  });
```

If Settings has more than one `AppSwitch`, narrow the finder with `find.ancestor(of: find.text('Dev: simulate unreachable backend'), matching: find.byType(AppSwitch))`.

- [ ] **Step 2: Fix the flow count in the docs** — `integration_test/bedrock_test.dart` now has seven flows. In `docs/ci-cd.md` change "integration five flows" (line ~20) and any other "five flows" mention to "seven flows"; `grep -rn -i "five flows\|five integration" docs .github README.md` must show no stale hits outside `docs/superpowers/`.

- [ ] **Step 3: Run it on the emulator**

The controller runs this (needs `emulator-5554`). First `adb -s emulator-5554 shell pm clear com.example.flutterbedrock.dev` and keep the screen on.

Run: `flutter test integration_test/bedrock_test.dart --flavor dev -d emulator-5554`
Expected: all seven flows pass. If the subagent has no emulator, say so in the report; CI's `integration` job is the real check.

- [ ] **Step 4: Commit**

```bash
git add integration_test/bedrock_test.dart docs/ci-cd.md
git -c core.hooksPath=.githooks commit -m "test: cover the offline banner for an unreachable backend on the emulator"
```

---

### Task 10: Docs, changelog and roadmap

**Files:**
- Modify: `docs/deep-links.md`, `docs/optional-capabilities.md`, `docs/error-handling-and-logging.md`, `docs/networking-and-api.md`, `docs/react-bedrock-parity.md`
- Modify: `CHANGELOG.md`
- Modify: `docs/superpowers/2026-12-07-production-readiness-roadmap.md`

- [ ] **Step 1: `docs/deep-links.md`** — add a section before "## Android App Links":

```markdown
## Notification taps

With `ENABLE_PUSH=true`, tapping a notification opens the page its data payload names in `deepLink`. The app starts push after its first frame (`App` in `lib/app/app.dart`), then `PushTapRouter` (`lib/app/router/push_tap_router.dart`) handles every tap, including the one that cold-started the app.

- **Format:** an app-relative path such as `/items/42`, with an optional query (`/home?q=lamp`). Send the path, not a URL: every absolute URL is ignored, this app's own scheme and link host included.
- **Navigation:** tabs (`/home`, `/settings`) open with `go`. Any other route is pushed over the page the user is on, so Back returns there and an open form is kept. A cold-start tap opens over Home.
- **Sign-in and permissions:** the route policy applies as for any link. A signed-out user goes to login and comes back to the page after signing in (if the route is `returnable`); a missing permission shows the forbidden page.
- **Ignored taps:** a missing or malformed `deepLink`, an absolute URL, or a path with no `RoutePolicy` does nothing beyond opening the app. The log shows `Push tap ignored: <deepLink>`.
- **No `deepLink`:** to open a page from entity ids instead (for example `itemId`), extend `pushTapLocation` in `lib/app/router/push_tap_location.dart`.
- **Testing:** `test/app/router/push_tap_routing_test.dart` drives taps through a fake `PushTapSource`. No flavor ships Firebase files, so real pushes are not tested on an emulator.
```

- [ ] **Step 2: `docs/optional-capabilities.md`** — after the line "When enabling push, initialization errors surface…", add:

```markdown
With push on, `App` calls `PushNotificationService.init()` once after the first frame, so the notification permission prompt appears over the first screen; a failure is logged and the app runs without push. To show an explanation screen before the prompt, move the `_startPush` call in `lib/app/app.dart` to where that screen finishes. Taps open the page in the payload's `deepLink` ([Deep links](deep-links.md#notification-taps)).
```

- [ ] **Step 3: `docs/error-handling-and-logging.md`** — replace the first paragraph of "## Offline" with:

```markdown
Online means a network interface is up **and** the backend answers. `connectivity_plus` (7.3.1) reports the interface; with `ENABLE_REACHABILITY_CHECK=true` (the default) `ReachabilityConnectivityService` (`lib/core/network/connectivity/`) confirms the backend by requesting `API_BASE_URL` + `HEALTH_CHECK_PATH`: any HTTP reply, even a 404 or 500, counts as reachable; a connection error or timeout does not. It probes at the first read, when the interface comes up, on resume, and when a real request fails to connect; while unreachable it retries after 2s, 4s, 8s, 16s, 32s, then every 60s, and stops while the app is in the background. A request that gets any reply marks the backend reachable at once. `onlineStatusProvider` turns this into `true`/`false`, waiting 2 seconds before reporting offline (Android briefly drops the network during a Wi-Fi ↔ mobile handoff) and reporting online at once. With the flag off, online means only that an interface is up.

In mock mode, Settings has "Dev: simulate unreachable backend", which makes every request fail with a connection error so the banner can be seen.
```

- [ ] **Step 4: `docs/networking-and-api.md`** — after the "Retries and offline:" paragraph add:

```markdown
Reachability: `ENABLE_REACHABILITY_CHECK` (default `true`) and `HEALTH_CHECK_PATH` (default `/`) control the probe behind the offline banner. The probe uses its own Dio with no auth, retry or logging and a 5-second timeout, and any HTTP reply counts, so the default works against any backend; point `HEALTH_CHECK_PATH` at a cheap route (such as `/health`) to keep the probe light. `ReachabilityInterceptor` is first in the main Dio chain and reports what real requests saw. See [Error handling and logging](error-handling-and-logging.md#offline).
```

- [ ] **Step 5: `docs/react-bedrock-parity.md`** — in the "Offline banner" row, change `connectivity_plus → onlineStatusProvider → AppOfflineBanner in AppScaffold` to `connectivity_plus + reachability probe → onlineStatusProvider → AppOfflineBanner in AppScaffold`.

- [ ] **Step 6: `CHANGELOG.md`** — get the time with `TZ=Asia/Kuala_Lumpur date '+%Y-%m-%d %H:%M'` and add at the top (below the intro):

```markdown
## <YYYY-MM-DD HH:MM> — Notification taps and reachability

- Added: tapping a notification opens the page in its `deepLink` (an app-relative path), through the route policy: sign-in then return, the forbidden page for a missing permission; a link the app can't open is ignored and logged (docs/deep-links.md#notification-taps).
- Fixed: push never started with `ENABLE_PUSH=true`; `App` now calls `init()` after the first frame, and a cold-start tap is no longer lost.
- Changed: the offline banner shows when the backend can't be reached, not only when no network interface is up (`ENABLE_REACHABILITY_CHECK`, default on; `HEALTH_CHECK_PATH`, default `/`).
- Added: in mock mode, Settings' "Dev: simulate unreachable backend" switch.
```

(Use the real time from the command in place of `<YYYY-MM-DD HH:MM>`.)

- [ ] **Step 7: Roadmap** — in `docs/superpowers/2026-12-07-production-readiness-roadmap.md`:
- Line 3 status: add "4 (closing deferred gaps, PR #<n>)" to the done list once merged (the controller fills in the PR number at merge), and "Next: sub-project 5, opt-in product services."
- In the Status log, add a sub-project 4 entry in the same shape as sub-project 3's: what shipped, the deviations listed at the top of this plan, and carry-forward notes:
  - **For sub-project 5.** Analytics can log ignored push taps and reachability changes; remote config can override `HEALTH_CHECK_PATH`-style settings only through `Env` today.
  - **For sub-project 7.** The debug drawer can show reachability (interface up, last probe result, backoff step) and fire a test notification tap through `PushTapSource`.
  - **Deferred.** Real push delivery is untested (no Firebase files in any flavor); no route fallback from entity ids; absolute URLs in `deepLink` are refused by design.

- [ ] **Step 8: Check and commit**

Run: `flutter test --no-pub test/tool`
Expected: PASS (docs rulebook and doc-link tests).

```bash
git add docs CHANGELOG.md
git -c core.hooksPath=.githooks commit -m "docs: document notification taps and the reachability check"
```

---

### Task 11: Full verification (controller)

- [ ] **Step 1: Local checks**

Run each; all must pass:
- `dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver` → 0 changed
- `flutter analyze --fatal-infos --fatal-warnings` → No issues found
- `flutter test --no-pub` → 0 failed
- `dart run tool/check_architecture.dart`, `dart run tool/check_native_config.dart`, `dart run tool/check_design_tokens.dart`, `dart run tool/check_material_icons.dart` → pass
- `flutter gen-l10n` then `git status --short lib/l10n` → no drift (restore CRLF-only changes)
- `dart run tool/verify_generators.dart` → pass (the router files it inserts into changed only outside the anchors)

- [ ] **Step 2: Emulator** — build and install the dev flavor (`flutter build apk --debug --flavor dev`; there is no `-t lib/main_dev.dart`), run the seven integration flows (Task 9 Step 3), and check by hand: Settings → "Dev: simulate unreachable backend" on → banner within about 2 seconds; off → banner gone; airplane mode on → banner; off → banner gone after the probe answers. Large text (2×) and dark mode on Settings.

- [ ] **Step 3: Report** — list anything not run (iOS, real push) honestly. Push, PR and merge only on the owner's instruction.
