# Debug drawer Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Dev and staging builds get an in-app debug drawer (Environment, Logs, Session, Services, Actions) opened from a floating bug button; production binaries never contain it, and CI proves it.

**Architecture:** All drawer code lives in a new top-level `lib/debug/`, imported only by `lib/app/app.dart`, `lib/bootstrap.dart` and `lib/app/composition/*`. Every reference is behind `const bool debugToolsAvailable = appFlavor != 'prod'` (Flutter's `appFlavor` is a compile-time const), so AOT drops the drawer from prod builds; `App` also refuses a prod `Env` at runtime; a CI tool scans the prod binaries for a marker string. Panels read existing providers; the only new state is a recording analytics sink, a pin-mismatch log and a persisted API-mode override applied on the next launch.

**Tech Stack:** Flutter 3.44.6, Riverpod, GetIt, Talker (`talker_flutter` `TalkerScreen`), shared_preferences, flutter_dotenv, go_router.

**Spec:** `docs/superpowers/specs/2026-12-09-debug-drawer-design.md` (read it; this plan argues from it).

## Spike result (ran before planning, 2026-12-09)

A temporary library declared `const bool spikeToolsAvailable = appFlavor != 'prod'` and `const String spikeMarker = 'bedrock-debug-drawer-7f3a9c2e'`, used the marker as a `Semantics(identifier:)` inside a widget, and `main` referenced it only through `spikeToolsAvailable && !flavor.isProd ? SpikeHost(child: x) : x` (const `&&` runtime, the same shape `App` uses). Built with `flutter build apk --release --flavor <prod|staging> --target-platform android-arm64`:

| Build | Marker in `lib/arm64-v8a/libapp.so` | Marker in the raw APK bytes |
| --- | --- | --- |
| prod | absent | absent |
| staging | present (Latin-1) | present |

`libapp.so` is **stored uncompressed** in the APK (`unzip -v`: `Stored`, 0%), so the checker scans the raw file bytes: no zip library is needed and the same tool works on the iOS `App.framework/App` binary. The staging positive control catches a future change that compresses or strips the literal. Local gotcha: after an emulator `integration_test` run, `--no-pub` release builds fail (`package dev.flutter.plugins.integration_test does not exist` in `GeneratedPluginRegistrant.java`); build without `--no-pub` so Flutter regenerates the registrant.

## Global Constraints

- Dependencies: none added. No native code changes.
- `lib/debug/` may be imported only by `lib/app/app.dart`, `lib/bootstrap.dart`, files under `lib/app/composition/`, and files under `lib/debug/` (tests and `integration_test/` are outside `lib/` and free).
- Every reference to `lib/debug/` from those files sits behind `debugToolsAvailable` (const); `App` mounts the host only for a loaded, non-prod `Env`.
- The drawer's text is English literals (exemption added to `CLAUDE.md` and `docs/rules/localization.md` in Task 10). Everything else still follows `CLAUDE.md`: shared widgets from `lib/shared/widgets` (no raw `FloatingActionButton`, `Switch`, `TextField`, `ListTile`, `Card`, `AlertDialog`…; `test/tool/shared_widget_usage_test.dart` enforces it), semantic tokens (`AppSpacing`, `context.appColors`, `context.appText`; `dart run tool/check_design_tokens.dart`), `AppIcons.*` only (`dart run tool/check_material_icons.dart`).
- Never render, log or put into semantics a token value. Only times derived from tokens leave `token_expiry.dart`.
- The Environment panel renders a fixed list of `Env` fields, never a loop over `dotenv.env`.
- Prefs keys: `flutter_bedrock.debug.api_mode` (`mock` | `remote`), `flutter_bedrock.debug.button_position`.
- New env key `REMOTE_API_BASE_URL` (empty) in `.env.dev`, `.env.staging`, `.env.example` only; never `.env.prod`.
- Commits: conventional commits (`tool/check_commits.dart` strict mode: no `fixup!`/`squash!`/`amend!`), each ending with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- `.env.dev` currently has an owner change stashed (`git stash list`: "owner ENABLE_AUTH edit"). Do not pop or drop that stash; the controller restores it at the end.
- Checks every task must leave green: `flutter analyze --fatal-infos --fatal-warnings`, `dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver`, the task's tests, and `flutter test --no-pub` before its commit.

---

## File structure

```
lib/debug/
  debug_tools.dart                  const debugToolsAvailable, debugToolsMarker, DebugPrefKeys
  debug_providers.dart              providers for the debug services and env file values
  debug_format.dart                 formatDebugTime / formatDebugDuration helpers
  token_expiry.dart                 jwtExpiry, tokenExpiry
  recording_analytics_sink.dart     RecordingAnalyticsSink, RecordedAnalyticsEvent
  pin_mismatch_log.dart             PinMismatchLog, PinMismatchEntry
  api_mode_override.dart            readApiModeOverride, apiModeOverrides, apiModeRefusal, loadEnvForDebugBuild
  clear_app_data.dart               clearAppData
  debug_drawer_host.dart            DebugDrawerHost (button + drawer layer + back handling)
  debug_drawer.dart                 DebugDrawer (AppScaffold + AppTabs)
  panels/environment_panel.dart
  panels/logs_panel.dart
  panels/session_panel.dart
  panels/services_panel.dart
  panels/actions_panel.dart
lib/app/composition/debug_composition.dart   registerDebugTools(Env)
lib/demo/reset_demo.dart                     resetDemo(WidgetRef)
tool/check_debug_exclusion.dart
```

Modified: `tool/check_architecture.dart`, `lib/core/di/providers.dart` (`envProvider`), `lib/core/network/connectivity/reachability_connectivity_service.dart` (`snapshot`), `lib/core/remote_config/remote_config.dart` (`values`, `lastFetchedAt`), `lib/features/app_gate/presentation/app_gate_controller.dart` (`lastCheckedAt`), `lib/demo/mock_backend.dart` (`tokenExpiresAt`), `lib/app/router/push_tap_router.dart` (`PushTapRouter.openLocation`), `lib/app/composition/product_services.dart`, `lib/bootstrap.dart`, `lib/app/app.dart`, `lib/app/screens/settings_screen.dart`, `lib/shared/widgets/app_icon/app_icons.dart` (`debug`), ARBs, `integration_test/bedrock_test.dart`, `.github/workflows/ci.yml`, docs.

---

### Task 1: Exclusion checker tool

**Files:**
- Create: `tool/check_debug_exclusion.dart`
- Create: `lib/debug/debug_tools.dart`
- Test: `test/tool/check_debug_exclusion_test.dart`

**Interfaces:**
- Produces: `lib/debug/debug_tools.dart` with `const bool debugToolsAvailable`, `const String debugToolsMarker = 'bedrock-debug-drawer-7f3a9c2e'`, `abstract final class DebugPrefKeys { apiMode, buttonPosition }`.
- Produces: `bool containsMarker(Uint8List bytes, String marker)`, `String readMarker(String debugToolsSource)`, `Future<int> runCheck(List<String> args, {StringSink? out, StringSink? err, String markerSourcePath = 'lib/debug/debug_tools.dart'})` in `tool/check_debug_exclusion.dart`. Exit codes: 0 expectation holds, 1 it does not, 64 usage error.

- [ ] **Step 1: Create `lib/debug/debug_tools.dart`**

```dart
import 'package:flutter/services.dart' show appFlavor;

/// True in dev and staging builds, false in prod. `appFlavor` is a
/// compile-time constant (`--flavor`), so code behind `if
/// (debugToolsAvailable)` is removed from prod builds entirely
/// (docs/debug-drawer.md).
const bool debugToolsAvailable = appFlavor != 'prod';

/// Compiled into a binary only together with the drawer.
/// `tool/check_debug_exclusion.dart` searches release binaries for it: CI
/// fails if a prod binary contains it, or a staging binary does not.
const String debugToolsMarker = 'bedrock-debug-drawer-7f3a9c2e';

/// Preference keys owned by the debug drawer.
abstract final class DebugPrefKeys {
  /// `mock` or `remote`: the API mode the next launch uses. Absent: follow
  /// the env file.
  static const apiMode = 'flutter_bedrock.debug.api_mode';

  /// Where the bug button rests: `<start|end>:<fraction of height>`.
  static const buttonPosition = 'flutter_bedrock.debug.button_position';
}
```

- [ ] **Step 2: Write the failing test** `test/tool/check_debug_exclusion_test.dart`

```dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_debug_exclusion.dart';

Uint8List _bytes(List<int> middle) =>
    Uint8List.fromList([...List.filled(1000, 7), ...middle, 0, 1, 2]);

void main() {
  const marker = 'bedrock-debug-drawer-test';

  test('finds the marker as Latin-1 and as UTF-16LE', () {
    expect(containsMarker(_bytes(latin1.encode(marker)), marker), isTrue);
    final utf16 = [
      for (final unit in marker.codeUnits) ...[unit & 0xff, unit >> 8],
    ];
    expect(containsMarker(_bytes(utf16), marker), isTrue);
  });

  test('a partial or absent marker is not found', () {
    expect(containsMarker(_bytes(latin1.encode('bedrock-debug')), marker),
        isFalse);
    expect(containsMarker(_bytes(const []), marker), isFalse);
  });

  test('reads the marker from debug_tools.dart source', () {
    expect(
      readMarker("const String debugToolsMarker = 'abc-123';"),
      'abc-123',
    );
    expect(() => readMarker('nothing here'), throwsFormatException);
  });

  test('the real marker source parses', () {
    final source = File('lib/debug/debug_tools.dart').readAsStringSync();
    expect(readMarker(source), isNotEmpty);
  });

  group('runCheck', () {
    late Directory dir;
    late String markerSource;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('exclusion');
      markerSource = '${dir.path}/debug_tools.dart';
      File(markerSource)
          .writeAsStringSync("const String debugToolsMarker = '$marker';");
    });
    tearDown(() => dir.deleteSync(recursive: true));

    Future<int> check(List<int> content, String expect) {
      final file = File('${dir.path}/bin')..writeAsBytesSync(_bytes(content));
      return runCheck(
        [file.path, '--expect', expect],
        out: StringBuffer(),
        err: StringBuffer(),
        markerSourcePath: markerSource,
      );
    }

    test('absent holds only without the marker', () async {
      expect(await check(const [], 'absent'), 0);
      expect(await check(latin1.encode(marker), 'absent'), 1);
    });

    test('present holds only with the marker', () async {
      expect(await check(latin1.encode(marker), 'present'), 0);
      expect(await check(const [], 'present'), 1);
    });

    test('usage errors exit 64', () async {
      final err = StringBuffer();
      expect(await runCheck(const [], err: err, out: StringBuffer()), 64);
      expect(
        await runCheck(
          ['${dir.path}/missing', '--expect', 'absent'],
          err: err,
          out: StringBuffer(),
          markerSourcePath: markerSource,
        ),
        64,
      );
      expect(
        await runCheck(
          [markerSource, '--expect', 'maybe'],
          err: err,
          out: StringBuffer(),
          markerSourcePath: markerSource,
        ),
        64,
      );
    });
  });
}
```

- [ ] **Step 3: Run it to verify it fails**

Run: `flutter test --no-pub test/tool/check_debug_exclusion_test.dart`
Expected: FAIL (compile error: `tool/check_debug_exclusion.dart` does not exist).

- [ ] **Step 4: Implement `tool/check_debug_exclusion.dart`**

```dart
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Proves the debug drawer is (or is not) compiled into a release binary.
///
///   dart run tool/check_debug_exclusion.dart <file> --expect absent|present
///
/// <file> is an APK (Android stores lib/*/libapp.so uncompressed, so its
/// bytes are searched as they are) or a raw binary such as iOS
/// Runner.app/Frameworks/App.framework/App. The marker is read from
/// lib/debug/debug_tools.dart. Exit 0: as expected; 1: not; 64: usage.
/// CI runs `absent` on prod builds and `present` on the staging build, the
/// positive control that proves the search can see the marker
/// (docs/debug-drawer.md#production-exclusion).
Future<void> main(List<String> args) async {
  exitCode = await runCheck(args);
}

Future<int> runCheck(
  List<String> args, {
  StringSink? out,
  StringSink? err,
  String markerSourcePath = 'lib/debug/debug_tools.dart',
}) async {
  final stdoutSink = out ?? stdout;
  final stderrSink = err ?? stderr;
  const usage =
      'Usage: dart run tool/check_debug_exclusion.dart <file> '
      '--expect absent|present';
  if (args.length != 3 || args[1] != '--expect') {
    stderrSink.writeln(usage);
    return 64;
  }
  final expectPresent = switch (args[2]) {
    'present' => true,
    'absent' => false,
    _ => null,
  };
  if (expectPresent == null) {
    stderrSink.writeln(usage);
    return 64;
  }
  final file = File(args[0]);
  if (!file.existsSync()) {
    stderrSink.writeln('No such file: ${args[0]}');
    return 64;
  }
  final String marker;
  try {
    marker = readMarker(File(markerSourcePath).readAsStringSync());
  } on Object catch (error) {
    stderrSink.writeln('Cannot read the marker from $markerSourcePath: $error');
    return 64;
  }
  final found = containsMarker(await file.readAsBytes(), marker);
  if (found == expectPresent) {
    stdoutSink.writeln(
      'OK: the debug drawer marker is ${found ? 'present in' : 'absent from'} '
      '${args[0]}.',
    );
    return 0;
  }
  stderrSink.writeln(
    found
        ? 'FAIL: ${args[0]} contains the debug drawer (marker "$marker"). '
              'A reference to lib/debug/ escaped the debugToolsAvailable '
              'guard (docs/debug-drawer.md#production-exclusion).'
        : 'FAIL: ${args[0]} does not contain the marker "$marker", so this '
              'check cannot see the drawer. Has the binary format changed '
              '(compressed native libraries, obfuscated strings)?',
  );
  return 1;
}

/// The marker's value from `debug_tools.dart` source.
String readMarker(String debugToolsSource) {
  final match = RegExp(
    r'''debugToolsMarker\s*=\s*'([^']+)';''',
  ).firstMatch(debugToolsSource);
  if (match == null) {
    throw const FormatException('debugToolsMarker declaration not found');
  }
  return match.group(1)!;
}

/// Whether [bytes] contain [marker] as Latin-1 or UTF-16LE (the two forms a
/// Dart AOT snapshot stores string literals in).
bool containsMarker(Uint8List bytes, String marker) => [
  latin1.encode(marker),
  [for (final unit in marker.codeUnits) ...[unit & 0xff, unit >> 8]],
].any((needle) => _indexOf(bytes, needle) >= 0);

int _indexOf(Uint8List haystack, List<int> needle) {
  if (needle.isEmpty) return 0;
  final first = needle.first;
  final last = haystack.length - needle.length;
  var i = 0;
  while (i <= last) {
    i = haystack.indexOf(first, i);
    if (i < 0 || i > last) return -1;
    var j = 1;
    while (j < needle.length && haystack[i + j] == needle[j]) {
      j++;
    }
    if (j == needle.length) return i;
    i++;
  }
  return -1;
}
```

- [ ] **Step 5: Run the test to verify it passes**

Run: `flutter test --no-pub test/tool/check_debug_exclusion_test.dart`
Expected: PASS (all 7 tests).

- [ ] **Step 6: Format, analyze, commit**

```bash
dart format lib/debug tool/check_debug_exclusion.dart test/tool/check_debug_exclusion_test.dart
flutter analyze --fatal-infos --fatal-warnings
git add lib/debug/debug_tools.dart tool/check_debug_exclusion.dart test/tool/check_debug_exclusion_test.dart
git commit -m "feat: add the debug-tools flag and the binary exclusion check"
```

(`debugToolsAvailable` and `DebugPrefKeys` stay unused until later tasks; public top-level constants are not flagged as unused. If the analyzer does flag them, do not add an ignore comment: keep the file uncommitted and commit it with Task 2.)

---

### Task 2: Architecture boundary for `lib/debug/`

**Files:**
- Modify: `tool/check_architecture.dart`
- Modify: `test/tool/architecture_test.dart`
- Modify: `docs/rules/architecture.md`

**Interfaces:**
- Produces: violation message suffix `lib/debug is dev/staging only; import it from app composition` (the rulebook case name is `lib/debug is dev/staging only`).

- [ ] **Step 1: Write the failing test** (append to `test/tool/architecture_test.dart` inside `main`)

```dart
  test('only app composition imports lib/debug', () {
    const debug =
        "import 'package:flutter_bedrock/debug/debug_tools.dart';";
    for (final file in [
      'lib/core/config/env.dart',
      'lib/shared/widgets/app_card/app_card.dart',
      'lib/features/items/presentation/screens/items_screen.dart',
      'lib/app/screens/settings_screen.dart',
      'lib/demo/mock_backend.dart',
    ]) {
      expect(
        architectureViolations(file, debug),
        [contains('lib/debug is dev/staging only')],
        reason: file,
      );
    }
    for (final file in [
      'lib/app/app.dart',
      'lib/bootstrap.dart',
      'lib/app/composition/debug_composition.dart',
      'lib/debug/panels/actions_panel.dart',
    ]) {
      expect(architectureViolations(file, debug), isEmpty, reason: file);
    }
    expect(
      architectureViolations(
        'lib/features/items/data/source.dart',
        "import '../../../debug/debug_tools.dart';",
      ),
      hasLength(1),
    );
  });
```

- [ ] **Step 2: Run it to verify it fails**

Run: `flutter test --no-pub test/tool/architecture_test.dart`
Expected: FAIL (`only app composition imports lib/debug`: empty violations).

- [ ] **Step 3: Implement** — in `architectureViolations`, after the feature-layer check, inside the import loop:

```dart
    if (target.contains('lib/debug/') && !_mayImportDebug(file)) {
      violations.add(
        '$file imports $raw: lib/debug is dev/staging only; import it from '
        'app composition',
      );
    }
```

and add at the bottom of the file:

```dart
/// The files allowed to reach the debug drawer; each guards the reference
/// with the const `debugToolsAvailable` (docs/debug-drawer.md).
bool _mayImportDebug(String file) =>
    file.startsWith('lib/debug/') ||
    file == 'lib/app/app.dart' ||
    file == 'lib/bootstrap.dart' ||
    file.startsWith('lib/app/composition/');
```

Note the existing `core` rule already rejects `lib/core` → `/demo/`, `/features/`, `/catalog/`; `lib/core` → `lib/debug/` now gets the new message only (one violation), which the test expects.

- [ ] **Step 4: Run it to verify it passes**

Run: `flutter test --no-pub test/tool/architecture_test.dart` → PASS. Run `dart run tool/check_architecture.dart` → `Architecture boundaries are valid.`

- [ ] **Step 5: Rulebook entry** — add to `docs/rules/architecture.md`, after "Features do not reach into each other's data or domain", in the file's existing Incorrect/Correct format:

````markdown
## The debug drawer stays in app composition

`lib/debug/` exists only in dev and staging builds. Only `lib/app/app.dart`, `lib/bootstrap.dart` and `lib/app/composition/` import it, each behind the const `debugToolsAvailable`, so prod builds compile it out (docs/debug-drawer.md).

Incorrect:

```dart
// lib/features/items/presentation/screens/items_screen.dart
import 'package:flutter_bedrock/debug/debug_tools.dart';
```

Correct:

```dart
// lib/app/app.dart
if (debugToolsAvailable && env != null && !env.flavor.isProd) {
  child = DebugDrawerHost(child: child);
}
```

**Enforced by:** `tool/check_architecture.dart` (case `lib/debug is dev/staging only`)
````

Run: `flutter test --no-pub test/tool/docs_rulebook_test.dart` and `dart run tool/check_rulebook.dart` → both pass (read `test/tool/docs_rulebook_test.dart` first if it fails; it matches `(case \`...\`)` text against the tool source).

- [ ] **Step 6: Commit**

```bash
git add tool/check_architecture.dart test/tool/architecture_test.dart docs/rules/architecture.md
git commit -m "feat: keep lib/debug importable only from app composition"
```

---

### Task 3: Read-only core additions

**Files:**
- Modify: `lib/core/di/providers.dart` (add `envProvider`)
- Modify: `lib/core/network/connectivity/reachability_connectivity_service.dart`
- Modify: `lib/core/remote_config/remote_config.dart`
- Modify: `lib/features/app_gate/presentation/app_gate_controller.dart`
- Modify: `lib/demo/mock_backend.dart`
- Modify (fakes implementing `RemoteConfig`): `test/app/product_services_lifecycle_test.dart` (`_RecordingRemoteConfig`), `test/app/screens/settings_screen_test.dart` (`_RecordingRemoteConfig`), and any other `implements RemoteConfig` found by `grep -rn "implements RemoteConfig" lib test`.
- Test: `test/core/network/connectivity/reachability_snapshot_test.dart`, `test/core/remote_config/remote_config_values_test.dart`, `test/features/app_gate/app_gate_last_checked_test.dart`, `test/demo/mock_backend_token_expiry_test.dart`

**Interfaces:**
- Produces: `final envProvider = Provider<Env?>((ref) => Env.maybeInstance);` in `lib/core/di/providers.dart` (import `package:flutter_bedrock/core/config/env.dart`).
- Produces: `class ReachabilitySnapshot { final bool? interfaceUp; final bool? reachable; final DateTime? lastProbeAt; final int backoffStep; }` and `ReachabilitySnapshot get snapshot` on `ReachabilityConnectivityService`; new optional constructor parameter `DateTime Function()? now`.
- Produces: on `RemoteConfig`: `Map<String, Object?> get values;` and `DateTime? get lastFetchedAt;`.
- Produces: `DateTime? get lastCheckedAt` on `AppGateController`.
- Produces: `DateTime? tokenExpiresAt(String token)` on `MockBackend`.

- [ ] **Step 1: Write the failing tests**

`test/core/network/connectivity/reachability_snapshot_test.dart`:

```dart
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
```

`test/core/remote_config/remote_config_values_test.dart`:

```dart
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config_source.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Source implements RemoteConfigSource {
  @override
  Future<Map<String, Object?>> fetch() async => {'a': true, 'b': 3};
}

void main() {
  test('the disabled config has no values and no fetch time', () {
    const config = DefaultsRemoteConfig();
    expect(config.values, isEmpty);
    expect(config.lastFetchedAt, isNull);
  });

  test('the cached config exposes its values and fetch time', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await KeyValueStore.create();
    final fetchedAt = DateTime.utc(2026, 12, 9, 8, 30);
    final config = CachedRemoteConfig(
      store: store,
      logger: AppLogger(),
      source: _Source(),
      refreshInterval: const Duration(hours: 1),
      now: () => fetchedAt,
    );
    expect(config.values, isEmpty);
    expect(config.lastFetchedAt, isNull);
    await config.refresh(force: true);
    expect(config.values, {'a': true, 'b': 3});
    expect(() => config.values['c'] = 1, throwsUnsupportedError);
    expect(config.lastFetchedAt, fetchedAt);
    await config.dispose();
  });
}
```

(Check `CachedRemoteConfig`'s and `DefaultsRemoteConfig`'s constructors in `lib/core/remote_config/remote_config.dart` before running; adjust named arguments — `now:`, a `const` constructor — to what exists. Do not change their constructors.)

`test/features/app_gate/app_gate_last_checked_test.dart`: build a `ProviderContainer` the way `test/features/app_gate/` tests already do (reuse `test/support/app_gate_fakes.dart`), with `appGateClockProvider` overridden to a fixed `DateTime`; read `appGateProvider`, `await` one check (`container.read(appGateProvider.notifier).retry()`), then assert `container.read(appGateProvider.notifier).lastCheckedAt` equals the fixed time.

`test/demo/mock_backend_token_expiry_test.dart`:

```dart
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('demo tokens report issue time plus their lifetime', () {
    final issued = DateTime(2026, 12, 9, 9);
    final backend = MockBackend(clock: () => issued);
    final issuedMillis = issued.millisecondsSinceEpoch;
    expect(
      backend.tokenExpiresAt('demo.a.$issuedMillis.1'),
      issued.add(backend.accessTokenLifetime),
    );
    expect(
      backend.tokenExpiresAt('demo.r.$issuedMillis.1'),
      issued.add(backend.refreshTokenLifetime),
    );
  });

  test('anything else is unknown', () {
    final backend = MockBackend();
    for (final token in ['', 'a.b.c', 'demo.x.1.1', 'demo.a.notanumber.1']) {
      expect(backend.tokenExpiresAt(token), isNull, reason: token);
    }
  });
}
```

(Check `MockBackend`'s constructor for the clock parameter name — the file uses `_clock()`; use the existing parameter.)

- [ ] **Step 2: Run them to verify they fail**

Run: `flutter test --no-pub test/core/network/connectivity/reachability_snapshot_test.dart test/core/remote_config/remote_config_values_test.dart test/features/app_gate/app_gate_last_checked_test.dart test/demo/mock_backend_token_expiry_test.dart`
Expected: FAIL (missing `snapshot`, `now`, `values`, `lastFetchedAt`, `lastCheckedAt`, `tokenExpiresAt`).

- [ ] **Step 3: Implement**

Reachability (add above the class; add the field and getter inside):

```dart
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
```

Constructor gains `DateTime Function()? now` → `_now = now ?? DateTime.now`; field `final DateTime Function() _now; DateTime? _lastProbeAt;`. In `_probeOnce`, right after the stale-epoch check and before `_reachable = reachable;`, set `_lastProbeAt = _now();`. Getter:

```dart
  ReachabilitySnapshot get snapshot => ReachabilitySnapshot(
    interfaceUp: _interfaceUp,
    reachable: _reachable,
    lastProbeAt: _lastProbeAt,
    backoffStep: _step,
  );
```

(`import 'package:flutter/foundation.dart' show immutable;` — or `package:meta/meta.dart` if that is what core already uses; match the folder.)

RemoteConfig interface, with doc comments:

```dart
  /// Every current value by key (read-only). Empty while disabled.
  Map<String, Object?> get values;

  /// When values were last fetched; `null` if never or while disabled.
  DateTime? get lastFetchedAt;
```

`DefaultsRemoteConfig`: `values => const {}`, `lastFetchedAt => null`. `CachedRemoteConfig`: `values => Map.unmodifiable(_values)`, `lastFetchedAt => DateTime.tryParse(_store.getString(PrefKeys.remoteConfigFetchedAt) ?? '')`. Test fakes: `values => const {}`, `lastFetchedAt => null`.

`AppGateController`: `/// When the last check started (null before the first). Read-only.` `DateTime? get lastCheckedAt => _lastAttempt;`

`MockBackend`:

```dart
  /// When a demo token stops being accepted by its lifetime alone (Dev
  /// revocations are not reflected); `null` for anything that is not a demo
  /// token. The debug drawer shows it; never the token.
  DateTime? tokenExpiresAt(String token) {
    final parts = token.split('.');
    if (parts.length != 4) return null;
    final lifetime = switch (parts[1]) {
      'a' => accessTokenLifetime,
      'r' => refreshTokenLifetime,
      _ => null,
    };
    final millis = int.tryParse(parts[2]);
    if (lifetime == null || millis == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis).add(lifetime);
  }
```

`envProvider` in `lib/core/di/providers.dart`:

```dart
/// The loaded configuration (`null` before `Env.load`, e.g. in widget tests
/// that never load it). Tests override it.
final envProvider = Provider<Env?>((ref) => Env.maybeInstance);
```

- [ ] **Step 4: Run the tests to verify they pass**, then the whole suite: `flutter test --no-pub` → all pass.

- [ ] **Step 5: Commit**

```bash
git add lib/core lib/features/app_gate lib/demo/mock_backend.dart test
git commit -m "feat: expose read-only reachability, remote config, gate and token state"
```

---

### Task 4: Debug services (token expiry, analytics recording, pin mismatches)

**Files:**
- Create: `lib/debug/token_expiry.dart`, `lib/debug/recording_analytics_sink.dart`, `lib/debug/pin_mismatch_log.dart`, `lib/debug/debug_format.dart`
- Test: `test/debug/token_expiry_test.dart`, `test/debug/recording_analytics_sink_test.dart`, `test/debug/pin_mismatch_log_test.dart`, `test/debug/debug_format_test.dart`

**Interfaces:**
- Produces: `DateTime? jwtExpiry(String token)`; `DateTime? tokenExpiry(String? token, {DateTime? Function(String token)? mockExpiry})`.
- Produces: `class RecordedAnalyticsEvent { String name; Map<String, Object> params; DateTime at; }`, `class RecordingAnalyticsSink extends ChangeNotifier implements AnalyticsSink` with `RecordingAnalyticsSink({int capacity = 50, DateTime Function()? now})`, `List<RecordedAnalyticsEvent> get events` (newest first, unmodifiable).
- Produces: `class PinMismatchEntry { String host; String receivedPin; DateTime at; }`, `class PinMismatchLog extends ChangeNotifier` with `PinMismatchLog({int capacity = 10, DateTime Function()? now})`, `void record({required String host, required String receivedPin})`, `List<PinMismatchEntry> get entries` (newest first).
- Produces: `String formatDebugTime(DateTime? time)` (`—` for null, local `yyyy-MM-dd HH:mm:ss`), `String formatDebugRemaining(DateTime expiresAt, DateTime now)` (`in 1h 2m`, `in 40s`, `expired 3m ago`).

- [ ] **Step 1: Write the failing tests**

`test/debug/token_expiry_test.dart`:

```dart
import 'dart:convert';

import 'package:flutter_bedrock/debug/token_expiry.dart';
import 'package:flutter_test/flutter_test.dart';

String _jwt(Map<String, Object?> payload) {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part(payload)}.c2lnbmF0dXJl';
}

void main() {
  test('reads exp from a JWT', () {
    expect(
      jwtExpiry(_jwt({'sub': 'u1', 'exp': 1796817600})),
      DateTime.fromMillisecondsSinceEpoch(1796817600 * 1000, isUtc: true),
    );
  });

  test('a JWT without a numeric exp, or not a JWT, is unknown', () {
    expect(jwtExpiry(_jwt({'sub': 'u1'})), isNull);
    expect(jwtExpiry(_jwt({'exp': 'soon'})), isNull);
    expect(jwtExpiry('opaque-token'), isNull);
    expect(jwtExpiry('a.%%%.c'), isNull);
    expect(jwtExpiry('demo.a.1.1'), isNull);
  });

  test('tokenExpiry prefers the JWT, then the mock backend', () {
    final mock = DateTime(2026, 12, 9, 12);
    expect(tokenExpiry(null, mockExpiry: (_) => mock), isNull);
    expect(tokenExpiry('demo.a.1.1', mockExpiry: (_) => mock), mock);
    expect(tokenExpiry('opaque'), isNull);
    expect(
      tokenExpiry(_jwt({'exp': 1}), mockExpiry: (_) => mock),
      DateTime.fromMillisecondsSinceEpoch(1000, isUtc: true),
    );
  });
}
```

`test/debug/recording_analytics_sink_test.dart`:

```dart
import 'package:flutter_bedrock/debug/recording_analytics_sink.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keeps the newest events up to capacity and notifies', () async {
    var tick = 0;
    final sink = RecordingAnalyticsSink(
      capacity: 3,
      now: () => DateTime(2026, 12, 9, 10, 0, tick++),
    );
    var notified = 0;
    sink.addListener(() => notified++);
    for (var i = 0; i < 4; i++) {
      await sink.logEvent('e$i', {'i': i});
    }
    await sink.logScreenView('/items');
    expect(sink.events.map((e) => e.name), ['screen_view', 'e3', 'e2']);
    expect(sink.events.first.params, {'screen': '/items'});
    expect(notified, 5);
    expect(() => sink.events.add(sink.events.first), throwsUnsupportedError);
  });

  test('user ids and collection changes are not recorded', () async {
    final sink = RecordingAnalyticsSink();
    await sink.setUserId('user-42');
    await sink.setCollectionEnabled(enabled: false);
    expect(sink.events, isEmpty);
  });
}
```

`test/debug/pin_mismatch_log_test.dart`:

```dart
import 'package:flutter_bedrock/debug/pin_mismatch_log.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keeps the newest mismatches up to capacity', () {
    final log = PinMismatchLog(capacity: 2);
    var notified = 0;
    log
      ..addListener(() => notified++)
      ..record(host: 'a.example.com', receivedPin: 'p1')
      ..record(host: 'b.example.com', receivedPin: 'p2')
      ..record(host: 'c.example.com', receivedPin: 'p3');
    expect(log.entries.map((e) => e.host), ['c.example.com', 'b.example.com']);
    expect(notified, 3);
  });
}
```

`test/debug/debug_format_test.dart`:

```dart
import 'package:flutter_bedrock/debug/debug_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats times and remaining durations', () {
    expect(formatDebugTime(null), '—');
    expect(formatDebugTime(DateTime(2026, 12, 9, 7, 5, 3)), '2026-12-09 07:05:03');
    final now = DateTime(2026, 12, 9, 10);
    expect(formatDebugRemaining(now.add(const Duration(seconds: 40)), now), 'in 40s');
    expect(
      formatDebugRemaining(now.add(const Duration(hours: 1, minutes: 2)), now),
      'in 1h 2m',
    );
    expect(
      formatDebugRemaining(now.add(const Duration(days: 6, hours: 3)), now),
      'in 6d 3h',
    );
    expect(
      formatDebugRemaining(now.subtract(const Duration(minutes: 3)), now),
      'expired 3m ago',
    );
  });
}
```

- [ ] **Step 2: Run them to verify they fail** — `flutter test --no-pub test/debug` → FAIL (files missing).

- [ ] **Step 3: Implement**

`lib/debug/token_expiry.dart`:

```dart
import 'dart:convert';

/// The `exp` claim of a JWT, or `null` when [token] is not a JWT with a
/// numeric `exp`. Only the time leaves this function: never log, show or
/// return any part of the token.
DateTime? jwtExpiry(String token) {
  final parts = token.split('.');
  if (parts.length != 3) return null;
  try {
    final payload = jsonDecode(
      utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
    );
    if (payload is! Map<String, dynamic>) return null;
    final exp = payload['exp'];
    if (exp is! num) return null;
    return DateTime.fromMillisecondsSinceEpoch(
      (exp * 1000).round(),
      isUtc: true,
    );
  } on FormatException {
    return null;
  }
}

/// When [token] expires: from its JWT `exp`, else from [mockExpiry] (the
/// demo backend's own format), else `null` (opaque token).
DateTime? tokenExpiry(
  String? token, {
  DateTime? Function(String token)? mockExpiry,
}) {
  if (token == null || token.isEmpty) return null;
  return jwtExpiry(token) ?? mockExpiry?.call(token);
}
```

`lib/debug/recording_analytics_sink.dart`:

```dart
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter_bedrock/core/analytics/analytics_sink.dart';

@immutable
class RecordedAnalyticsEvent {
  const RecordedAnalyticsEvent({
    required this.name,
    required this.params,
    required this.at,
  });

  final String name;
  final Map<String, Object> params;
  final DateTime at;
}

/// Keeps the most recent analytics events for the debug drawer. Registered
/// only in dev and staging (`registerDebugTools`); `SinkAnalyticsService`
/// hands it what every sink gets: consented, scrubbed events.
class RecordingAnalyticsSink extends ChangeNotifier implements AnalyticsSink {
  RecordingAnalyticsSink({this.capacity = 50, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final int capacity;
  final DateTime Function() _now;
  final ListQueue<RecordedAnalyticsEvent> _events = ListQueue();

  /// Newest first.
  List<RecordedAnalyticsEvent> get events =>
      List.unmodifiable(_events.toList().reversed);

  void _add(String name, Map<String, Object> params) {
    _events.addLast(
      RecordedAnalyticsEvent(
        name: name,
        params: Map.unmodifiable(params),
        at: _now(),
      ),
    );
    while (_events.length > capacity) {
      _events.removeFirst();
    }
    notifyListeners();
  }

  @override
  Future<void> logEvent(String name, Map<String, Object> params) async =>
      _add(name, params);

  @override
  Future<void> logScreenView(String screenName) async =>
      _add('screen_view', {'screen': screenName});

  /// Not recorded: the drawer never shows user ids.
  @override
  Future<void> setUserId(String? id) async {}

  @override
  Future<void> setCollectionEnabled({required bool enabled}) async {}
}
```

(Check `AnalyticsSink`'s exact method list in `lib/core/analytics/analytics_sink.dart` and implement every member.)

`lib/debug/pin_mismatch_log.dart`:

```dart
import 'dart:collection';

import 'package:flutter/foundation.dart';

@immutable
class PinMismatchEntry {
  const PinMismatchEntry({
    required this.host,
    required this.receivedPin,
    required this.at,
  });

  final String host;

  /// The SPKI hash the server presented (public, not a secret).
  final String receivedPin;
  final DateTime at;
}

/// The last certificate-pin mismatches, for the debug drawer. Fed by the
/// bootstrap `onMismatch` callback in dev and staging only.
class PinMismatchLog extends ChangeNotifier {
  PinMismatchLog({this.capacity = 10, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final int capacity;
  final DateTime Function() _now;
  final ListQueue<PinMismatchEntry> _entries = ListQueue();

  /// Newest first.
  List<PinMismatchEntry> get entries =>
      List.unmodifiable(_entries.toList().reversed);

  void record({required String host, required String receivedPin}) {
    _entries.addLast(
      PinMismatchEntry(host: host, receivedPin: receivedPin, at: _now()),
    );
    while (_entries.length > capacity) {
      _entries.removeFirst();
    }
    notifyListeners();
  }
}
```

`lib/debug/debug_format.dart`:

```dart
String _two(int value) => value.toString().padLeft(2, '0');

/// Local time as `yyyy-MM-dd HH:mm:ss`; `—` for null. Not localized: the
/// drawer is English-only (docs/debug-drawer.md).
String formatDebugTime(DateTime? time) {
  if (time == null) return '—';
  final t = time.toLocal();
  return '${t.year}-${_two(t.month)}-${_two(t.day)} '
      '${_two(t.hour)}:${_two(t.minute)}:${_two(t.second)}';
}

/// `in 1h 2m`, `in 40s`, or `expired 3m ago`: the two largest units.
String formatDebugRemaining(DateTime expiresAt, DateTime now) {
  final diff = expiresAt.difference(now);
  final text = _span(diff.abs());
  return diff.isNegative ? 'expired $text ago' : 'in $text';
}

String _span(Duration d) {
  final parts = <String>[
    if (d.inDays > 0) '${d.inDays}d',
    if (d.inHours % 24 > 0) '${d.inHours % 24}h',
    if (d.inMinutes % 60 > 0) '${d.inMinutes % 60}m',
    if (d.inSeconds % 60 > 0) '${d.inSeconds % 60}s',
  ];
  return parts.isEmpty ? '0s' : parts.take(2).join(' ');
}
```

- [ ] **Step 4: Run the tests to verify they pass** — `flutter test --no-pub test/debug` → PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/debug test/debug
git commit -m "feat: add token expiry, analytics recording and pin mismatch log for the debug drawer"
```

---

### Task 5: API-mode override, clear app data, composition and bootstrap wiring

**Files:**
- Create: `lib/debug/api_mode_override.dart`, `lib/debug/clear_app_data.dart`, `lib/debug/debug_providers.dart`, `lib/app/composition/debug_composition.dart`
- Modify: `lib/bootstrap.dart`, `lib/app/composition/product_services.dart`, `integration_test/bedrock_test.dart` (`launch` helper only), `.env.dev`, `.env.staging`, `.env.example`
- Test: `test/debug/api_mode_override_test.dart`, `test/debug/clear_app_data_test.dart`, `test/app/composition/debug_composition_test.dart`

**Interfaces:**
- Consumes: `DebugPrefKeys.apiMode` (Task 1), `RecordingAnalyticsSink`, `PinMismatchLog` (Task 4).
- Produces (`api_mode_override.dart`):
  - `ApiMode? readApiModeOverride(String? stored)` — `'mock'`/`'remote'` → value, anything else `null`.
  - `Map<String, String> apiModeOverrides(ApiMode mode, Map<String, String> fileValues)`.
  - `String? apiModeRefusal(Flavor flavor, Map<String, String> fileValues, ApiMode mode)` — `null` when usable, else a message.
  - `Future<({Env env, String? discarded})> loadEnvForDebugBuild(Flavor flavor, {required SharedPreferences prefs, required Future<Map<String, String>> Function() readFile, required Future<Env> Function(Map<String, String> overrides) load})`.
- Produces (`clear_app_data.dart`): `Future<void> clearAppData({required SessionManager session, required KeyValueStore store, required SecureStorage secureStorage, AppDatabase? database})`.
- Produces (`debug_providers.dart`): `recordingAnalyticsSinkProvider` (`Provider<RecordingAnalyticsSink?>`), `pinMismatchLogProvider` (`Provider<PinMismatchLog?>`), `envFileValuesProvider` (`Provider<Map<String, String>>`, `dotenv.env` copy, `{}` when dotenv is not initialized), `appDatabaseProvider` (`Provider<AppDatabase?>`, `getIt.isRegistered<AppDatabase>() ? getIt() : null` — if an equivalent provider already exists in `lib/app/database` or `lib/core/di`, use it instead and do not add this one).
- Produces (`debug_composition.dart`): `void registerDebugTools(Env env)` — registers `RecordingAnalyticsSink` and `PinMismatchLog` singletons in `getIt` when `debugToolsAvailable && !env.flavor.isProd` and not already registered; no-op otherwise.

- [ ] **Step 1: Write the failing tests**

`test/debug/api_mode_override_test.dart`:

```dart
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/debug/api_mode_override.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _file = {
  'API_MODE': 'mock',
  'API_BASE_URL': 'https://mock.bedrock.invalid',
  'ENABLE_AUTH': 'false',
  'REMOTE_API_BASE_URL': 'https://api.example.com',
};

void main() {
  test('reads only mock and remote', () {
    expect(readApiModeOverride('mock'), ApiMode.mock);
    expect(readApiModeOverride('remote'), ApiMode.remote);
    expect(readApiModeOverride(null), isNull);
    expect(readApiModeOverride('prod'), isNull);
  });

  test('remote points API_BASE_URL at REMOTE_API_BASE_URL', () {
    expect(apiModeOverrides(ApiMode.remote, _file), {
      'API_MODE': 'remote',
      'API_BASE_URL': 'https://api.example.com',
    });
    expect(apiModeOverrides(ApiMode.mock, _file), {'API_MODE': 'mock'});
  });

  test('refuses remote without REMOTE_API_BASE_URL', () {
    expect(
      apiModeRefusal(Flavor.dev, {..._file, 'REMOTE_API_BASE_URL': ' '},
          ApiMode.remote),
      'Set REMOTE_API_BASE_URL in .env.dev.',
    );
  });

  test('refuses what Env refuses, e.g. remote with demo auth on', () {
    expect(
      apiModeRefusal(Flavor.dev, {..._file, 'ENABLE_AUTH': 'true'},
          ApiMode.remote),
      contains('AuthRepository'),
    );
    expect(apiModeRefusal(Flavor.dev, _file, ApiMode.remote), isNull);
    expect(apiModeRefusal(Flavor.dev, _file, ApiMode.mock), isNull);
  });

  group('loadEnvForDebugBuild', () {
    Future<({Env env, String? discarded, List<Map<String, String>> loads})>
    run(Map<String, Object> prefsValues, Map<String, String> file) async {
      SharedPreferences.setMockInitialValues(prefsValues);
      final prefs = await SharedPreferences.getInstance();
      final loads = <Map<String, String>>[];
      final result = await loadEnvForDebugBuild(
        Flavor.dev,
        prefs: prefs,
        readFile: () async => file,
        load: (overrides) async {
          loads.add(overrides);
          return Env.fromMap(Flavor.dev, {...file, ...overrides});
        },
      );
      return (env: result.env, discarded: result.discarded, loads: loads);
    }

    test('no override loads the file values', () async {
      final r = await run({}, _file);
      expect(r.loads, [<String, String>{}]);
      expect(r.discarded, isNull);
      expect(r.env.apiMode, ApiMode.mock);
    });

    test('a valid override is applied', () async {
      final r = await run({DebugPrefKeys.apiMode: 'remote'}, _file);
      expect(r.env.apiMode, ApiMode.remote);
      expect(r.env.apiBaseUrl, 'https://api.example.com');
      expect(r.discarded, isNull);
    });

    test('an override that no longer validates is deleted', () async {
      final r = await run(
        {DebugPrefKeys.apiMode: 'remote'},
        {..._file, 'ENABLE_AUTH': 'true'},
      );
      expect(r.env.apiMode, ApiMode.mock);
      expect(r.discarded, contains('AuthRepository'));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(DebugPrefKeys.apiMode), isNull);
    });
  });
}
```

`test/debug/clear_app_data_test.dart`: build a `SessionManager` over a mocktail `SecureStorage` mock (as `test/support/pump_router.dart` does), `markAuthenticated` it with fake tokens (read `SessionManager.markAuthenticated`'s signature), a `KeyValueStore` with a seeded key, and an in-memory `AppDatabase` if one exists in test support (search `test/` for `NativeDatabase.memory`; otherwise pass `database: null`). Call `clearAppData(...)`. Assert: session `status` is `AuthStatus.signedOut` (or the enum's signed-out value), the seeded prefs key is gone, `verify(() => secureStorage.clear()).called(1)`, and with a database the items table is empty after seeding one row.

`test/app/composition/debug_composition_test.dart`:

```dart
import 'package:flutter_bedrock/app/composition/debug_composition.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/debug/pin_mismatch_log.dart';
import 'package:flutter_bedrock/debug/recording_analytics_sink.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(getIt.reset);

  test('registers the debug services for a dev Env, once', () {
    final env = Env.fromMap(Flavor.dev, const {});
    registerDebugTools(env);
    registerDebugTools(env);
    expect(getIt.isRegistered<RecordingAnalyticsSink>(), isTrue);
    expect(getIt.isRegistered<PinMismatchLog>(), isTrue);
  });

  test('registers nothing for a prod Env', () {
    registerDebugTools(
      Env.fromMap(Flavor.prod, const {'API_BASE_URL': 'https://api.example.com'}),
    );
    expect(getIt.isRegistered<RecordingAnalyticsSink>(), isFalse);
    expect(getIt.isRegistered<PinMismatchLog>(), isFalse);
  });
}
```

Also extend `test/app/composition/product_services_test.dart` with one case: after `registerDebugTools(devEnv)` and `registerProductServices(env: <analytics on, consent default true>, ...)`, logging an event through `getIt<AnalyticsService>()` appears in `getIt<RecordingAnalyticsSink>().events` with scrubbed params (copy that file's existing setup for analytics; use an event with a param the scrubber drops, e.g. an email, and assert it is absent).

- [ ] **Step 2: Run them to verify they fail** — `flutter test --no-pub test/debug/api_mode_override_test.dart test/debug/clear_app_data_test.dart test/app/composition/debug_composition_test.dart test/app/composition/product_services_test.dart` → FAIL.

- [ ] **Step 3: Implement**

`lib/debug/api_mode_override.dart`:

```dart
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The stored override, or `null` for "follow the env file".
ApiMode? readApiModeOverride(String? stored) => switch (stored) {
  'mock' => ApiMode.mock,
  'remote' => ApiMode.remote,
  _ => null,
};

/// The env values [mode] replaces. Remote targets `REMOTE_API_BASE_URL`;
/// mock keeps the file's base URL (the mock adapter answers everything).
Map<String, String> apiModeOverrides(
  ApiMode mode,
  Map<String, String> fileValues,
) => switch (mode) {
  ApiMode.remote => {
    'API_MODE': 'remote',
    'API_BASE_URL': fileValues['REMOTE_API_BASE_URL']?.trim() ?? '',
  },
  ApiMode.mock => {'API_MODE': 'mock'},
};

/// Why [mode] cannot be used with these env values, or `null` if it can.
/// Runs the same validation as startup (`Env.fromMap`).
String? apiModeRefusal(
  Flavor flavor,
  Map<String, String> fileValues,
  ApiMode mode,
) {
  if (mode == ApiMode.remote &&
      (fileValues['REMOTE_API_BASE_URL']?.trim() ?? '').isEmpty) {
    return 'Set REMOTE_API_BASE_URL in ${flavor.envFileName}.';
  }
  try {
    Env.fromMap(flavor, {...fileValues, ...apiModeOverrides(mode, fileValues)});
    return null;
  } on FormatException catch (error) {
    return error.message;
  }
}

/// Loads `Env` for a dev or staging launch with the stored API-mode
/// override. An override that no longer validates (the env file changed) is
/// deleted and the file values load instead, so it can never stop the app
/// starting; [discarded] then says why, for the caller to log once the
/// logger exists.
Future<({Env env, String? discarded})> loadEnvForDebugBuild(
  Flavor flavor, {
  required SharedPreferences prefs,
  required Future<Map<String, String>> Function() readFile,
  required Future<Env> Function(Map<String, String> overrides) load,
}) async {
  final mode = readApiModeOverride(prefs.getString(DebugPrefKeys.apiMode));
  if (mode == null) return (env: await load(const {}), discarded: null);
  final file = await readFile();
  final refusal = apiModeRefusal(flavor, file, mode);
  if (refusal == null) {
    return (env: await load(apiModeOverrides(mode, file)), discarded: null);
  }
  await prefs.remove(DebugPrefKeys.apiMode);
  return (env: await load(const {}), discarded: refusal);
}
```

`lib/debug/clear_app_data.dart`:

```dart
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';

/// Debug action: signs out locally, then wipes the database, secure storage
/// and preferences. The caller tells the user to restart the app.
Future<void> clearAppData({
  required SessionManager session,
  required KeyValueStore store,
  required SecureStorage secureStorage,
  AppDatabase? database,
}) async {
  if (session.isAuthenticated) await session.signOut();
  await database?.wipeUserData();
  await secureStorage.clear();
  await store.clear();
}
```

`lib/debug/debug_providers.dart`:

```dart
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/debug/pin_mismatch_log.dart';
import 'package:flutter_bedrock/debug/recording_analytics_sink.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final recordingAnalyticsSinkProvider = Provider<RecordingAnalyticsSink?>(
  (ref) => getIt.isRegistered<RecordingAnalyticsSink>()
      ? getIt<RecordingAnalyticsSink>()
      : null,
);

final pinMismatchLogProvider = Provider<PinMismatchLog?>(
  (ref) => getIt.isRegistered<PinMismatchLog>() ? getIt<PinMismatchLog>() : null,
);

/// The env file's own values (before overrides). Read by the API-mode
/// switch for `REMOTE_API_BASE_URL` and to validate a switch.
final envFileValuesProvider = Provider<Map<String, String>>(
  (ref) => dotenv.isInitialized ? Map.unmodifiable(dotenv.env) : const {},
);
```

(Plus `appDatabaseProvider` as described in Interfaces, only if no equivalent exists.)

`lib/app/composition/debug_composition.dart`:

```dart
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_bedrock/debug/debug_tools.dart';
import 'package:flutter_bedrock/debug/pin_mismatch_log.dart';
import 'package:flutter_bedrock/debug/recording_analytics_sink.dart';

/// Registers the debug drawer's recorders (docs/debug-drawer.md). Dev and
/// staging only; compiled out of prod. Call before
/// `registerProductServices`, which adds the analytics recorder as a sink.
void registerDebugTools(Env env) {
  if (!debugToolsAvailable || env.flavor.isProd) return;
  if (!getIt.isRegistered<RecordingAnalyticsSink>()) {
    getIt.registerSingleton(RecordingAnalyticsSink());
  }
  if (!getIt.isRegistered<PinMismatchLog>()) {
    getIt.registerSingleton(PinMismatchLog());
  }
}
```

`lib/app/composition/product_services.dart` — in the `sinks:` list, after `if (!env.flavor.isProd) DebugAnalyticsSink(logger),` add:

```dart
            if (debugToolsAvailable &&
                getIt.isRegistered<RecordingAnalyticsSink>())
              getIt<RecordingAnalyticsSink>(),
```

`lib/bootstrap.dart`:
1. Replace `final env = await Env.load(flavor);` with:

```dart
      // Dev/staging: the debug drawer's API-mode override applies here
      // (docs/debug-drawer.md#api-mode). Compiled out of prod.
      String? discardedOverride;
      final Env env;
      if (debugToolsAvailable && !flavor.isProd) {
        final loaded = await loadEnvForDebugBuild(
          flavor,
          prefs: await SharedPreferences.getInstance(),
          readFile: () async {
            await dotenv.load(fileName: flavor.envFileName);
            return Map.of(dotenv.env);
          },
          load: (overrides) => Env.load(flavor, overrides: overrides),
        );
        env = loaded.env;
        discardedOverride = loaded.discarded;
      } else {
        env = await Env.load(flavor);
      }
```

2. In the `onMismatch` callback, after `getIt<AppLogger>().error(...)`:

```dart
          if (debugToolsAvailable && getIt.isRegistered<PinMismatchLog>()) {
            getIt<PinMismatchLog>().record(
              host: mismatch.host,
              receivedPin: mismatch.receivedPin,
            );
          }
```

3. After `final logger = getIt<AppLogger>();`:

```dart
      if (discardedOverride != null) {
        logger.warning(
          'Debug API-mode override discarded; using the env file',
          context: {'reason': discardedOverride},
        );
      }
      if (debugToolsAvailable) registerDebugTools(env);
```

(`registerDebugTools` runs before `registerProductServices`, which follows.) Imports: `package:flutter_bedrock/app/composition/debug_composition.dart`, `package:flutter_bedrock/debug/api_mode_override.dart`, `package:flutter_bedrock/debug/debug_tools.dart`, `package:flutter_bedrock/debug/pin_mismatch_log.dart`, `package:flutter_dotenv/flutter_dotenv.dart`, `package:shared_preferences/shared_preferences.dart`. Update the doc comment's numbered list: add "2b. Dev/staging: apply the debug drawer's API-mode override; register its recorders."

`integration_test/bedrock_test.dart` `launch`: after `await configureDependencies(env, adapter: adapter);` add `registerDebugTools(env);` (import `debug_composition.dart`). Add to the cleared-keys loop `DebugPrefKeys.apiMode` and `DebugPrefKeys.buttonPosition` (import `debug_tools.dart`).

Env files — append to `.env.dev` and `.env.staging` after the `API_BASE_URL=` line, and to `.env.example` next to its `API_BASE_URL` line:

```
# Debug drawer (dev/staging only): the backend its "Remote" API mode uses on
# the next launch (docs/debug-drawer.md#api-mode). Empty disables Remote.
REMOTE_API_BASE_URL=
```

If a test asserts the exact key set of `.env.example` or the env files (search `test/` for `.env.example`), add the key there too.

- [ ] **Step 4: Run the tests to verify they pass**, then `flutter test --no-pub` (full suite), `flutter analyze --fatal-infos --fatal-warnings`, `dart run tool/check_architecture.dart`.

- [ ] **Step 5: Commit**

```bash
git add lib/debug lib/app/composition lib/bootstrap.dart integration_test/bedrock_test.dart .env.dev .env.staging .env.example test
git commit -m "feat: apply a persisted API-mode override and register debug recorders"
```

---

### Task 6: Extract reset-demo and push-location opening

**Files:**
- Create: `lib/demo/reset_demo.dart`
- Modify: `lib/app/app.dart` (use `resetDemo`), `lib/app/router/push_tap_router.dart` (`openLocation`)
- Test: `test/demo/reset_demo_test.dart`, extend `test/app/router/push_tap_router_test.dart` (find the existing file under `test/app/router/`)

**Interfaces:**
- Produces: `void resetDemo(WidgetRef ref)` — no-op without a mock backend.
- Produces: `static void openLocation(GoRouter router, String location)` on `PushTapRouter` (tabs via `go`, other routes `push`), used by `_open`.

- [ ] **Step 1: Write the failing tests**

`test/demo/reset_demo_test.dart`: pump a `ProviderScope` overriding `mockBackendProvider` with a `MockBackend` whose `gateScenario = GateScenario.maintenance` and `remoteConfig['items.create_enabled'] = false` (use `ItemsConfig.createEnabled.name`), `mockDioAdapterProvider` with an adapter whose `scenario = MockScenario.offline`, `remoteConfigProvider` with the `_RecordingRemoteConfig`-style fake from `test/support/remote_config_fakes.dart` (record `refresh(force: true)`), `reachabilityProvider` with `null`, `appGatesEnabledProvider` with `false`; a `Consumer` child exposes its `WidgetRef`. Call `resetDemo(ref)`; assert scenario `normal`, adapter scenario `normal`, remote config back to `MockBackend.defaultRemoteConfig` values, refresh called with `force: true`. Second case: `mockBackendProvider` overridden with `null` → nothing throws and the remote config fake records no refresh.

Push router test: `PushTapRouter.openLocation(router, '/items/1')` from `/items` pushes (the location stack grows, Back returns) and `openLocation(router, '/settings')` (a shell tab) goes — reuse `pumpRouter` and `currentLocation` from `test/support/pump_router.dart`; check route policy in `lib/app/router/route_policy.dart` for which paths are shell tabs and the real item path pattern.

- [ ] **Step 2: Run them to verify they fail.**

- [ ] **Step 3: Implement**

`lib/demo/reset_demo.dart`:

```dart
import 'dart:async';

import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_backend_provider.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/features/app_gate/data/app_gate_providers.dart';
import 'package:flutter_bedrock/features/app_gate/presentation/app_gate_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// "Dev: reset demo": every mock simulation back to normal, then re-check.
/// Used by the blocking gate screens and the debug drawer. No-op without a
/// mock backend.
void resetDemo(WidgetRef ref) {
  final backend = ref.read(mockBackendProvider);
  if (backend == null) return;
  backend
    ..gateScenario = GateScenario.normal
    ..resetRemoteConfig();
  unawaited(ref.read(remoteConfigProvider).refresh(force: true));
  ref.read(mockDioAdapterProvider)?.scenario = MockScenario.normal;
  unawaited(ref.read(reachabilityProvider)?.checkNow());
  if (ref.read(appGatesEnabledProvider)) {
    unawaited(ref.read(appGateProvider.notifier).retry());
  }
}
```

`App.build`: replace the inline `resetDemo` closure with `final resetDemoAction = backend == null ? null : () => resetDemo(ref);` and pass `onResetDemo: resetDemoAction`. (The gate only shows while gates are on, so the added `appGatesEnabledProvider` guard changes nothing there.)

`PushTapRouter`: 

```dart
  /// Opens [location] the way a notification tap does: a shell tab with
  /// `go`, any other route pushed over the current page.
  static void openLocation(GoRouter router, String location) {
    if (policyFor(Uri.parse(location).path)?.shellTab ?? false) {
      router.go(location);
    } else {
      unawaited(router.push<void>(location));
    }
  }

  void _open(String location) => openLocation(_router, location);
```

- [ ] **Step 4: Run the tests**, then `flutter test --no-pub test/features/app_gate test/app` (the gate's reset-demo tests must still pass).

- [ ] **Step 5: Commit**

```bash
git add lib/demo/reset_demo.dart lib/app/app.dart lib/app/router/push_tap_router.dart test
git commit -m "refactor: share reset-demo and push-location opening"
```

---

### Task 7: Environment and Logs panels

**Files:**
- Create: `lib/debug/panels/environment_panel.dart`, `lib/debug/panels/logs_panel.dart`, `lib/debug/panels/debug_section.dart` (shared panel layout pieces)
- Test: `test/debug/panels/environment_panel_test.dart`, `test/debug/panels/logs_panel_test.dart`, `test/debug/support/pump_debug_panel.dart`

**Interfaces:**
- Consumes: `envProvider` (Task 3), `envFileValuesProvider` (Task 5), `DebugPrefKeys.apiMode`, `readApiModeOverride` (Task 5), `keyValueStoreProvider`, `appInfoProvider`, `loggerProvider`.
- Produces: `class DebugSection extends StatelessWidget { DebugSection({required String title, required List<Widget> children}) }` (an `AppCard` with a title and children), `class DebugValueRow extends StatelessWidget { DebugValueRow(String label, String value) }` (an `AppListTile` with `title: label`, `subtitle: value`), `class EnvironmentPanel extends ConsumerWidget`, `class LogsPanel extends ConsumerWidget`.
- Produces (test support): `Future<void> pumpDebugPanel(WidgetTester tester, Widget panel, {List<Override> overrides = const [], ThemeMode themeMode = ThemeMode.light, double textScale = 1})` — wraps in `ProviderScope` + `MaterialApp` with `AppTheme.forBrightness`, the app's localization delegates and a `Navigator` (panels push routes and open dialogs), then `pumpAndSettle`.

- [ ] **Step 1: Write the failing tests**

`test/debug/support/pump_debug_panel.dart` as described (copy the theme/localization setup from `test/support/pump_app.dart`).

`test/debug/panels/environment_panel_test.dart`:

```dart
// imports: flutter_test, riverpod, Env, Flavor, providers.dart, debug_tools,
// debug_providers, environment_panel, key_value_store, shared_preferences,
// app_info, pump_debug_panel.
void main() {
  Future<void> pumpEnv(
    WidgetTester tester, {
    required Map<String, String> values,
    Map<String, Object> prefs = const {},
    double textScale = 1,
    ThemeMode themeMode = ThemeMode.light,
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    final store = await KeyValueStore.create();
    await pumpDebugPanel(
      tester,
      const EnvironmentPanel(),
      textScale: textScale,
      themeMode: themeMode,
      overrides: [
        envProvider.overrideWithValue(Env.fromMap(Flavor.dev, values)),
        envFileValuesProvider.overrideWithValue(values),
        keyValueStoreProvider.overrideWithValue(store),
        // appInfoProvider: override with a known AppInfo (see
        // lib/core/config/app_info.dart for its constructor).
      ],
    );
  }

  testWidgets('shows flavor, mode, URL and every capability', (tester) async {
    await pumpEnv(tester, values: const {'ENABLE_AUTH': 'true'});
    expect(find.text('DEV'), findsOneWidget);
    expect(find.text('mock'), findsWidgets);
    expect(find.text('https://mock.bedrock.invalid'), findsOneWidget);
    for (final flag in [
      'ENABLE_AUTH', 'ENABLE_PUSH', 'ENABLE_BIOMETRICS', 'ENABLE_DATABASE',
      'ENABLE_MEDIA', 'ENABLE_CRASH_REPORTING', 'ENABLE_APP_GATES',
      'ENABLE_REACHABILITY_CHECK', 'ENABLE_ANALYTICS', 'ENABLE_REMOTE_CONFIG',
      'ENABLE_IN_APP_REVIEW', 'ENABLE_PRIVACY_SCREEN', 'ENABLE_CERT_PINNING',
    ]) {
      await tester.scrollUntilVisible(find.text(flag), 200);
      expect(find.text(flag), findsOneWidget);
    }
  });

  testWidgets('never shows env values outside its fixed list', (tester) async {
    await pumpEnv(
      tester,
      values: const {'SOME_API_KEY': 'sk_live_SECRET_VALUE'},
    );
    expect(find.textContaining('SECRET_VALUE'), findsNothing);
    expect(find.textContaining('SOME_API_KEY'), findsNothing);
  });

  testWidgets('a stored override shows the next-launch banner', (tester) async {
    await pumpEnv(
      tester,
      values: const {'REMOTE_API_BASE_URL': 'https://api.example.com'},
      prefs: {DebugPrefKeys.apiMode: 'remote'},
    );
    expect(find.textContaining('Next launch: remote'), findsOneWidget);
  });

  testWidgets('2x text in dark mode does not overflow', (tester) async {
    await pumpEnv(
      tester,
      values: const {},
      textScale: 2,
      themeMode: ThemeMode.dark,
    );
    expect(tester.takeException(), isNull);
  });
}
```

`test/debug/panels/logs_panel_test.dart`: pump `LogsPanel` with `loggerProvider` overridden by an `AppLogger()`; log `logger.info('hello from test')`; tap `find.text('Open logs')`; `pumpAndSettle`; expect `find.byType(TalkerScreen)` findsOneWidget and `find.textContaining('hello from test')` findsWidgets; also expect the panel shows the caveat text containing `query strings`.

- [ ] **Step 2: Run them to verify they fail.**

- [ ] **Step 3: Implement**

`lib/debug/panels/debug_section.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';

/// A titled card of rows in a debug panel.
class DebugSection extends StatelessWidget {
  const DebugSection({required this.title, required this.children, super.key});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: context.appText.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          ...children,
        ],
      ),
    ),
  );
}

/// A label and its value.
class DebugValueRow extends StatelessWidget {
  const DebugValueRow(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => AppListTile(
    title: label,
    subtitle: value,
    contentPadding: EdgeInsets.zero,
  );
}
```

(Use the text-style names that `context.appText` actually has — check `lib/shared/theme`; `titleSmall` is a guess. `dart run tool/check_design_tokens.dart` must pass.)

`lib/debug/panels/environment_panel.dart`:

```dart
/// Environment tab: flavor, API, version, capabilities and non-secret Env
/// values. A fixed list of fields, never a loop over the env file, so a
/// secret added to an env file cannot appear here.
class EnvironmentPanel extends ConsumerWidget {
  const EnvironmentPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = ref.watch(envProvider);
    if (env == null) return const Center(child: Text('Env is not loaded.'));
    final info = ref.watch(appInfoProvider);
    final stored = readApiModeOverride(
      ref.watch(keyValueStoreProvider).getString(DebugPrefKeys.apiMode),
    );
    final c = env.capabilities;
    String onOff(bool value) => value ? 'on' : 'off';
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        if (stored != null)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: AppBanner(
              message: stored == env.apiMode
                  ? 'API mode override active: ${stored.name}.'
                  : 'Next launch: ${stored.name}. Close and reopen the app.',
              actions: const [],
            ),
          ),
        DebugSection(
          title: 'Build',
          children: [
            DebugValueRow('Flavor', env.flavor.label),
            DebugValueRow(
              'Version',
              info.isKnown ? '${info.version} (${info.buildNumber})' : 'unknown',
            ),
          ],
        ),
        DebugSection(
          title: 'API',
          children: [
            DebugValueRow('API_MODE', env.apiMode.name),
            DebugValueRow('API_BASE_URL', env.apiBaseUrl),
            DebugValueRow('HEALTH_CHECK_PATH', env.healthCheckPath),
            DebugValueRow('Connect timeout', '${env.connectTimeout.inMilliseconds} ms'),
            DebugValueRow('Receive timeout', '${env.receiveTimeout.inMilliseconds} ms'),
            DebugValueRow('ENABLE_LOGGING', onOff(env.enableLogging)),
          ],
        ),
        DebugSection(
          title: 'Capabilities',
          children: [
            DebugValueRow('ENABLE_AUTH', onOff(c.auth)),
            DebugValueRow('ENABLE_PUSH', onOff(c.push)),
            DebugValueRow('ENABLE_BIOMETRICS', onOff(c.biometrics)),
            DebugValueRow('ENABLE_DATABASE', onOff(c.database)),
            DebugValueRow('ENABLE_MEDIA', onOff(c.media)),
            DebugValueRow('ENABLE_CRASH_REPORTING', onOff(c.crashReporting)),
            DebugValueRow('ENABLE_APP_GATES', onOff(c.appGates)),
            DebugValueRow('ENABLE_REACHABILITY_CHECK', onOff(c.reachabilityCheck)),
            DebugValueRow('ENABLE_ANALYTICS', onOff(c.analytics)),
            DebugValueRow('ENABLE_REMOTE_CONFIG', onOff(c.remoteConfig)),
            DebugValueRow('ENABLE_IN_APP_REVIEW', onOff(c.inAppReview)),
            DebugValueRow('ENABLE_PRIVACY_SCREEN', onOff(c.privacyScreen)),
            DebugValueRow('ENABLE_CERT_PINNING', onOff(c.certPinning)),
          ],
        ),
        DebugSection(
          title: 'Settings',
          children: [
            DebugValueRow('STORE_URL_ANDROID', env.storeUrlAndroid?.toString() ?? '—'),
            DebugValueRow('STORE_URL_IOS', env.storeUrlIos?.toString() ?? '—'),
            DebugValueRow('ANALYTICS_CONSENT_DEFAULT', onOff(env.analyticsConsentDefault)),
            DebugValueRow(
              'REMOTE_CONFIG_REFRESH_MINUTES',
              '${env.remoteConfigRefreshInterval.inMinutes}',
            ),
            DebugValueRow('REVIEW_MIN_DAYS', '${env.reviewMinDays}'),
            DebugValueRow('REVIEW_MIN_EVENTS', '${env.reviewMinEvents}'),
            DebugValueRow('REVIEW_COOLDOWN_DAYS', '${env.reviewCooldownDays}'),
          ],
        ),
      ],
    );
  }
}
```

(Field names come from `lib/core/config/env.dart` and `app_capabilities.dart`; match them exactly. `AppBanner.actions` is required: pass `const []`, and if `MaterialBanner` asserts a non-empty action list, pass one `AppButton` that does nothing harmful — read `app_banner.dart` first. The flavor label for dev is `DEV`.)

`lib/debug/panels/logs_panel.dart`:

```dart
/// Logs tab: Talker's own screen (app logs, Dio network logs, provider
/// events) on the drawer's Navigator.
class LogsPanel extends ConsumerWidget {
  const LogsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final talker = ref.watch(loggerProvider).talker;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        AppButton(
          label: 'Open logs',
          onPressed: () => Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => TalkerScreen(talker: talker)),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'App log messages are redacted. Network logs show request URLs '
          'as sent, including query strings; request bodies and sensitive '
          'headers are never logged.',
          style: context.appText.bodySmall.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
      ],
    );
  }
}
```

(If `MaterialPageRoute` is disallowed by a check in `lib/`, use the router-independent page route the project uses elsewhere; `TalkerScreen` is imported from `package:talker_flutter/talker_flutter.dart`, `hide LogLevel` if needed.)

- [ ] **Step 4: Run the tests to verify they pass**; run `dart run tool/check_design_tokens.dart`, `dart run tool/check_material_icons.dart`, `flutter test --no-pub test/tool/shared_widget_usage_test.dart`.

- [ ] **Step 5: Commit**

```bash
git add lib/debug/panels test/debug
git commit -m "feat: add the debug drawer's Environment and Logs panels"
```

---

### Task 8: Session panel

**Files:**
- Create: `lib/debug/panels/session_panel.dart`
- Test: `test/debug/panels/session_panel_test.dart`

**Interfaces:**
- Consumes: `tokenExpiry`, `formatDebugTime`, `formatDebugRemaining` (Task 4), `MockBackend.tokenExpiresAt` (Task 3), `DebugSection`, `DebugValueRow`, `pumpDebugPanel` (Task 7), `sessionManagerProvider`, `authEnabledProvider`, `mockBackendProvider`.
- Produces: `class SessionPanel extends ConsumerWidget` with optional `DateTime Function()? now` for tests.

- [ ] **Step 1: Write the failing test** `test/debug/panels/session_panel_test.dart`:

Cases:
1. Auth off (`authEnabledProvider` → false): shows `Authentication is off (ENABLE_AUTH=false).`
2. Signed in with a demo session (use a real `SessionManager` over a mocktail `SecureStorage` and `markAuthenticated` with `token: 'demo.a.<millis>.1'`, `refreshToken: 'demo.r.<millis>.1'`, a `CurrentUser` with id `u-1`, name `Demo User`, email `demo@example.com`; `mockBackendProvider` → `MockBackend(clock: () => issued)`): shows `authenticated`, `u-1`, `Demo User`, `demo@example.com`, `Access token expires` row whose value contains `formatDebugTime(issued.add(backend.accessTokenLifetime))`, and the refresh row likewise.
3. Opaque tokens and no mock backend: both expiry rows read `unknown (opaque token)`.
4. **Secrets:** with tokens `access-SECRET-1234567890` and `refresh-SECRET-0987654321` (opaque), walk the tree:

```dart
void expectNoTokenText(WidgetTester tester, List<String> tokens) {
  final texts = <String>[
    for (final w in tester.widgetList<Text>(find.byType(Text)))
      w.data ?? w.textSpan?.toPlainText() ?? '',
    for (final w in tester.widgetList<EditableText>(find.byType(EditableText)))
      w.controller.text,
  ];
  final semantics = tester.getSemantics(find.byType(SessionPanel));
  void collect(SemanticsNode node) {
    texts
      ..add(node.label)
      ..add(node.value)
      ..add(node.hint);
    node.visitChildren((child) {
      collect(child);
      return true;
    });
  }
  collect(semantics);
  for (final token in tokens) {
    for (var i = 0; i + 8 <= token.length; i++) {
      final piece = token.substring(i, i + 8);
      for (final text in texts) {
        expect(text.contains(piece), isFalse,
            reason: 'token fragment "$piece" in "$text"');
      }
    }
  }
}
```

Put `expectNoTokenText` in `test/debug/support/secrets.dart` (Task 11 reuses it). Also a JWT case: a JWT whose `exp` is known → the row shows the formatted expiry and `expectNoTokenText` passes for the JWT string. Enable semantics with `final handle = tester.ensureSemantics(); addTearDown(handle.dispose);`.

5. 2x text, dark: no exception.

- [ ] **Step 2: Run it to verify it fails.**

- [ ] **Step 3: Implement** `lib/debug/panels/session_panel.dart`:

```dart
/// Session tab: who is signed in and when the tokens expire. Never shows a
/// token: only times derived from it (token_expiry.dart).
class SessionPanel extends ConsumerWidget {
  const SessionPanel({this.now, super.key});

  final DateTime Function()? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(authEnabledProvider)) {
      return const Center(
        child: Text('Authentication is off (ENABLE_AUTH=false).'),
      );
    }
    final session = ref.watch(sessionManagerProvider);
    final backend = ref.watch(mockBackendProvider);
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final current = (now ?? DateTime.now)();
        String expiry(String? token) {
          if (token == null) return '—';
          final at = tokenExpiry(token, mockExpiry: backend?.tokenExpiresAt);
          if (at == null) return 'unknown (opaque token)';
          return '${formatDebugTime(at)} (${formatDebugRemaining(at, current)})';
        }
        final user = session.currentUser;
        return ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            DebugSection(
              title: 'Session',
              children: [
                DebugValueRow('Status', session.status.name),
                DebugValueRow('Generation', '${session.generation}'),
                DebugValueRow(
                  'Last sign-out reason',
                  session.lastSignOutReason?.name ?? '—',
                ),
              ],
            ),
            DebugSection(
              title: 'User',
              children: [
                DebugValueRow('Id', user?.id ?? '—'),
                DebugValueRow('Name', user?.name ?? '—'),
                DebugValueRow('Email', user?.email ?? '—'),
              ],
            ),
            DebugSection(
              title: 'Tokens',
              children: [
                DebugValueRow('Access token expires', expiry(session.sessionToken)),
                DebugValueRow('Refresh token expires', expiry(session.refreshToken)),
              ],
            ),
          ],
        );
      },
    );
  }
}
```

(Match `CurrentUser`'s real field names in `lib/core/session/current_user.dart`; show only id, display name and email-like fields it has.)

- [ ] **Step 4: Run the test to verify it passes.**

- [ ] **Step 5: Commit**

```bash
git add lib/debug/panels/session_panel.dart test/debug
git commit -m "feat: add the debug drawer's Session panel without token values"
```

---

### Task 9: Services panel

**Files:**
- Create: `lib/debug/panels/services_panel.dart`
- Test: `test/debug/panels/services_panel_test.dart`

**Interfaces:**
- Consumes: `appGatesEnabledProvider`, `appGateProvider` (+ `.notifier.lastCheckedAt`), `mockBackendProvider`, `onlineStatusProvider`, `reachabilityProvider` (`.snapshot`), `remoteConfigProvider` (`.isEnabled`, `.values`, `.lastFetchedAt`, `.changes`), `analyticsProvider` (`.isEnabled`, `.consented`), `recordingAnalyticsSinkProvider`, `reviewPrompterProvider` (`.isEnabled`), `keyValueStoreProvider` (`PrefKeys.review*`), `privacyScreenModeProvider`, `envProvider` (`certPins`, `capabilities.certPinning`), `pinMismatchLogProvider`.
- Produces: `class ServicesPanel extends ConsumerWidget`.

- [ ] **Step 1: Write the failing test** `test/debug/panels/services_panel_test.dart`. One `testWidgets` per card plus an "all off" case:

1. All services off (gates off, reachability `null`, remote config `DefaultsRemoteConfig`, analytics disabled service, review disabled, privacy mode off, pinning off): only the `Connectivity` card shows (online status always applies); no `App gate`, `Remote config`, `Analytics`, `Review`, `Certificate pinning` titles. Privacy screen card shows `off`.
2. Gates on with fakes from `test/support/app_gate_fakes.dart` and a maintenance policy: card shows `maintenance` (the `GateState` name/label) and `Last checked` with the clock's time.
3. Reachability: a `ReachabilityConnectivityService` with a probe returning false (as in Task 3's test): card shows `Reachable` `no`, `Backoff step` `1`.
4. Remote config: a `CachedRemoteConfig` after a fetch of `{'items.create_enabled': false}` (or the fake from `test/support/remote_config_fakes.dart` extended with `values`): the key and `false` appear.
5. Analytics: a `RecordingAnalyticsSink` with two events (`item_created` `{source: list}`, `screen_view`) overriding `recordingAnalyticsSinkProvider`, analytics enabled and consented: `item_created` appears above `screen_view`, `source: list` appears.
6. Review: store seeded with `reviewFirstSeen`, `reviewSignificantEvents` = 2: values shown.
7. Pinning: `Env.fromMap(Flavor.dev, {'ENABLE_CERT_PINNING': 'true', 'CERT_PINS': 'api.example.com:<pin1>,<pin2>', 'API_MODE': 'mock'})` (two valid 32-byte base64 pins; reuse those in `test/core/security/pinning/` tests) and a `PinMismatchLog` with one entry: card shows `api.example.com`, `2 pins`, the mismatch host; the pins themselves do **not** appear.
8. 2x text dark with everything on: no exception.

- [ ] **Step 2: Run it to verify it fails.**

- [ ] **Step 3: Implement** `lib/debug/panels/services_panel.dart`: a `ListView` of private card widgets, each a `ConsumerWidget` returning `SizedBox.shrink()` when its service is off, built from `DebugSection` / `DebugValueRow`:

```dart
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
```

Card rules:
- `_GateCard`: `if (!ref.watch(appGatesEnabledProvider)) return const SizedBox.shrink();` watch `appGateProvider`; rows `Gate` (`status.gate` described by its type/name), `Checking` yes/no, `Last checked` `formatDebugTime(ref.read(appGateProvider.notifier).lastCheckedAt)`, and in mock mode `Mock scenario` `backend.gateScenario.name`.
- `_ConnectivityCard`: rows `Online` from `ref.watch(onlineStatusProvider).value` (`yes`/`no`/`checking`); if `ref.watch(reachabilityProvider)` is non-null, its `snapshot`: `Interface up`, `Reachable`, `Last probe`, `Backoff step`. Rebuilds when `onlineStatusProvider` emits; also add a `Refresh` `AppButton` (`variant: AppButtonVariant.outlined`) that calls `checkNow()` then `setState`-equivalent (make the card a `ConsumerStatefulWidget`).
- `_RemoteConfigCard`: hidden unless `config.isEnabled`; a `StreamBuilder` on `config.changes` so it rebuilds; `Last fetched` plus one `DebugValueRow(key, '$value')` per entry of `config.values` sorted by key; `No values` when empty.
- `_AnalyticsCard`: hidden unless `analytics.isEnabled`; `Consent` on/off; if the recorder is non-null, a `ListenableBuilder` over it: one `DebugValueRow(event.name, '${formatDebugTime(event.at)}  ${params as "k: v" joined by ", "}')` per event; `No events yet` when empty.
- `_ReviewCard`: hidden unless `reviewPrompterProvider` `isEnabled`; rows `First seen`, `Significant events`, `Last requested` from `keyValueStoreProvider` (`PrefKeys.reviewFirstSeen`, `reviewSignificantEvents` via `getInt`, `reviewLastRequested`). `Eligible now`: build `ReviewPolicy(minDaysInstalled: env.reviewMinDays, minSignificantEvents: env.reviewMinEvents, cooldownDays: env.reviewCooldownDays)` and the `ReviewState` from the same three prefs the way `PolicyReviewPrompter` does (read `lib/core/review/review_prompter.dart` and `review_policy.dart`), then `policy.isEligible(state, DateTime.now())` → `yes`/`no`. Do not change core for this.
- `_PrivacyCard`: always shown; `Mode` = `ref.watch(privacyScreenModeProvider).name`.
- `_PinningCard`: hidden unless `env.capabilities.certPinning`; `Status` `enforced` / `expired (not enforced)` (compare `certPins.expiresOn` with today) / `off`; one row per host `host` → `N pins` (read `PinSet`'s public API in `lib/core/security/pinning/pin_set.dart`); `Expires` `formatDebugTime`-style date or `never`; then a `ListenableBuilder` over `pinMismatchLogProvider`'s log listing `formatDebugTime(at)`, `host`, `received ${receivedPin}`.

- [ ] **Step 4: Run the test to verify it passes**; design-token, icon and shared-widget checks.

- [ ] **Step 5: Commit**

```bash
git add lib/debug/panels/services_panel.dart test/debug
git commit -m "feat: add the debug drawer's Services panel"
```

---

### Task 10: Actions panel; Settings becomes product-only

**Files:**
- Create: `lib/debug/panels/actions_panel.dart`
- Modify: `lib/app/screens/settings_screen.dart` (remove the Dev controls and `_GateSimulator`, `_ReachabilitySimulator`, `_RemoteConfigSimulator`; drop now-unused imports)
- Modify: `lib/l10n/app_en.arb`, `lib/l10n/app_ms.arb`, `lib/l10n/app_zh.arb` (delete `settingsDevExpireAccess`, `settingsDevExpireSession`, `settingsDevGate`, `settingsDevGateNormal`, `settingsDevGateUpdateAvailable`, `settingsDevGateForceUpdate`, `settingsDevGateMaintenance`, `settingsDevUnreachable`, `settingsDevRemoteConfig`, and their `@` metadata entries), regenerate `lib/l10n/generated/`
- Modify: `test/app/screens/settings_screen_test.dart` (delete the moved Dev-control cases; add one asserting no text starting with `Dev:` is on the Settings screen in mock mode with gates, reachability and remote config on)
- Modify: `CLAUDE.md`, `docs/rules/localization.md` (English-only exemption)
- Test: `test/debug/panels/actions_panel_test.dart`

**Interfaces:**
- Consumes: `resetDemo` (Task 6), `PushTapRouter.openLocation` (Task 6), `pushTapLocation`, `goRouterProvider`, `apiModeRefusal`, `apiModeOverrides`, `readApiModeOverride`, `DebugPrefKeys` (Tasks 1, 5), `clearAppData` (Task 5), `envFileValuesProvider`, `envProvider`, mock providers, `sessionManagerProvider`, `authStatusProvider`, `secureStorageProvider`, the database provider from Task 5, `showAppConfirmDialog`.
- Produces: `class ActionsPanel extends ConsumerStatefulWidget { const ActionsPanel({VoidCallback? onClose, VoidCallback? onHideButton}) }`. `onClose` closes the drawer (used after a test notification tap); `onHideButton` hides the bug button until restart.

- [ ] **Step 1: Write the failing test** `test/debug/panels/actions_panel_test.dart` — move the behaviour assertions from the deleted Settings tests here, with the drawer's labels:

| Label (English literal) | Shown when | Effect asserted |
| --- | --- | --- |
| `Expire access token` | mock backend and signed in | `backend.expireAccessTokens` effect: next authed request refreshes (copy the Settings test's assertion) |
| `Expire whole session` | mock backend and signed in | as the Settings test asserted |
| `Simulate app gate` (dropdown: `Normal`, `Update available`, `Force update`, `Maintenance`) | mock backend and gates on | `backend.gateScenario` changes and the gate controller retries |
| `Simulate unreachable backend` (switch) | mock adapter and reachability on | adapter scenario `offline`, `checkNow` called |
| `Remote config hides New item` (switch) | mock backend and remote config on | `backend.remoteConfig[ItemsConfig.createEnabled.name] == false`, refresh forced |
| `Reset demo` | mock backend | `resetDemo` effects |
| `Open` (with a text field labelled `Deep link`) | always | `/items/1` → router location; an invalid link (`https://evil.example/x`) shows `Refused: not an app link` and does not navigate; `onClose` called on success |
| `API mode` (`Mock` / `Remote`) | always | see below |
| `Reset review state` | review on | `PrefKeys.review*` removed |
| `Clear app data` | always | confirm dialog; Cancel changes nothing; Confirm calls `clearAppData` (prefs key gone) and shows `Close and reopen the app.` |
| `Hide bug button until restart` | always | `onHideButton` called |

API mode cases:
- `REMOTE_API_BASE_URL` empty → the `Remote` choice shows the refusal `Set REMOTE_API_BASE_URL in .env.dev.` and nothing is stored.
- `ENABLE_AUTH=true` with a URL → shows the `AuthRepository` refusal.
- Valid remote (`ENABLE_AUTH=false`, URL set, current mock) → confirm dialog text contains `signs you out and clears cached data`; Confirm → prefs `DebugPrefKeys.apiMode == 'remote'` and the panel shows `Close and reopen the app to use remote.`; Cancel → nothing stored.
- Stored `remote`, file mode `mock`, choose `Mock` → confirm → key removed (switching back to the file's mode clears it).
- Choosing the mode the next launch already uses does nothing (no dialog).

Use `pumpDebugPanel` with a `GoRouter`-backed host where the deep-link case needs one: pump via `pumpRouter(tester, '/home', overrides: [...])` from `test/support/pump_router.dart` and push the `ActionsPanel` in a route, or build a small `MaterialApp.router` around a `GoRouter` with the app's real routes (`goRouterProvider`) — whichever `pump_router.dart` makes simpler; `goRouterProvider` must be the router the panel uses.

- [ ] **Step 2: Run it to verify it fails.**

- [ ] **Step 3: Implement**

`lib/debug/panels/actions_panel.dart` — a `ConsumerStatefulWidget`; `ListView` of `DebugSection`s:

- **Mock backend** section (hidden without `mockBackendProvider`): the moved controls, rebuilt from the deleted Settings widgets with English labels: `AppButton(variant: AppButtonVariant.outlined)` for the two expire actions (only while `authStatusProvider` is authenticated and auth is on); `AppDropdownField<GateScenario>` labelled `Simulate app gate` (only while `appGatesEnabledProvider`; watch `appGateProvider.select((s) => s.gate)` as `_GateSimulator` did, set `backend.gateScenario`, `retry()`); `AppSwitch` `Simulate unreachable backend` (only with adapter and reachability; set scenario, `checkNow()`); `AppSwitch` `Remote config hides New item` (only while remote config is enabled; set `backend.remoteConfig[...]`, `refresh(force: true)`); `AppButton` `Reset demo` → `resetDemo(ref)` then `setState`.
- **Notifications** section: `AppTextField(label: 'Deep link', hint: '/items/1', controller: ...)` and `AppButton(label: 'Open')`: `final location = pushTapLocation({'deepLink': text.trim()});` null → show `Refused: not an app link` (an inline `Text` with `context.appColors` error colour); else `widget.onClose?.call(); PushTapRouter.openLocation(ref.read(goRouterProvider), location);`. A helper text: `Opens the link the way a notification tap does (works with push off).`
- **API mode** section: an `AppSegmentedButton` or `AppDropdownField<ApiMode>` (pick whichever shared control reads better; check their APIs) with `Mock` / `Remote`, its value = the stored override or `env.apiMode`. On change to `mode`:
  ```dart
  final env = ref.read(envProvider)!;
  final file = ref.read(envFileValuesProvider);
  final store = ref.read(keyValueStoreProvider);
  final next = readApiModeOverride(store.getString(DebugPrefKeys.apiMode)) ?? env.apiMode;
  if (mode == next) return;
  final refusal = apiModeRefusal(env.flavor, file, mode);
  if (refusal != null) { setState(() => _apiModeMessage = refusal); return; }
  final fileMode = readApiModeOverride(file['API_MODE']) ??
      (env.flavor.isProd ? ApiMode.remote : ApiMode.mock);
  final confirmed = await showAppConfirmDialog(
    context,
    title: 'Switch to ${mode.name}?',
    message: 'Switching signs you out and clears cached data. Close and '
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
  setState(() => _apiModeMessage = 'Close and reopen the app to use ${mode.name}.');
  ```
  When `REMOTE_API_BASE_URL` is empty, also show the helper text `Remote needs REMOTE_API_BASE_URL in <envFileName>.` under the control.
- **Data** section: `Reset review state` (only while review is enabled) removes the three `PrefKeys.review*` keys; `Clear app data` → `showAppConfirmDialog(title: 'Clear app data?', message: 'Signs out and deletes preferences, secure storage and the local database.', confirmLabel: 'Clear', destructive: true)` → `_clear()` → message `Close and reopen the app.`
- **Drawer** section: `Hide bug button until restart` → `widget.onHideButton?.call()`.

`_clear()`:

```dart
  Future<void> _clear() => clearAppData(
    session: ref.read(sessionManagerProvider),
    store: ref.read(keyValueStoreProvider),
    secureStorage: ref.read(secureStorageProvider),
    database: ref.read(appDatabaseProvider),
  );
```

Settings: delete the five Dev blocks and the three private simulator classes; remove imports that become unused (`mock_backend.dart`, `mock_dio_adapter.dart`, `items_config.dart`, `app_gate_controller.dart`, `app_switch.dart` only if no longer used, etc. — let the analyzer tell you). Keep the consent switch, rate-app tile, sign-in/out button and version line.

ARBs: delete the nine keys (and `@key` entries) from all three files; run `flutter gen-l10n`; then `git diff --stat lib/l10n/generated` — if files changed only in line endings (Windows), `git checkout -- lib/l10n/generated` and rerun to keep LF. Search for leftover references: `grep -rn "settingsDev" lib test integration_test` → none.

`CLAUDE.md` localization line becomes:

```
- Localize user-facing strings in all shipped ARBs and run flutter gen-l10n. Exception: the dev/staging debug drawer in lib/debug/ is English-only (it never ships in prod).
```

`docs/rules/localization.md`: add a short section "The debug drawer is English-only" stating the exception and its reason (dev/staging only, compiled out of prod, like the component catalog's English story labels), in the file's existing format; no `Enforced by` line (convention). Run `flutter test --no-pub test/tool/docs_rulebook_test.dart`.

Goldens: the Settings screen goldens in `test/goldens/screens/` are rendered without a mock backend in the harness, so they likely do not change. If the Linux golden job fails on Settings in CI, regenerate with the `update-goldens` workflow (controller's job, not this task's).

- [ ] **Step 4: Run** `flutter test --no-pub test/debug test/app/screens test/features/app_gate`, `flutter gen-l10n` drift check (`git status` clean after regenerating), the full suite.

- [ ] **Step 5: Commit**

```bash
git add lib/debug/panels/actions_panel.dart lib/app/screens/settings_screen.dart lib/l10n CLAUDE.md docs/rules/localization.md test
git commit -m "feat: move the dev controls from Settings to the debug drawer's Actions panel"
```

---

### Task 11: Drawer, host, bug button and App wiring

**Files:**
- Create: `lib/debug/debug_drawer.dart`, `lib/debug/debug_drawer_host.dart`
- Modify: `lib/shared/widgets/app_icon/app_icons.dart` (add `debug`), `lib/app/app.dart`
- Test: `test/debug/debug_drawer_host_test.dart`, `test/debug/debug_drawer_secrets_test.dart`, `test/app/debug_drawer_wiring_test.dart`

**Interfaces:**
- Consumes: all panels (Tasks 7-10), `debugToolsAvailable`, `debugToolsMarker`, `DebugPrefKeys.buttonPosition`, `envProvider`, `keyValueStoreProvider`, `goRouterProvider`.
- Produces: `class DebugDrawer extends StatelessWidget { const DebugDrawer({required VoidCallback onClose, required VoidCallback onHideButton}) }`; `class DebugDrawerHost extends ConsumerStatefulWidget { const DebugDrawerHost({required Widget child, required BackButtonDispatcher backButtonDispatcher}) }`; `const Key debugDrawerButtonKey = ValueKey('debug-drawer-button');`; `AppIcons.debug`.

- [ ] **Step 1: Write the failing tests**

`test/debug/debug_drawer_host_test.dart` (pump `DebugDrawerHost` inside a `MaterialApp.router` whose builder wraps the router child, mirroring `App`; overrides for `keyValueStoreProvider` and every provider the panels read — make a `debugDrawerTestOverrides()` helper in `test/debug/support/` that sets services off by default):
1. The button (`find.byKey(debugDrawerButtonKey)`) shows; tapping it shows the `Environment`, `Logs`, `Session`, `Services`, `Actions` tabs; the close action hides them.
2. Drag the button to the right side and release: it settles against the end edge inside the safe area (`tester.getTopRight(button).dx` ≤ screen width minus padding), and `store.getString(DebugPrefKeys.buttonPosition)` starts with `end:`. Re-pump a new host with that stored value: the button starts on the end edge.
3. Default position is the start edge (left in LTR), so it does not cover the app's own bottom-end FAB.
4. Android back: open the drawer, open the Logs screen; `await tester.binding.handlePopRoute()` pops the Logs screen first, a second one closes the drawer, a third reaches the router (current location pops or the app's existing back behaviour runs — assert the drawer is closed and the router got it, e.g. a pushed route behind it popped).
5. Over a gate: wrap the router child in an `AppGate` showing maintenance (reuse `test/support/app_gate_fakes.dart`; or simpler, a full-screen opaque widget standing in for it): the button is hit-testable and opens the drawer.
6. `Hide bug button until restart` in Actions: the drawer closes and the button is gone.
7. Marker: `find.bySemanticsIdentifier(debugToolsMarker)` (or `find.byWidgetPredicate((w) => w is Semantics && w.properties.identifier == debugToolsMarker)`) findsOneWidget.
8. 2x text, dark mode, every tab visited: no exception.

`test/debug/debug_drawer_secrets_test.dart`: open the drawer with a signed-in session holding opaque tokens `access-SECRET-1234567890` / `refresh-SECRET-0987654321`, visit all five tabs (tap each tab label, `pumpAndSettle`), and on each run `expectNoTokenText` from `test/debug/support/secrets.dart` against the whole tree. Then the same with a real-shaped JWT.

`test/app/debug_drawer_wiring_test.dart`:

```dart
testWidgets('a prod Env never mounts the debug drawer', (tester) async {
  await pumpRouter(
    tester,
    '/home',
    overrides: [
      envProvider.overrideWithValue(
        Env.fromMap(Flavor.prod, const {'API_BASE_URL': 'https://api.example.com'}),
      ),
    ],
  );
  expect(find.byType(DebugDrawerHost), findsNothing);
  expect(find.byKey(debugDrawerButtonKey), findsNothing);
});

testWidgets('no loaded Env mounts nothing', (tester) async {
  await pumpRouter(tester, '/home', overrides: [envProvider.overrideWithValue(null)]);
  expect(find.byType(DebugDrawerHost), findsNothing);
});

testWidgets('a dev Env mounts the host above the app gate', (tester) async {
  await pumpRouter(
    tester,
    '/home',
    overrides: [envProvider.overrideWithValue(Env.fromMap(Flavor.dev, const {}))],
  );
  expect(find.byType(DebugDrawerHost), findsOneWidget);
  expect(
    find.descendant(of: find.byType(DebugDrawerHost), matching: find.byType(AppGate)),
    findsOneWidget,
  );
});
```

(If `pumpRouter`'s App needs more overrides for the host's panels, they are only read when the drawer opens; the button alone reads `keyValueStoreProvider`, which `pumpRouter` overrides.)

- [ ] **Step 2: Run them to verify they fail.**

- [ ] **Step 3: Implement**

`AppIcons`: in the "Core actions" section (or "Status & feedback", whichever the file's grouping fits), add:

```dart
  /// Developer tools (the dev/staging debug drawer).
  static const AppIconData debug = AppGlyphData(HugeIcons.strokeRoundedBug01);
```

`lib/debug/debug_drawer.dart`:

```dart
/// The drawer: one tab per panel (docs/debug-drawer.md).
class DebugDrawer extends StatelessWidget {
  const DebugDrawer({required this.onClose, required this.onHideButton, super.key});

  final VoidCallback onClose;
  final VoidCallback onHideButton;

  @override
  Widget build(BuildContext context) => AppScaffold(
    title: 'Debug tools',
    padding: EdgeInsets.zero,
    showOfflineBanner: false,
    onBack: onClose,
    actions: [
      AppIconButton(icon: AppIcons.close, tooltip: 'Close', onPressed: onClose),
    ],
    body: AppTabs(
      isScrollable: true,
      tabs: [
        const AppTab(label: 'Environment', child: EnvironmentPanel()),
        const AppTab(label: 'Logs', child: LogsPanel()),
        const AppTab(label: 'Session', child: SessionPanel()),
        const AppTab(label: 'Services', child: ServicesPanel()),
        AppTab(
          label: 'Actions',
          child: ActionsPanel(onClose: onClose, onHideButton: onHideButton),
        ),
      ],
    ),
  );
}
```

(Check `AppScaffold`'s `onBack` semantics and `AppIconButton`'s constructor; `AppIcons.close` exists if `grep -n "close" lib/shared/widgets/app_icon/app_icons.dart` finds it — otherwise use the existing close-concept name.)

`lib/debug/debug_drawer_host.dart` — the structure that matters:

```dart
const Key debugDrawerButtonKey = ValueKey('debug-drawer-button');

/// Dev/staging only: the bug button on top of every screen (gate screens
/// included) and the drawer it opens. `App` mounts it behind the const
/// `debugToolsAvailable` and only for a non-prod Env.
///
/// It sits above the router's Navigator, so it brings its own Overlay (the
/// button's tooltip and the drawer's routes need one) and its own Navigator
/// (the Logs screen and dialogs open there; the app's router is untouched).
/// While open it takes Android back first through a child of the router's
/// back dispatcher, like AppGate.
class DebugDrawerHost extends ConsumerStatefulWidget {
  const DebugDrawerHost({
    required this.child,
    required this.backButtonDispatcher,
    super.key,
  });

  final Widget child;
  final BackButtonDispatcher backButtonDispatcher;

  @override
  ConsumerState<DebugDrawerHost> createState() => _DebugDrawerHostState();
}

class _DebugDrawerHostState extends ConsumerState<DebugDrawerHost> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  late final OverlayEntry _layer = OverlayEntry(builder: _buildLayer);
  ChildBackButtonDispatcher? _back;
  bool _open = false;
  bool _hidden = false;
  // Resting place: side and the button's centre as a fraction of height.
  bool _end = false;
  double _fraction = 0.7;
  Offset? _drag; // the button's top-left while dragging

  @override
  void initState() {
    super.initState();
    final stored = ref.read(keyValueStoreProvider).getString(DebugPrefKeys.buttonPosition);
    final parts = stored?.split(':');
    if (parts != null && parts.length == 2) {
      _end = parts[0] == 'end';
      _fraction = (double.tryParse(parts[1]) ?? _fraction).clamp(0.0, 1.0);
    }
  }

  void _setOpen(bool open) {
    if (open == _open) return;
    setState(() => _open = open);
    if (open) {
      _back = widget.backButtonDispatcher.createChildBackButtonDispatcher()
        ..addCallback(_onBack)
        ..takePriority();
    } else {
      final back = _back;
      if (back != null) {
        back.removeCallback(_onBack);
        widget.backButtonDispatcher.forget(back);
      }
      _back = null;
    }
    _layer.markNeedsBuild();
  }

  Future<bool> _onBack() async {
    final navigator = _navigatorKey.currentState;
    if (navigator != null && await navigator.maybePop()) return true;
    _setOpen(false);
    return true;
  }

  void _hide() {
    _setOpen(false);
    setState(() => _hidden = true);
    _layer.markNeedsBuild();
  }

  @override
  void didUpdateWidget(DebugDrawerHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    _layer.markNeedsBuild();
  }

  @override
  void dispose() {
    if (_back != null) widget.backButtonDispatcher.forget(_back!);
    _layer
      ..remove()
      ..dispose();
    super.dispose();
  }
  // ...
}
```

`build` returns:

```dart
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: Semantics(
            identifier: debugToolsMarker,
            container: false,
            child: Overlay(initialEntries: [_layer]),
          ),
        ),
      ],
    );
```

Careful: `Overlay(initialEntries:)` only reads entries once; since `_layer` is created once and `markNeedsBuild` refreshes it, this is correct. Do not create the `OverlayEntry` inside `build`. Hit testing: the layer is a `Stack` that is empty except for the button (and the drawer while open), so taps elsewhere reach `widget.child` — test 1/5 cover this.

`_buildLayer(BuildContext context)`:

```dart
  Widget _buildLayer(BuildContext context) {
    final media = MediaQuery.of(context);
    return Stack(
      children: [
        if (_open)
          Positioned.fill(
            child: HeroControllerScope.none(
              child: Navigator(
                key: _navigatorKey,
                onGenerateRoute: (_) => PageRouteBuilder<void>(
                  pageBuilder: (_, __, ___) => DebugDrawer(
                    onClose: () => _setOpen(false),
                    onHideButton: _hide,
                  ),
                ),
              ),
            ),
          ),
        if (!_open && !_hidden) _button(media),
      ],
    );
  }
```

`_button(media)`: size `AppSpacing`-based (the FAB's default 56 logical px is fine — read the size from `FloatingActionButtonThemeData` defaults: use a constant `const _buttonSize = 56.0;` in the file with a comment, or a design token if `check_design_tokens` rejects a raw number). Compute the safe rect: `left = media.padding.left + AppSpacing.sm`, `right = media.size.width - media.padding.right - AppSpacing.sm - _buttonSize`, `top = media.padding.top + AppSpacing.sm`, `bottom = media.size.height - media.padding.bottom - AppSpacing.sm - _buttonSize`. Resting top-left = `Offset(_end ? right : left, top + (bottom - top) * _fraction)`; while dragging use `_drag`. Return:

```dart
    Positioned(
      left: position.dx,
      top: position.dy,
      child: GestureDetector(
        onPanStart: (_) => _drag = position,
        onPanUpdate: (d) {
          _drag = _drag! + d.delta;
          _layer.markNeedsBuild();
        },
        onPanEnd: (_) {
          final at = _drag!;
          _drag = null;
          _end = at.dx + _buttonSize / 2 > media.size.width / 2;
          _fraction = ((at.dy - top) / (bottom - top)).clamp(0.0, 1.0);
          unawaited(ref.read(keyValueStoreProvider).setString(
            DebugPrefKeys.buttonPosition,
            '${_end ? 'end' : 'start'}:${_fraction.toStringAsFixed(3)}',
          ));
          _layer.markNeedsBuild();
        },
        child: AppFloatingActionButton(
          key: debugDrawerButtonKey,
          tooltip: 'Debug tools',
          onPressed: () => _setOpen(true),
          child: const AppIcon(AppIcons.debug),
        ),
      ),
    );
```

Snap uses `AppDuration`/`AppMotion` only if you animate; a plain jump to the edge is acceptable and respects reduced motion by construction. The layer depends on `MediaQuery`: because `OverlayEntry` builders do not rebuild on inherited changes of the host's context automatically, read `MediaQuery.of(context)` with the entry's own `context` (as above), which does rebuild.

`lib/app/app.dart` builder — wrap `OnlineStatusScope`'s `Consumer` (the child of `PrivacyOverlay`):

```dart
          child: PrivacyOverlay(
            mode: ref.read(privacyScreenModeProvider),
            child: _withDebugTools(
              Consumer(
                builder: (context, ref, child) => OnlineStatusScope(...),
                child: AppGate(...),
              ),
              router,
            ),
          ),
```

with, in `_AppState`:

```dart
  /// Dev/staging only (docs/debug-drawer.md). `debugToolsAvailable` is a
  /// compile-time constant, so prod builds contain no drawer at all; the
  /// Env check is the runtime second guard.
  Widget _withDebugTools(Widget child, GoRouter router) {
    final env = ref.watch(envProvider);
    if (debugToolsAvailable && env != null && !env.flavor.isProd) {
      return DebugDrawerHost(
        backButtonDispatcher: router.backButtonDispatcher,
        child: child,
      );
    }
    return child;
  }
```

Imports in `app.dart`: `package:flutter_bedrock/debug/debug_drawer_host.dart`, `package:flutter_bedrock/debug/debug_tools.dart`, `package:go_router/go_router.dart` (for `GoRouter`, if not already).

Note on the back dispatcher: `AppGate` already takes priority on the same `router.backButtonDispatcher` during its first frame. The drawer takes priority only when opened (after that), so it wins while open, and `forget` returns priority to `AppGate`. Verify with test 4; if `ChildBackButtonDispatcher.takePriority` ordering behaves differently, read `RootBackButtonDispatcher`/`ChildBackButtonDispatcher` in the Flutter SDK (`packages/flutter/lib/src/widgets/router.dart`) and adjust — the test is the contract.

- [ ] **Step 4: Run** the three new test files, then `flutter test --no-pub` (full), `flutter analyze --fatal-infos --fatal-warnings`, `dart run tool/check_architecture.dart`, `dart run tool/check_design_tokens.dart`, `dart run tool/check_material_icons.dart`, and the catalog guards (`flutter test --no-pub test/catalog`: `AppIcons.debug` needs no story; `lib/debug` adds no shared widget).

- [ ] **Step 5: Commit**

```bash
git add lib/debug lib/app/app.dart lib/shared/widgets/app_icon/app_icons.dart test
git commit -m "feat: add the dev and staging debug drawer behind a floating bug button"
```

---

### Task 12: Emulator flows

**Files:**
- Modify: `integration_test/bedrock_test.dart`

**Interfaces:**
- Consumes: `debugDrawerButtonKey` (Task 11), drawer labels from Tasks 10-11 (`Actions`, `Simulate app gate`, `Simulate unreachable backend`, `Remote config hides New item`, `Environment`, `Deep link`, `Open`).

- [ ] **Step 1: Rewrite the three flows** that open Settings for Dev controls (around lines 334-420: app gates, offline banner, remote config). Add helpers next to `tap`:

```dart
  Future<void> openDebugAction(WidgetTester tester) async {
    await tap(tester, find.byKey(debugDrawerButtonKey));
    await tap(tester, find.text('Actions'));
  }

  Future<void> closeDebugDrawer(WidgetTester tester) async {
    await tap(tester, find.byTooltip('Close'));
  }
```

Replace `await tap(tester, find.text('Settings'));` + Dev control use with `openDebugAction` + the drawer label (`'Simulate app gate'`, `switchLabelled('Simulate unreachable backend')`, `switchLabelled('Remote config hides New item')`), then `closeDebugDrawer` before asserting on the app screen. The app-gates flow's `expect(find.text('Dev: simulate app gate'), findsWidgets)` becomes an assertion that the drawer's `Simulate app gate` dropdown is back to `Normal` after "Dev: reset demo" on the gate screen (open the drawer to check, then close it).

- [ ] **Step 2: Add the flow** `testWidgets('debug drawer: environment and a test notification tap', ...)`: `launch(tester)`; tap the bug button; expect `find.text('DEV')` and `find.text('mock')`; `tap(find.text('Actions'))`; `enterText` `/items/1` into the `Deep link` field (find the `EditableText` under `find.widgetWithText(AppTextField, 'Deep link')`); tap `Open`; `pumpAndSettle`; expect the item detail for id 1 (`Desk lamp`, the mock backend's first item) and the drawer closed (`find.text('Debug tools')` findsNothing).

- [ ] **Step 3: Analyze and format** — the controller runs the emulator (`flutter test integration_test/bedrock_test.dart --flavor dev -d emulator-5554`, after `adb shell input keyevent KEYCODE_WAKEUP` and `adb shell wm dismiss-keyguard`); expected 9/9.

- [ ] **Step 4: Commit**

```bash
git add integration_test/bedrock_test.dart
git commit -m "test: drive the dev controls through the debug drawer on the emulator"
```

---

### Task 13: CI exclusion steps, docs, changelog, roadmap

**Files:**
- Modify: `.github/workflows/ci.yml`
- Create: `docs/debug-drawer.md`
- Modify: `docs/README.md`, `README.md`, `docs/testing.md`, `docs/ci-cd.md`, `docs/architecture.md`, `docs/api-and-mocks.md`, `docs/product-services.md`, `docs/security.md`, `CHANGELOG.md`, `docs/superpowers/2026-12-07-production-readiness-roadmap.md`

- [ ] **Step 1: CI** — in the `android` job, after "Build staging release APK" (PR only):

```yaml
      # Debug drawer exclusion (docs/debug-drawer.md#production-exclusion):
      # the staging APK must contain the drawer's marker (proves the check
      # can see it) and a prod build must not. arm64 only: one ABI is enough
      # to prove the code was compiled out.
      - name: Build prod release APK (arm64, exclusion check)
        if: github.event_name == 'pull_request'
        run: flutter build apk --release --flavor prod --target-platform android-arm64

      - name: Check the debug drawer is excluded from prod
        if: github.event_name == 'pull_request'
        run: |
          dart run tool/check_debug_exclusion.dart build/app/outputs/flutter-apk/app-staging-release.apk --expect present
          dart run tool/check_debug_exclusion.dart build/app/outputs/flutter-apk/app-prod-release.apk --expect absent
```

The prod arm64 build overwrites nothing the PR uploads (`app-prod-release.apk` is not uploaded on PRs). After "Build prod release AAB + APK" (push), add:

```yaml
      - name: Check the debug drawer is excluded from prod
        if: github.event_name != 'pull_request'
        run: dart run tool/check_debug_exclusion.dart build/app/outputs/flutter-apk/app-prod-release.apk --expect absent
```

In the `ios` job after "Build (unsigned)":

```yaml
      - name: Check the debug drawer is excluded from prod
        run: |
          app="$(find build/ios -path '*Runner.app/Frameworks/App.framework/App' -type f | head -n 1)"
          test -n "$app" || { echo "App.framework binary not found"; exit 1; }
          dart run tool/check_debug_exclusion.dart "$app" --expect absent
```

Keep the CI step names short; check `test/` for a workflow-structure test (`grep -rn "ci.yml" test`) and update it if one asserts job steps.

- [ ] **Step 2: `docs/debug-drawer.md`** with sections: What it is (dev/staging only); Opening it (bug button, drag, position remembered, hide until restart, Android back); Tabs (one paragraph each, matching the spec's panel list); API mode (`#api-mode`: `REMOTE_API_BASE_URL`, validation, sign-out and clear on switch, close-and-reopen, self-heal, remote refused while demo auth is on); Production exclusion (`#production-exclusion`: the const, the runtime guard, `tool/check_debug_exclusion.dart` with the PR/main/iOS steps and the staging positive control, the architecture rule); Secrets (never token values, fixed Env list, Dio URL caveat); Language (English-only exemption); Extending it (add a panel: a widget under `lib/debug/panels/`, a tab in `debug_drawer.dart`, read providers only, guard any new composition reference with `debugToolsAvailable`); Local build gotcha (`--no-pub` after integration tests).

- [ ] **Step 3: Other docs** — `docs/README.md` index entry; `README.md` feature list line; `docs/testing.md` (exclusion check, 9 flows, drawer tests); `docs/ci-cd.md` (the new steps); `docs/architecture.md` (`lib/debug/` and its boundary); `docs/api-and-mocks.md` (simulators now in the drawer's Actions tab; Settings has none); `docs/product-services.md` and `docs/security.md` (one line each pointing to the Services tab). `grep -rn "Dev: simulate\|Dev: expire\|Dev: remote config" docs README.md` → update every hit.

- [ ] **Step 4: CHANGELOG** — new top entry dated with `TZ=Asia/Kuala_Lumpur date '+%Y-%m-%d %H:%M'`, in the file's existing format: Added (debug drawer, tabs, API-mode override, `REMOTE_API_BASE_URL`, exclusion check), Changed (Settings dev controls moved to the drawer; core read-only getters), Removed (nine `settingsDev*` ARB keys).

- [ ] **Step 5: Roadmap** — status line adds 7 (PR number filled by the controller), Status log row 7 (spec and plan links, done date), sub-project 7 carry-forward notes (what exists, deviations, deferred). The controller fills in the PR number and anything from the ledger.

- [ ] **Step 6: Verify and commit**

```bash
dart run tool/check_rulebook.dart
flutter test --no-pub test/tool
git add .github/workflows/ci.yml docs README.md CHANGELOG.md
git commit -m "docs: document the debug drawer and check its exclusion in CI"
```

---

## Final verification (controller)

- `flutter test --no-pub`; `flutter analyze --fatal-infos --fatal-warnings`; `dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver`; `dart run tool/check_architecture.dart`; `dart run tool/check_native_config.dart`; `dart run tool/check_design_tokens.dart`; `dart run tool/check_material_icons.dart`; `dart run tool/check_rulebook.dart`; `flutter gen-l10n` leaves no diff.
- Local exclusion: `flutter build apk --release --flavor prod --target-platform android-arm64` → `--expect absent`; `flutter build apk --release --flavor staging --target-platform android-arm64` → `--expect present`.
- Emulator: 9/9 flows.
- CI on the PR: all checks green, including the new exclusion steps on Android and iOS.
