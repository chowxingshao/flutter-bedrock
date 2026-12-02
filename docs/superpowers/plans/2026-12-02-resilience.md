# Resilience Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Redacted, transport-ready logging; a friendly build-error view; an offline banner backed by `connectivity_plus`; and bounded retries for safe requests.

**Architecture:** `AppLogger` owns redaction and fans redacted `LogEntry`s out to pluggable `LogTransport`s (none ship; a capability-gated factory is the wiring point). `ErrorWidget.builder` is replaced in release by a self-sufficient `AppBuildErrorView`. A core `ConnectivityService` feeds a Riverpod `onlineStatusProvider`, which `app.dart` exposes through an `OnlineStatusScope` that `AppScaffold`'s `AppOfflineBanner` reads. A `RetryInterceptor` sits between auth and error mapping in the Dio chain.

**Tech Stack:** Flutter 3.44.6 / Dart 3.12.2 (CI), Riverpod 3.2.1, GetIt, Dio 5.11.1, Talker 5.1.x, `connectivity_plus` 7.3.2 (new), `fake_async` 1.3.3 (new dev dep, already transitive), mocktail.

**Spec:** `docs/superpowers/specs/2026-12-02-resilience-design.md`

## Global Constraints

- Branch: `feat/resilience` (already created, rebased on `main` at `568635f`). One PR at the end; **do not push** without the owner's go-ahead.
- Exact pins: `connectivity_plus: 7.3.2`, `fake_async: 1.3.3`. No other dependency changes.
- Every user-facing string goes in `lib/l10n/app_en.arb`, `app_ms.arb`, `app_zh.arb` (keys in alphabetical position), then `flutter gen-l10n`; generated files are committed.
- Shared widgets use `AppIcon`/`AppIcons`, `AppSpacing`, `context.appColors`, `context.appText`; `dart run tool/check_design_tokens.dart` and `dart run tool/check_material_icons.dart` must stay clean.
- Feature-first boundaries: `dart run tool/check_architecture.dart` stays valid (core never imports app/features/demo/catalog).
- Optional services never initialize while disabled: the crash-transport factory is not called when `ENABLE_CRASH_REPORTING` is off.
- Never log secrets; nothing unredacted reaches Talker or a transport through `AppLogger`.
- **Local toolchain is Flutter 3.41.6 / Dart 3.11.4; CI is 3.44.6 / 3.12.2.** Consequences:
  - Run `dart format` **only on files you create or edit**, never on `lib/` as a whole. Never format `lib/core/config/flavor.dart` or `lib/core/notifications/push_notification_service.dart` (their `prod;`/`web;` enum lines must keep the Dart 3.12 layout); edit those by hand.
  - `flutter analyze --fatal-infos --fatal-warnings` locally reports exactly one known info (`unnecessary_import` in `lib/shared/theme/theme_data/app_page_transitions_theme.dart`). Anything else must be fixed.
  - `pubspec.lock` must be what Flutter 3.44.6 resolves, because CI fails if `flutter pub get` changes it (`git diff --exit-code` in the "Check generated output is committed" step). Task 5 explains how to add only the new entries.
  - After Task 5 run tests with `flutter test --no-pub` so the local SDK does not rewrite the lock again.
- CHANGELOG entry uses the Kuala Lumpur date (`TZ=Asia/Kuala_Lumpur date +%F`).
- Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

## File Map

| File | Responsibility | Task |
| --- | --- | --- |
| `lib/core/logging/redactor.dart` (new) | Pure key/text/value redaction | 1 |
| `lib/core/logging/log_entry.dart` (new) | `LogLevel`, `LogEntry`, `RedactedError` | 2 |
| `lib/core/logging/log_transport.dart` (new) | `LogTransport` interface | 2 |
| `lib/core/logging/app_logger.dart` | Redact once, write Talker, fan out, dedupe | 2 |
| `lib/bootstrap.dart` | `handle` call sites; crash wiring; error-widget install | 2, 3, 4 |
| `lib/core/notifications/push_notification_service.dart` | one `handle` call site | 2 |
| `lib/core/config/app_capabilities.dart`, `env.dart`, `.env*` | `crashReporting` flag | 3 |
| `lib/app/composition/crash_reporting.dart` (new) | Transport factory + registration | 3 |
| `lib/shared/widgets/states/app_build_error_view.dart` (new) | Build-error fallback + installer | 4 |
| `lib/core/network/connectivity/connectivity_service.dart` (new) | Service interface, plugin impl, fallback, `onlineStatus` stream | 5 |
| `lib/core/di/injector.dart`, `providers.dart` | Register service; providers | 5 |
| `lib/shared/widgets/feedback/online_status_scope.dart` (new) | Inherited online flag | 6 |
| `lib/shared/widgets/feedback/app_offline_banner.dart` (new) | Banner strip | 6 |
| `lib/shared/widgets/layouts/app_scaffold/app_scaffold.dart` | `showOfflineBanner` | 6 |
| `lib/app/app.dart` | Feed `OnlineStatusScope` | 6 |
| `lib/shared/widgets/app_icon/app_icons.dart` | `offline` icon | 6 |
| `lib/catalog/catalog_examples.dart` | Catalog entries | 4, 6 |
| `lib/core/network/interceptors/retry_interceptor.dart` (new) | Retry policy + interceptor | 7 |
| `lib/core/network/dio_client.dart`, `base_api.dart` | Chain order, `retry` opt-in | 7 |
| `docs/error-handling-and-logging.md` (new) + index/cross-links | Docs | 8 |

---

### Task 1: Redactor

**Files:**
- Create: `lib/core/logging/redactor.dart`
- Test: `test/core/logging/redactor_test.dart`

**Interfaces:**
- Produces: `class Redactor { const Redactor({List<String> extraKeys = const []}); static const String redacted = '[REDACTED]'; static const String unredactable = '[unredactable]'; bool isSensitiveKey(String key); String redactText(String text); Object? redactValue(Object? value); }`

- [ ] **Step 1: Write the failing tests**

Create `test/core/logging/redactor_test.dart`:

```dart
import 'package:flutter_bedrock/core/logging/redactor.dart';
import 'package:flutter_test/flutter_test.dart';

class _ThrowingToString {
  @override
  String toString() => throw StateError('boom');
}

void main() {
  const redactor = Redactor();

  group('isSensitiveKey', () {
    test('matches defaults ignoring case, dashes and underscores', () {
      for (final key in [
        'password',
        'Password',
        'new_password',
        'accessToken',
        'refresh-token',
        'Authorization',
        'Set-Cookie',
        'clientSecret',
        'api_key',
        'X-Api-Key',
      ]) {
        expect(redactor.isSensitiveKey(key), isTrue, reason: key);
      }
    });

    test('leaves ordinary keys alone', () {
      for (final key in ['email', 'name', 'author', 'id', 'status', '']) {
        expect(redactor.isSensitiveKey(key), isFalse, reason: key);
      }
    });

    test('accepts extra keys', () {
      const custom = Redactor(extraKeys: ['national_id']);
      expect(custom.isSensitiveKey('nationalId'), isTrue);
      expect(redactor.isSensitiveKey('nationalId'), isFalse);
    });
  });

  group('redactText', () {
    test('scrubs bearer and basic credentials', () {
      expect(
        redactor.redactText('Authorization: Bearer abc.def-123'),
        isNot(contains('abc.def-123')),
      );
      expect(
        redactor.redactText('sent Basic dXNlcjpwYXNz to server'),
        'sent Basic [REDACTED] to server',
      );
    });

    test('scrubs JWT-shaped strings anywhere', () {
      const jwt =
          'eyJhbGciOiJIUzI1NiJ9.eyJzdWIiOiIxIn0.c2lnbmF0dXJlX3ZhbHVl';
      expect(redactor.redactText('token was $jwt!'), isNot(contains(jwt)));
    });

    test('scrubs key=value, key: value and JSON pairs with sensitive keys', () {
      expect(
        redactor.redactText('GET /login?user=bob&password=hunter2&x=1'),
        'GET /login?user=bob&password=[REDACTED]&x=1',
      );
      expect(
        redactor.redactText('{email: a@b.c, password: hunter2}'),
        '{email: a@b.c, password: [REDACTED]}',
      );
      expect(
        redactor.redactText('{"email":"a@b.c","refresh_token":"r-1"}'),
        '{"email":"a@b.c","refresh_token":"[REDACTED]"}',
      );
      expect(
        redactor.redactText("apiKey: 'quoted value'"),
        'apiKey: [REDACTED]',
      );
    });

    test('scrubs whole cookie headers', () {
      final out = redactor.redactText('Cookie: sid=abc; theme=dark');
      expect(out, isNot(contains('abc')));
      expect(out, isNot(contains('dark')));
    });

    test('leaves harmless text untouched', () {
      const text = 'Loaded 12 items for user=bob in 30ms';
      expect(redactor.redactText(text), text);
    });

    test('truncates very large input instead of hanging', () {
      final huge = 'a' * (1024 * 1024);
      final watch = Stopwatch()..start();
      final out = redactor.redactText(huge);
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
      expect(out.length, lessThan(huge.length));
      expect(out, endsWith('…[truncated]'));
    });
  });

  group('redactValue', () {
    test('deep-copies maps and lists, redacting sensitive keys', () {
      final input = {
        'user': {'email': 'a@b.c', 'password': 'hunter2'},
        'items': [
          {'token': 't-1', 'name': 'x'},
        ],
        1: 'numeric key',
      };
      final out = redactor.redactValue(input)! as Map<String, Object?>;
      expect(out['user'], {'email': 'a@b.c', 'password': '[REDACTED]'});
      expect(out['items'], [
        {'token': '[REDACTED]', 'name': 'x'},
      ]);
      expect(out['1'], 'numeric key');
      expect(
        (input['user']! as Map)['password'],
        'hunter2',
        reason: 'input untouched',
      );
    });

    test('runs text scrubbing on string values and objects', () {
      expect(
        redactor.redactValue(['Bearer secret-1']),
        ['Bearer [REDACTED]'],
      );
      expect(
        redactor.redactValue(Uri.parse('https://x.test/?token=abc')),
        'https://x.test/?token=[REDACTED]',
      );
    });

    test('keeps primitives and formats dates', () {
      expect(redactor.redactValue(null), isNull);
      expect(redactor.redactValue(3), 3);
      expect(redactor.redactValue(true), isTrue);
      expect(
        redactor.redactValue(DateTime.utc(2026, 12, 2)),
        '2026-12-02T00:00:00.000Z',
      );
    });

    test('marks cycles and truncates deep nesting', () {
      final cyclic = <String, Object?>{'name': 'a'};
      cyclic['self'] = cyclic;
      final out = redactor.redactValue(cyclic)! as Map<String, Object?>;
      expect(out['self'], '[Circular]');

      Object? nested = 'leaf';
      for (var i = 0; i < 20; i++) {
        nested = {'n': nested};
      }
      expect(redactor.redactValue(nested).toString(), contains('[Truncated]'));
    });

    test('caps huge or infinite iterables', () {
      final out = redactor.redactValue(Iterable<int>.generate(1 << 30))!;
      expect((out as List).length, 1000);
    });

    test('never throws on hostile input', () {
      expect(redactor.redactValue(_ThrowingToString()), '[unredactable]');
      expect(
        redactor.redactValue({'a': _ThrowingToString()}),
        {'a': '[unredactable]'},
      );
      expect(
        redactor.redactValue({_ThrowingToString(): 1}),
        '[unredactable]',
      );
    });
  });
}
```

- [ ] **Step 2: Run the tests and see them fail**

Run: `flutter test --no-pub test/core/logging/redactor_test.dart`
Expected: compile error — `redactor.dart` does not exist.

- [ ] **Step 3: Implement `lib/core/logging/redactor.dart`**

```dart
/// Removes secrets from anything about to be logged.
///
/// Used by `AppLogger` before a message, context map or error reaches Talker
/// or a `LogTransport`. Two strategies, because Dart log payloads are mostly
/// strings:
///
/// * **Keys** — in maps, a value under a sensitive key becomes [redacted].
///   A key is sensitive when, lower-cased with every non-alphanumeric
///   character removed, it *contains* a needle (`api_key`, `X-Api-Key` and
///   `apiKey` all match `apikey`).
/// * **Text** — `Bearer`/`Basic` credentials, JWT-shaped strings, cookie
///   headers, and `key=value` / `key: value` / `"key": "value"` pairs with a
///   sensitive key are replaced inside any string.
///
/// Nothing here throws: input that cannot be processed becomes
/// [unredactable].
class Redactor {
  const Redactor({this.extraKeys = const []});

  /// Needles every redactor checks, already normalised.
  static const List<String> defaultKeys = [
    'password',
    'token',
    'authorization',
    'cookie',
    'secret',
    'apikey',
  ];

  static const String redacted = '[REDACTED]';
  static const String unredactable = '[unredactable]';
  static const int maxDepth = 8;
  static const int maxItems = 1000;
  static const int maxTextLength = 100000;

  /// Additional needles (normalised the same way as keys).
  final List<String> extraKeys;

  static final RegExp _nonAlphanumeric = RegExp('[^a-z0-9]');
  static final RegExp _authScheme = RegExp(
    r'\b(Bearer|Basic)\s+[A-Za-z0-9._~+/=-]+',
    caseSensitive: false,
  );
  static final RegExp _jwt = RegExp(
    r'\beyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]*',
  );
  static final RegExp _cookieHeader = RegExp(
    r'\b(set-cookie|cookie)\s*:[^\n]*',
    caseSensitive: false,
  );
  static final RegExp _jsonPair = RegExp(
    r'"([^"\\]{1,64})"(\s*:\s*)"((?:[^"\\]|\\.)*)"',
  );
  static final RegExp _pairKey = RegExp(r'([A-Za-z0-9_\-]{1,64})(\s*[=:]\s*)');
  static final RegExp _pairValue = RegExp(
    r'''"[^"]*"|'[^']*'|[^\s&,;"'})\[\]]+''',
  );

  static String _normalise(String key) =>
      key.toLowerCase().replaceAll(_nonAlphanumeric, '');

  bool isSensitiveKey(String key) {
    final normalised = _normalise(key);
    if (normalised.isEmpty) return false;
    for (final needle in [...defaultKeys, ...extraKeys.map(_normalise)]) {
      if (needle.isNotEmpty && normalised.contains(needle)) return true;
    }
    return false;
  }

  String redactText(String text) {
    try {
      var out = text.length > maxTextLength
          ? '${text.substring(0, maxTextLength)}…[truncated]'
          : text;
      out = out
          .replaceAllMapped(_cookieHeader, (m) => '${m[1]}: $redacted')
          .replaceAllMapped(_authScheme, (m) => '${m[1]} $redacted')
          .replaceAll(_jwt, redacted)
          .replaceAllMapped(
            _jsonPair,
            (m) => isSensitiveKey(m[1]!)
                ? '"${m[1]}"${m[2]}"$redacted"'
                : m[0]!,
          );
      return _redactPairs(out);
    } on Object {
      return unredactable;
    }
  }

  /// Replaces the value of every `key=value` / `key: value` pair whose key is
  /// sensitive. Scans key+separator matches and consumes a value only for a
  /// sensitive key, so a harmless pair can never swallow a later one
  /// (`https://x.test/?token=abc` still redacts `abc`). A value starting with
  /// `[` is skipped, which leaves earlier `[REDACTED]` markers alone.
  String _redactPairs(String text) {
    final out = StringBuffer();
    var last = 0;
    for (final key in _pairKey.allMatches(text)) {
      if (key.start < last || !isSensitiveKey(key[1]!)) continue;
      final value = _pairValue.matchAsPrefix(text, key.end);
      if (value == null) continue;
      out
        ..write(text.substring(last, key.end))
        ..write(redacted);
      last = value.end;
    }
    return (out..write(text.substring(last))).toString();
  }

  Object? redactValue(Object? value) {
    try {
      return _redact(value, 0, Set<Object>.identity());
    } on Object {
      return unredactable;
    }
  }

  Object? _redact(Object? value, int depth, Set<Object> path) {
    if (value == null || value is num || value is bool) return value;
    if (value is String) return redactText(value);
    if (value is DateTime) return value.toIso8601String();
    if (value is Map || value is Iterable) {
      if (depth >= maxDepth) return '[Truncated]';
      if (!path.add(value)) return '[Circular]';
      try {
        if (value is Map) {
          return <String, Object?>{
            for (final entry in value.entries.take(maxItems))
              '${entry.key}': isSensitiveKey('${entry.key}')
                  ? redacted
                  : _redact(entry.value, depth + 1, path),
          };
        }
        return [
          for (final item in (value as Iterable).take(maxItems))
            _redact(item, depth + 1, path),
        ];
      } finally {
        path.remove(value);
      }
    }
    try {
      return redactText(value.toString());
    } on Object {
      return unredactable;
    }
  }
}
```

Note on the hostile-key test: `'${entry.key}'` on a throwing key throws inside `_redact`, which `redactValue`'s outer catch turns into `'[unredactable]'` for the whole value — that is the expected result in the test.

- [ ] **Step 4: Run the tests and see them pass**

Run: `flutter test --no-pub test/core/logging/redactor_test.dart`
Expected: all pass. If the `Uri` case fails because `Uri.toString()` percent-encodes differently, assert with `isNot(contains('abc'))` instead of exact equality — do not weaken any other assertion.

- [ ] **Step 5: Format, analyze, commit**

```bash
dart format lib/core/logging/redactor.dart test/core/logging/redactor_test.dart
flutter analyze --fatal-infos --fatal-warnings lib/core/logging test/core/logging
git add lib/core/logging/redactor.dart test/core/logging/redactor_test.dart
git commit -m "feat(logging): add Redactor for keys, text and nested values

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Log entries, transports and the redacting AppLogger

**Files:**
- Create: `lib/core/logging/log_entry.dart`, `lib/core/logging/log_transport.dart`
- Modify: `lib/core/logging/app_logger.dart` (whole file), `lib/bootstrap.dart:66,70`, `lib/core/notifications/push_notification_service.dart:403` (hand edit, do not format)
- Test: `test/core/logging/app_logger_test.dart`

**Interfaces:**
- Consumes: `Redactor` (Task 1).
- Produces:
  - `enum LogLevel { debug, info, warning, error }` (severity = `index`).
  - `class LogEntry { const LogEntry({required LogLevel level, required String message, required DateTime timestamp, Map<String, Object?> context = const {}, String? errorType, String? errorMessage, StackTrace? stackTrace}); }` with those fields.
  - `final class RedactedError implements Exception { const RedactedError(this.type, this.message); final String type; final String message; }`
  - `abstract interface class LogTransport { LogLevel get minLevel; void log(LogEntry entry); }`
  - `AppLogger({Talker? talker, Redactor redactor = const Redactor(), DateTime Function()? now})` with `debug(String, {Map<String, Object?>? context})`, `info(...)`, `warning(...)`, `error(String message, {Object? error, StackTrace? stackTrace, Map<String, Object?>? context})`, `handle(Object error, StackTrace? stackTrace, {String? message, Map<String, Object?>? context})`, `void Function() addTransport(LogTransport transport)`, and the existing `final Talker talker`.

- [ ] **Step 1: Write the failing tests**

Create `test/core/logging/app_logger_test.dart`:

```dart
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/logging/log_entry.dart';
import 'package:flutter_bedrock/core/logging/log_transport.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';

class _RecordingTransport implements LogTransport {
  _RecordingTransport([this.minLevel = LogLevel.debug]);
  @override
  final LogLevel minLevel;
  final entries = <LogEntry>[];
  @override
  void log(LogEntry entry) => entries.add(entry);
}

class _ThrowingTransport implements LogTransport {
  @override
  LogLevel get minLevel => LogLevel.debug;
  @override
  void log(LogEntry entry) => throw StateError('transport down');
}

class _LeakyError implements Exception {
  @override
  String toString() => 'failed with password=hunter2 and Bearer abc123';
}

AppLogger _logger() => AppLogger(
  talker: Talker(settings: TalkerSettings(useConsoleLogs: false)),
  now: () => DateTime.utc(2026, 12, 2),
);

String _talkerText(AppLogger logger) => logger.talker.history
    .map((entry) => entry.generateTextMessage())
    .join('\n');

void main() {
  test('no secret reaches a transport or Talker', () {
    final logger = _logger();
    final transport = _RecordingTransport();
    logger
      ..addTransport(transport)
      ..info(
        'login token=abc123',
        context: {
          'password': 'hunter2',
          'nested': {'apiKey': 'k-1'},
        },
      )
      ..handle(_LeakyError(), StackTrace.current, message: 'Bearer abc123');

    final dump = [
      for (final e in transport.entries)
        '${e.message} ${e.context} ${e.errorType} ${e.errorMessage}',
    ].join('\n');
    for (final secret in ['abc123', 'hunter2', 'k-1']) {
      expect(dump, isNot(contains(secret)));
      expect(_talkerText(logger), isNot(contains(secret)));
    }
    final error = transport.entries.last;
    expect(error.level, LogLevel.error);
    expect(error.errorType, '_LeakyError');
    expect(error.stackTrace, isNotNull);
    expect(error.timestamp, DateTime.utc(2026, 12, 2));
  });

  test('transports only receive entries at or above their minLevel', () {
    final logger = _logger();
    final warnings = _RecordingTransport(LogLevel.warning);
    logger
      ..addTransport(warnings)
      ..debug('d')
      ..info('i')
      ..warning('w')
      ..error('e');
    expect(warnings.entries.map((e) => e.message), ['w', 'e']);
  });

  test('a throwing transport does not stop the others', () {
    final logger = _logger();
    final healthy = _RecordingTransport();
    logger
      ..addTransport(_ThrowingTransport())
      ..addTransport(healthy)
      ..info('still delivered');
    expect(healthy.entries.single.message, 'still delivered');
  });

  test('the same error object is reported once', () {
    final logger = _logger();
    final transport = _RecordingTransport();
    final error = StateError('x');
    logger
      ..addTransport(transport)
      ..handle(error, null)
      ..handle(error, null)
      ..error('again', error: error);
    expect(transport.entries, hasLength(1));
  });

  test('primitive errors are not deduplicated and do not throw', () {
    final logger = _logger();
    final transport = _RecordingTransport();
    logger
      ..addTransport(transport)
      ..handle('plain string error', null)
      ..handle('plain string error', null);
    expect(transport.entries, hasLength(2));
  });

  test('addTransport returns a remover', () {
    final logger = _logger();
    final transport = _RecordingTransport();
    final remove = logger.addTransport(transport);
    logger.info('one');
    remove();
    logger.info('two');
    expect(transport.entries.map((e) => e.message), ['one']);
  });
}
```

- [ ] **Step 2: Run and see it fail**

Run: `flutter test --no-pub test/core/logging/app_logger_test.dart`
Expected: compile errors (`log_entry.dart`, `log_transport.dart`, new signatures missing).

- [ ] **Step 3: Create `lib/core/logging/log_entry.dart`**

```dart
/// Severity of a log entry, lowest first. Compare with [index].
enum LogLevel { debug, info, warning, error }

/// One redacted log record, as handed to every `LogTransport`.
///
/// Every string and context value is already redacted by `AppLogger`. The raw
/// error object is deliberately absent: its `toString()` or fields can hold
/// secrets. A transport that needs an exception (for example Sentry) builds a
/// [RedactedError] from [errorType] and [errorMessage] and passes
/// [stackTrace].
class LogEntry {
  const LogEntry({
    required this.level,
    required this.message,
    required this.timestamp,
    this.context = const {},
    this.errorType,
    this.errorMessage,
    this.stackTrace,
  });

  final LogLevel level;
  final String message;
  final DateTime timestamp;
  final Map<String, Object?> context;

  /// The original error's `runtimeType` name, e.g. `DioException`.
  final String? errorType;

  /// The original error's redacted `toString()`.
  final String? errorMessage;
  final StackTrace? stackTrace;
}

/// Stands in for an error after redaction: carries only the type name and
/// the redacted message. Talker receives this instead of the original error.
final class RedactedError implements Exception {
  const RedactedError(this.type, this.message);

  final String type;
  final String message;

  @override
  String toString() => '$type: $message';
}
```

- [ ] **Step 4: Create `lib/core/logging/log_transport.dart`**

```dart
import 'package:flutter_bedrock/core/logging/log_entry.dart';

/// A destination for log entries beyond the in-app Talker timeline — a crash
/// reporter, a remote log sink. Register with `AppLogger.addTransport`.
///
/// [log] is synchronous: queue or send internally, never block the caller.
/// A transport that throws is isolated; the logger reports the failure with
/// `debugPrint` and carries on. See docs/error-handling-and-logging.md.
abstract interface class LogTransport {
  /// Entries below this level are not delivered to this transport.
  LogLevel get minLevel;

  void log(LogEntry entry);
}
```

- [ ] **Step 5: Replace `lib/core/logging/app_logger.dart`**

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter_bedrock/core/logging/log_entry.dart';
import 'package:flutter_bedrock/core/logging/log_transport.dart';
import 'package:flutter_bedrock/core/logging/redactor.dart';
import 'package:talker_flutter/talker_flutter.dart';

/// Centralised logging facade for the whole app.
///
/// Wraps a single [Talker] instance so the rest of the codebase depends on a
/// small, stable interface instead of Talker directly. The same [talker]
/// instance is shared with the Dio and Riverpod integrations (see
/// `LoggingInterceptor` and the app's `ProviderObserver`) so every log,
/// network call, and provider event lands in one timeline — viewable in-app
/// via Talker's built-in screen.
///
/// Every call through this class is redacted once (see [Redactor]); the
/// redacted text goes to Talker and, as a [LogEntry], to each registered
/// [LogTransport]. The Dio and Riverpod integrations write to [talker]
/// directly and do not reach transports.
class AppLogger {
  AppLogger({
    Talker? talker,
    Redactor redactor = const Redactor(),
    DateTime Function()? now,
  }) : talker =
           talker ??
           TalkerFlutter.init(
             settings: TalkerSettings(),
           ),
       _redactor = redactor,
       _now = now ?? DateTime.now;

  /// The underlying Talker instance (pass to TalkerScreen / interceptors).
  final Talker talker;
  final Redactor _redactor;
  final DateTime Function() _now;
  final List<LogTransport> _transports = [];

  /// Highest level each error object has been reported at.
  final Expando<int> _reportedAt = Expando<int>('AppLogger.reportedAt');

  void debug(String message, {Map<String, Object?>? context}) =>
      _log(LogLevel.debug, message, context: context);

  void info(String message, {Map<String, Object?>? context}) =>
      _log(LogLevel.info, message, context: context);

  void warning(String message, {Map<String, Object?>? context}) =>
      _log(LogLevel.warning, message, context: context);

  void error(
    String message, {
    Object? error,
    StackTrace? stackTrace,
    Map<String, Object?>? context,
  }) => _log(
    LogLevel.error,
    message,
    error: error,
    stackTrace: stackTrace,
    context: context,
  );

  /// Reports a caught error/exception with its stack trace. Use this from the
  /// global error handlers and `catch` blocks.
  void handle(
    Object error,
    StackTrace? stackTrace, {
    String? message,
    Map<String, Object?>? context,
  }) => _log(
    LogLevel.error,
    message ?? '',
    error: error,
    stackTrace: stackTrace,
    context: context,
  );

  /// Adds [transport]; the returned callback removes it again.
  void Function() addTransport(LogTransport transport) {
    _transports.add(transport);
    return () => _transports.remove(transport);
  }

  void _log(
    LogLevel level,
    String message, {
    Object? error,
    StackTrace? stackTrace,
    Map<String, Object?>? context,
  }) {
    if (error != null && _isRepeat(error, level)) return;

    final cleanMessage = _redactor.redactText(message);
    final cleanContext = context == null || context.isEmpty
        ? const <String, Object?>{}
        : (_redactor.redactValue(context)! as Map<String, Object?>);
    final redactedError = error == null
        ? null
        : RedactedError(
            error.runtimeType.toString(),
            _redactor.redactValue(error).toString(),
          );

    final talkerText = cleanContext.isEmpty
        ? cleanMessage
        : '$cleanMessage $cleanContext';
    switch (level) {
      case LogLevel.debug:
        talker.debug(talkerText);
      case LogLevel.info:
        talker.info(talkerText);
      case LogLevel.warning:
        talker.warning(talkerText);
      case LogLevel.error:
        if (redactedError == null) {
          talker.error(talkerText, null, stackTrace);
        } else {
          talker.handle(redactedError, stackTrace, talkerText);
        }
    }

    if (_transports.isEmpty) return;
    final entry = LogEntry(
      level: level,
      message: cleanMessage,
      timestamp: _now(),
      context: cleanContext,
      errorType: redactedError?.type,
      errorMessage: redactedError?.message,
      stackTrace: stackTrace,
    );
    for (final transport in List.of(_transports)) {
      if (level.index < transport.minLevel.index) continue;
      try {
        transport.log(entry);
      } on Object catch (e) {
        // Never route this back through the logger: a failing transport
        // would recurse. The error's type only, never its message.
        debugPrint(
          'LogTransport ${transport.runtimeType} threw ${e.runtimeType}',
        );
      }
    }
  }

  /// Whether [error] was already reported at [level] or higher. Values an
  /// [Expando] cannot hold (strings, numbers, booleans, records) are never
  /// treated as repeats.
  bool _isRepeat(Object error, LogLevel level) {
    try {
      final previous = _reportedAt[error];
      if (previous != null && previous >= level.index) return true;
      _reportedAt[error] = level.index;
      return false;
    } on ArgumentError {
      return false;
    }
  }
}
```

Note: `_redactor.redactValue(error)` on an `Object` runs `redactText(error.toString())` (or deep-redacts a `Map`/`Iterable` thrown as an error), and returns `'[unredactable]'` when `toString()` throws.

- [ ] **Step 6: Update the three `handle` call sites**

`lib/bootstrap.dart`:

```dart
      FlutterError.onError = (details) {
        logger.handle(details.exception, details.stack, message: 'FlutterError');
      };
      // Errors escaping the framework (e.g. in platform callbacks).
      PlatformDispatcher.instance.onError = (error, stack) {
        logger.handle(error, stack, message: 'PlatformDispatcher');
        return true;
      };
```

and in the zone handler:

```dart
        getIt<AppLogger>().handle(error, stack, message: 'Uncaught zone error');
```

`lib/core/notifications/push_notification_service.dart:403` — **edit by hand, do not run `dart format` on this file**:

```dart
      _logger.handle(e, st, message: 'Malformed notification payload');
```

Then: `grep -rnE "\.handle\(" lib test integration_test` and confirm no other positional-message call remains.

- [ ] **Step 7: Run tests**

Run: `flutter test --no-pub test/core/logging test/core/network/logging_test.dart`
Expected: all pass.

- [ ] **Step 8: Format touched files (not the push service), analyze, commit**

```bash
dart format lib/core/logging test/core/logging lib/bootstrap.dart
flutter analyze --fatal-infos --fatal-warnings
git add lib/core/logging test/core/logging lib/bootstrap.dart lib/core/notifications/push_notification_service.dart
git commit -m "feat(logging): redact AppLogger output and fan out to LogTransports

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

Expected analyze result: only the known `unnecessary_import` info.

---

### Task 3: Crash-reporting capability and wiring

**Files:**
- Modify: `lib/core/config/app_capabilities.dart`, `lib/core/config/env.dart:55-61`, `lib/bootstrap.dart`, `.env.example`, `.env.dev`, `.env.staging`, `.env.prod`
- Create: `lib/app/composition/crash_reporting.dart`
- Test: `test/core/config/env_test.dart` (add), `test/app/composition/crash_reporting_test.dart`

**Interfaces:**
- Consumes: `AppLogger.addTransport`, `AppLogger.info`, `LogTransport` (Task 2).
- Produces: `AppCapabilities.crashReporting` (`bool`, default `false`); `Future<List<LogTransport>> buildCrashTransports(Env env)`; `Future<void> registerCrashTransports(AppLogger logger, Env env, {Future<List<LogTransport>> Function(Env env) factory = buildCrashTransports})`.

- [ ] **Step 1: Write failing tests**

Append to `test/core/config/env_test.dart` inside `main()`:

```dart
  test('crash reporting is off by default and parsed strictly', () {
    expect(Env.fromMap(Flavor.dev, const {}).capabilities.crashReporting, isFalse);
    expect(
      Env.fromMap(Flavor.dev, const {
        'ENABLE_CRASH_REPORTING': 'true',
      }).capabilities.crashReporting,
      isTrue,
    );
    expect(
      () => Env.fromMap(Flavor.dev, const {'ENABLE_CRASH_REPORTING': 'yes'}),
      throwsFormatException,
    );
  });
```

Create `test/app/composition/crash_reporting_test.dart`:

```dart
import 'package:flutter_bedrock/app/composition/crash_reporting.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/logging/log_entry.dart';
import 'package:flutter_bedrock/core/logging/log_transport.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';

class _Recording implements LogTransport {
  final entries = <LogEntry>[];
  @override
  LogLevel get minLevel => LogLevel.debug;
  @override
  void log(LogEntry entry) => entries.add(entry);
}

AppLogger _logger() =>
    AppLogger(talker: Talker(settings: TalkerSettings(useConsoleLogs: false)));

void main() {
  test('disabled: the transport factory is never called', () async {
    var calls = 0;
    await registerCrashTransports(
      _logger(),
      Env.fromMap(Flavor.dev, const {}),
      factory: (_) async {
        calls++;
        return const [];
      },
    );
    expect(calls, 0);
  });

  test('enabled: factory transports receive log entries', () async {
    final logger = _logger();
    final transport = _Recording();
    await registerCrashTransports(
      logger,
      Env.fromMap(Flavor.dev, const {'ENABLE_CRASH_REPORTING': 'true'}),
      factory: (_) async => [transport],
    );
    logger.error('boom');
    expect(transport.entries.single.message, 'boom');
  });

  test('enabled with no transports logs one notice', () async {
    final logger = _logger();
    await registerCrashTransports(
      logger,
      Env.fromMap(Flavor.dev, const {'ENABLE_CRASH_REPORTING': 'true'}),
    );
    expect(
      logger.talker.history.map((e) => e.generateTextMessage()).join(),
      contains('no LogTransport is registered'),
    );
  });
}
```

- [ ] **Step 2: Run and see them fail**

Run: `flutter test --no-pub test/core/config/env_test.dart test/app/composition/crash_reporting_test.dart`
Expected: compile errors (`crashReporting`, `crash_reporting.dart` missing).

- [ ] **Step 3: Add the capability**

`lib/core/config/app_capabilities.dart`:

```dart
/// Optional native integrations. Disabled capabilities are not initialized.
class AppCapabilities {
  const AppCapabilities({
    this.auth = false,
    this.push = false,
    this.biometrics = false,
    this.database = false,
    this.media = false,
    this.crashReporting = false,
  });
  final bool auth;
  final bool push;
  final bool biometrics;
  final bool database;
  final bool media;

  /// Registers the transports from `buildCrashTransports`
  /// (lib/app/composition/crash_reporting.dart). Off: the factory never runs.
  final bool crashReporting;
}
```

In `lib/core/config/env.dart`, inside `capabilities: AppCapabilities(...)` add after `media:`:

```dart
        crashReporting: flag('ENABLE_CRASH_REPORTING', fallback: false),
```

Add `ENABLE_CRASH_REPORTING=false` on its own line directly after `ENABLE_MEDIA=...` in `.env.example`, `.env.dev`, `.env.staging` and `.env.prod`.

- [ ] **Step 4: Create `lib/app/composition/crash_reporting.dart`**

```dart
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/logging/log_transport.dart';

/// Builds the crash-reporting transports. Called only when
/// `ENABLE_CRASH_REPORTING=true`.
///
/// The template ships none. To add Sentry or Crashlytics, initialise the SDK
/// here and return its transport — copy-paste examples are in
/// docs/error-handling-and-logging.md. Initialising inside this function (not
/// in `bootstrap.dart`) keeps the SDK off while the flag is off.
Future<List<LogTransport>> buildCrashTransports(Env env) async => const [];

/// Adds the transports from [factory] to [logger] when crash reporting is
/// enabled. With the flag off, [factory] is never called.
Future<void> registerCrashTransports(
  AppLogger logger,
  Env env, {
  Future<List<LogTransport>> Function(Env env) factory = buildCrashTransports,
}) async {
  if (!env.capabilities.crashReporting) return;
  final transports = await factory(env);
  if (transports.isEmpty) {
    logger.info(
      'ENABLE_CRASH_REPORTING is on but no LogTransport is registered '
      '(lib/app/composition/crash_reporting.dart).',
    );
    return;
  }
  transports.forEach(logger.addTransport);
}
```

- [ ] **Step 5: Call it from `lib/bootstrap.dart`**

Add the import `package:flutter_bedrock/app/composition/crash_reporting.dart` and, directly after `final logger = getIt<AppLogger>();`:

```dart
      // Crash-reporting transports. The factory runs only when
      // ENABLE_CRASH_REPORTING is on, so a disabled SDK never initialises.
      await registerCrashTransports(logger, env);
```

- [ ] **Step 6: Run tests, analyze, architecture**

Run: `flutter test --no-pub test/core/config test/app/composition` → all pass.
Run: `dart run tool/check_architecture.dart` → "Architecture boundaries are valid."

- [ ] **Step 7: Format and commit**

```bash
dart format lib/core/config/app_capabilities.dart lib/core/config/env.dart lib/app/composition/crash_reporting.dart lib/bootstrap.dart test/core/config/env_test.dart test/app/composition/crash_reporting_test.dart
flutter analyze --fatal-infos --fatal-warnings
git add lib/core/config lib/app/composition/crash_reporting.dart lib/bootstrap.dart .env.example .env.dev .env.staging .env.prod test/core/config/env_test.dart test/app/composition/crash_reporting_test.dart
git commit -m "feat: gate crash-reporting transports behind ENABLE_CRASH_REPORTING

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

If `.env.prod` / `.env.staging` / `.env.dev` are git-ignored (check `git check-ignore -v .env.dev`), add only the tracked ones.

---

### Task 4: Friendly build-error view

**Files:**
- Create: `lib/shared/widgets/states/app_build_error_view.dart`
- Modify: `lib/l10n/app_en.arb`, `app_ms.arb`, `app_zh.arb`, generated `lib/l10n/generated/*`, `lib/bootstrap.dart`, `lib/catalog/catalog_examples.dart` (feedback section)
- Test: `test/shared/widgets/states/app_build_error_view_test.dart`

**Interfaces:**
- Consumes: `AppErrorView` (`lib/shared/widgets/states/app_error_view.dart`: `AppErrorView({String? message, String? title, ...})`), `AppIcon`, `AppIcons.error`, `AppColors.light`, `AppSpacing`.
- Produces: `class AppBuildErrorView extends StatelessWidget { const AppBuildErrorView({super.key}); static const double compactHeight = 120; static const double compactWidth = 200; static const String fallbackTitle = 'Something went wrong'; static const String fallbackMessage = "This part of the screen couldn't be shown."; }` and `void installErrorWidgetBuilder({required bool verbose})`; new l10n getter `errorBuildMessage`.

- [ ] **Step 1: Add the ARB key**

Insert in alphabetical position (directly before `"errorGeneric"`):

- `app_en.arb`: `"errorBuildMessage": "This part of the screen couldn't be shown.",`
- `app_ms.arb`: `"errorBuildMessage": "Bahagian skrin ini tidak dapat dipaparkan.",`
- `app_zh.arb`: `"errorBuildMessage": "无法显示此部分内容。",`

Run: `flutter gen-l10n`.

- [ ] **Step 2: Write the failing tests**

Create `test/shared/widgets/states/app_build_error_view_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_build_error_view.dart';
import 'package:flutter_test/flutter_test.dart';

class _Throws extends StatelessWidget {
  const _Throws();
  @override
  Widget build(BuildContext context) => throw StateError('build failed');
}

Widget _app(Widget home, {Locale locale = const Locale('en')}) => MaterialApp(
  theme: AppTheme.of(),
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

/// Runs [body] with the friendly builder installed, always restoring
/// Flutter's builder afterwards.
Future<void> _withBuilder(
  Future<void> Function() body, {
  bool verbose = false,
}) async {
  final original = ErrorWidget.builder;
  try {
    installErrorWidgetBuilder(verbose: verbose);
    await body();
  } finally {
    ErrorWidget.builder = original;
  }
}

void main() {
  testWidgets('release: a build error shows the localized friendly view', (
    tester,
  ) async {
    await _withBuilder(() async {
      await tester.pumpWidget(_app(const _Throws()));
      expect(tester.takeException(), isA<StateError>());
      expect(find.text('Something went wrong'), findsOneWidget);
      expect(find.text("This part of the screen couldn't be shown."), findsOneWidget);
      expect(find.textContaining('build failed'), findsNothing);
    });
  });

  testWidgets('release: the friendly view follows the locale', (tester) async {
    await _withBuilder(() async {
      await tester.pumpWidget(_app(const _Throws(), locale: const Locale('zh')));
      expect(tester.takeException(), isA<StateError>());
      expect(find.text('无法显示此部分内容。'), findsOneWidget);
    });
  });

  testWidgets('debug: Flutter\'s detailed ErrorWidget is kept', (tester) async {
    await _withBuilder(verbose: true, () async {
      await tester.pumpWidget(_app(const _Throws()));
      expect(tester.takeException(), isA<StateError>());
      expect(find.byType(ErrorWidget), findsOneWidget);
      expect(find.byType(AppBuildErrorView), findsNothing);
    });
  });

  testWidgets('renders without MaterialApp or Directionality', (tester) async {
    await tester.pumpWidget(const AppBuildErrorView());
    expect(tester.takeException(), isNull);
    expect(find.text(AppBuildErrorView.fallbackTitle), findsOneWidget);
  });

  testWidgets('a tight slot shows only the icon, without overflow', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    await _withBuilder(() async {
      await tester.pumpWidget(
        _app(
          const Scaffold(
            body: Column(
              children: [
                SizedBox(height: 48, child: _Throws()),
                Text('below'),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isA<StateError>());
      expect(find.text('Something went wrong'), findsNothing);
      expect(find.bySemanticsLabel('Something went wrong'), findsOneWidget);
      expect(find.text('below'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
```

- [ ] **Step 3: Run and see them fail**

Run: `flutter test --no-pub test/shared/widgets/states/app_build_error_view_test.dart`
Expected: compile error (file missing).

- [ ] **Step 4: Implement `lib/shared/widgets/states/app_build_error_view.dart`**

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_colors.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_error_view.dart';

/// Replaces Flutter's grey error box in release builds.
///
/// [verbose] (pass `kDebugMode`) keeps Flutter's detailed red screen, which
/// is the quickest way to find the bug. Otherwise every build error renders
/// [AppBuildErrorView]; the error itself is already logged, redacted, by
/// `FlutterError.onError` in `bootstrap.dart`.
void installErrorWidgetBuilder({required bool verbose}) {
  if (verbose) return;
  ErrorWidget.builder = (_) => const AppBuildErrorView();
}

/// A calm fallback for a subtree that threw while building.
///
/// It may replace anything from one list row to the whole app, so it never
/// assumes its ancestors:
/// * with the app theme and localizations available it shows [AppErrorView];
/// * without them it shows an English message using the constant
///   [AppColors.light] palette, adding its own [Directionality];
/// * in a slot smaller than [compactWidth] × [compactHeight] it shows only
///   the error icon (with a semantics label) so it cannot overflow.
///
/// No exception text or stack trace is ever shown.
class AppBuildErrorView extends StatelessWidget {
  const AppBuildErrorView({super.key});

  static const double compactHeight = 120;
  static const double compactWidth = 200;
  static const String fallbackTitle = 'Something went wrong';
  static const String fallbackMessage =
      "This part of the screen couldn't be shown.";

  @override
  Widget build(BuildContext context) {
    final l10n = Localizations.of<AppLocalizations>(
      context,
      AppLocalizations,
    );
    final themed =
        Localizations.maybeLocaleOf(context) != null &&
        _hasAppTheme(context);
    final title = l10n?.errorTitle ?? fallbackTitle;
    final message = l10n?.errorBuildMessage ?? fallbackMessage;

    final view = LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxHeight < compactHeight ||
            constraints.maxWidth < compactWidth;
        if (compact) {
          return Center(
            child: AppIcon(
              AppIcons.error,
              color: AppColors.light.error,
              semanticLabel: title,
            ),
          );
        }
        if (l10n != null && themed) {
          return AppErrorView(title: title, message: message);
        }
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(AppIcons.error, color: AppColors.light.error),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.light.textPrimary),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.light.textSecondary),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (Directionality.maybeOf(context) != null) return view;
    return Directionality(textDirection: TextDirection.ltr, child: view);
  }

  static bool _hasAppTheme(BuildContext context) {
    final theme = context.findAncestorWidgetOfExactType<Theme>();
    return theme?.data.extension<AppColors>() != null;
  }
}
```

Notes for the implementer:
- `package:flutter/widgets.dart` has no `Theme`; if analyze reports `Theme` undefined, change the import to `package:flutter/material.dart` (the analyzer then may suggest removing `widgets.dart`; keep only `material.dart`).
- `findAncestorWidgetOfExactType<Theme>()` is used instead of `Theme.of` because `Theme.of` silently returns a fallback theme without the extension.
- `const SizedBox(height: AppSpacing.sm)` uses tokens, so the token guard stays clean.

- [ ] **Step 5: Install it in `lib/bootstrap.dart`**

Add imports `package:flutter/foundation.dart` (only if `kDebugMode` is not already available through `material.dart`, which re-exports it — it is, so no import needed) and `package:flutter_bedrock/shared/widgets/states/app_build_error_view.dart`. Directly after the `PlatformDispatcher.instance.onError = ...;` block:

```dart
      // Release/profile: a calm, localized view instead of the grey box.
      // Debug keeps Flutter's detailed red screen.
      installErrorWidgetBuilder(verbose: kDebugMode);
```

- [ ] **Step 6: Catalog entries**

In `lib/catalog/catalog_examples.dart`, in `case CatalogSection.feedback:` directly after `AppErrorView(message: l.itemsError),` add (import `app_build_error_view.dart`):

```dart
          // token-ok: fixed demo frame showing the full-size build-error view
          const SizedBox(height: 260, child: AppBuildErrorView()),
          // token-ok: fixed demo frame showing the compact (row-sized) variant
          const SizedBox(height: 56, child: AppBuildErrorView()),
```

- [ ] **Step 7: Run tests and guards**

```bash
flutter test --no-pub test/shared/widgets/states test/catalog test/l10n_test.dart
dart run tool/check_design_tokens.dart
dart run tool/check_material_icons.dart
```

Expected: all pass; "Design tokens clean"; icon check clean.

- [ ] **Step 8: Format, analyze, commit**

```bash
dart format lib/shared/widgets/states/app_build_error_view.dart test/shared/widgets/states/app_build_error_view_test.dart lib/catalog/catalog_examples.dart lib/bootstrap.dart
flutter analyze --fatal-infos --fatal-warnings
git add lib/shared/widgets/states/app_build_error_view.dart test/shared/widgets/states lib/l10n lib/bootstrap.dart lib/catalog/catalog_examples.dart
git commit -m "feat: friendly localized build-error view in release builds

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 5: Connectivity service and online status

**Files:**
- Modify: `pubspec.yaml`, `pubspec.lock`, `lib/core/di/injector.dart`, `lib/core/di/providers.dart`
- Create: `lib/core/network/connectivity/connectivity_service.dart`
- Test: `test/core/network/connectivity_service_test.dart`

**Interfaces:**
- Produces:
  - `abstract interface class ConnectivityService { Future<bool> isOnline(); Stream<bool> get onlineChanges; }`
  - `class ConnectivityPlusService implements ConnectivityService { ConnectivityPlusService(Connectivity connectivity); }`
  - `class AssumeOnlineConnectivityService implements ConnectivityService { const AssumeOnlineConnectivityService(); }`
  - `bool isOnlineResult(List<ConnectivityResult> results)`
  - `Stream<bool> onlineStatus(ConnectivityService service, {Duration offlineGrace = const Duration(seconds: 2)})`
  - `configureDependencies(Env env, {HttpClientAdapter? adapter, ConnectivityService? connectivity})` registers `ConnectivityService`.
  - `connectivityServiceProvider` (`Provider<ConnectivityService>`), `onlineStatusProvider` (`StreamProvider<bool>`).

- [ ] **Step 1: Add the dependencies**

In `pubspec.yaml` `dependencies:`, after `skeletonizer: ^2.1.3`:

```yaml
  # Online/offline signal for the offline banner and the retry interceptor
  # (lib/core/network/connectivity). Interface-level only: Wi-Fi without
  # internet still reads as online.
  connectivity_plus: 7.3.2
```

In `dev_dependencies:`, after `mocktail: ^1.0.4`:

```yaml
  # Fake timers for the offline grace period. Already a transitive dep of
  # flutter_test; pinned to the resolved version so declaring it changes
  # nothing else.
  fake_async: 1.3.3
```

- [ ] **Step 2: Resolve, then keep only the new lock entries**

```bash
cp pubspec.lock /tmp/pubspec.lock.base   # Windows Git Bash: use the scratchpad dir instead of /tmp
flutter pub get
python tool_merge_lock.py   # see below; create it in the scratchpad dir, not the repo
git diff pubspec.lock
```

The local 3.41 SDK may also change versions of existing packages (for example `meta`, `test`). Those changes must not be committed. Create this script **outside the repo** (scratchpad) and run it with the base and the freshly resolved lock:

```python
# merge_lock.py BASE NEW OUT — keep BASE, add packages only NEW has, and take
# NEW's "dependency:" line for packages whose kind changed (fake_async).
import re, sys
base, new, out = (open(p, encoding="utf-8").read() if i < 2 else p for i, p in enumerate(sys.argv[1:4]))
def blocks(text):
    head, rest = text.split("packages:\n", 1)
    body, sdks = rest.split("\nsdks:", 1)
    parts = re.split(r"(?m)^(?=  [^ \n][^:\n]*:\n)", body.strip("\n") + "\n")
    return head, {re.match(r"  ([^:]+):", p).group(1): p for p in parts if p.strip()}, "sdks:" + sdks
bh, bb, bs = blocks(base); _, nb, _ = blocks(new)
for name, block in nb.items():
    if name not in bb:
        bb[name] = block
    else:
        dep = re.search(r"    dependency: .*\n", block).group(0)
        bb[name] = re.sub(r"    dependency: .*\n", dep, bb[name], count=1)
with open(out, "w", encoding="utf-8", newline="\n") as f:
    f.write(bh + "packages:\n" + "".join(bb[k] for k in sorted(bb)) + bs)
```

Run: `python <scratchpad>/merge_lock.py <scratchpad>/pubspec.lock.base pubspec.lock pubspec.lock`

Then `git diff pubspec.lock` must show **only**: new blocks for `connectivity_plus` and its new transitive deps (expect `connectivity_plus_platform_interface`, `nm`, possibly `dbus`), and `fake_async`'s `dependency: transitive` → `dependency: "direct dev"`. Check `connectivity_plus` is `version: "7.3.2"`. Pub sorts package names with plain string ordering; `sorted()` matches it. From here on, run tests with `--no-pub`.

If CI's "Check generated output is committed" later shows a `pubspec.lock` diff, apply exactly the diff it prints (that is the 3.44.6 resolution) and commit it.

- [ ] **Step 3: Write the failing tests**

Create `test/core/network/connectivity_service_test.dart`:

```dart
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
      when(connectivity.checkConnectivity)
          .thenAnswer((_) async => [ConnectivityResult.none]);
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
        onlineStatus(const AssumeOnlineConnectivityService()).listen(values.add);
        async.elapse(const Duration(seconds: 5));
        expect(values, [true]);
      });
    });
  });
}
```

- [ ] **Step 4: Run and see them fail**

Run: `flutter test --no-pub test/core/network/connectivity_service_test.dart`
Expected: compile error (file missing).

- [ ] **Step 5: Implement `lib/core/network/connectivity/connectivity_service.dart`**

```dart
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

  void emit(bool online) {
    if (online == last) return;
    last = online;
    controller.add(online);
  }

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
```

- [ ] **Step 6: Register and expose it**

`lib/core/di/injector.dart`: add imports `package:connectivity_plus/connectivity_plus.dart` and `package:flutter_bedrock/core/network/connectivity/connectivity_service.dart`; change the signature and register before Dio:

```dart
Future<void> configureDependencies(
  Env env, {
  HttpClientAdapter? adapter,
  ConnectivityService? connectivity,
}) async {
  getIt
    ..registerSingleton<Env>(env)
    ..registerSingleton<AppLogger>(AppLogger())
    ..registerSingleton<SecureStorage>(SecureStorage())
    ..registerSingleton<ConnectivityService>(
      connectivity ?? ConnectivityPlusService(Connectivity()),
    );
```

(The rest of the function is unchanged in this task; Task 7 passes `isOnline` to `buildDio`.)

`lib/core/di/providers.dart`: add the import of `connectivity_service.dart` and, after `baseApiProvider`:

```dart
/// The registered [ConnectivityService], or an always-online stand-in when
/// DI has not registered one (widget tests, the catalog).
final connectivityServiceProvider = Provider<ConnectivityService>(
  (ref) => getIt.isRegistered<ConnectivityService>()
      ? getIt<ConnectivityService>()
      : const AssumeOnlineConnectivityService(),
);

/// `true` while online. Offline is reported only after a 2-second grace
/// period; see [onlineStatus]. Feeds `OnlineStatusScope` in `app.dart`.
final onlineStatusProvider = StreamProvider<bool>(
  (ref) => onlineStatus(ref.watch(connectivityServiceProvider)),
);
```

- [ ] **Step 7: Run tests**

```bash
flutter test --no-pub test/core/network/connectivity_service_test.dart test/app/composition
dart run tool/check_architecture.dart
dart run tool/check_native_config.dart
```

Expected: all pass; "Architecture boundaries are valid."; "OK — 10 native settings match" (unchanged).

- [ ] **Step 8: Format, analyze, commit**

```bash
dart format lib/core/network/connectivity lib/core/di test/core/network/connectivity_service_test.dart
flutter analyze --fatal-infos --fatal-warnings
git add pubspec.yaml pubspec.lock lib/core/network/connectivity lib/core/di test/core/network/connectivity_service_test.dart
git commit -m "feat(network): connectivity service and debounced online status

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Offline banner in AppScaffold

**Files:**
- Create: `lib/shared/widgets/feedback/online_status_scope.dart`, `lib/shared/widgets/feedback/app_offline_banner.dart`
- Modify: `lib/shared/widgets/app_icon/app_icons.dart` (Status & feedback section), `lib/shared/widgets/layouts/app_scaffold/app_scaffold.dart`, `lib/app/app.dart` (builder), ARB files + generated, `lib/catalog/catalog_examples.dart`
- Test: `test/shared/widgets/feedback/app_offline_banner_test.dart`

**Interfaces:**
- Consumes: `onlineStatusProvider` (Task 5).
- Produces: `class OnlineStatusScope extends InheritedWidget { const OnlineStatusScope({required bool isOnline, required Widget child, Key? key}); static bool isOnlineOf(BuildContext context); }`; `class AppOfflineBanner extends StatelessWidget { const AppOfflineBanner({super.key}); }`; `AppScaffold.showOfflineBanner` (`bool`, default `true`); `AppIcons.offline`; l10n getter `offlineBannerMessage`.

- [ ] **Step 1: Add the ARB key and icon**

ARB, alphabetical position:

- `app_en.arb`: `"offlineBannerMessage": "You're offline. Some things may not load.",`
- `app_ms.arb`: `"offlineBannerMessage": "Anda di luar talian. Sesetengah kandungan mungkin tidak dimuatkan.",`
- `app_zh.arb`: `"offlineBannerMessage": "您已离线，部分内容可能无法加载。",`

Run `flutter gen-l10n`.

`lib/shared/widgets/app_icon/app_icons.dart`, in the Status & feedback section after `info`:

```dart
  /// No network connection (the offline banner).
  static const AppIconData offline = AppGlyphData(
    HugeIcons.strokeRoundedWifiDisconnected01,
  );
```

- [ ] **Step 2: Write the failing tests**

Create `test/shared/widgets/feedback/app_offline_banner_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/app_offline_banner.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/online_status_scope.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/pump_app.dart';

const _message = "You're offline. Some things may not load.";

Widget _screen({required bool? online, bool show = true}) {
  final scaffold = AppScaffold(
    title: 'Title',
    showOfflineBanner: show,
    body: const Text('body'),
  );
  return online == null
      ? scaffold
      : OnlineStatusScope(isOnline: online, child: scaffold);
}

void main() {
  testWidgets('shows the banner under the app bar while offline', (
    tester,
  ) async {
    await pumpApp(tester, _screen(online: false));
    expect(find.text(_message), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(_message)).dy,
      greaterThan(tester.getBottomLeft(find.text('Title')).dy),
    );
    expect(
      tester.getTopLeft(find.text('body')).dy,
      greaterThan(tester.getBottomLeft(find.text(_message)).dy),
    );
  });

  testWidgets('hidden while online and without a scope', (tester) async {
    await pumpApp(tester, _screen(online: true));
    expect(find.text(_message), findsNothing);
    await pumpApp(tester, _screen(online: null));
    expect(find.text(_message), findsNothing);
  });

  testWidgets('respects showOfflineBanner: false', (tester) async {
    await pumpApp(tester, _screen(online: false, show: false));
    expect(find.text(_message), findsNothing);
  });

  testWidgets('is a live region so the change is announced', (tester) async {
    await pumpApp(tester, _screen(online: false));
    final semantics = tester.widget<Semantics>(
      find
          .descendant(
            of: find.byType(AppOfflineBanner),
            matching: find.byType(Semantics),
          )
          .first,
    );
    expect(semantics.properties.liveRegion, isTrue);
  });

  testWidgets('wraps at 2x text on a narrow phone without overflow', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(
      tester,
      _screen(online: false),
      surfaceSize: const Size(320, 640),
    );
    expect(tester.takeException(), isNull);
    expect(find.text(_message), findsOneWidget);
  });

  testWidgets('appears in the first frame under reduced motion', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(_bare(_screen(online: true)));
    await tester.pumpWidget(_bare(_screen(online: false)));
    expect(
      tester.getSize(find.byType(AppOfflineBanner)).height,
      greaterThan(20),
    );
  });

  testWidgets('animates in when motion is allowed', (tester) async {
    await tester.pumpWidget(_bare(_screen(online: true)));
    await tester.pumpWidget(_bare(_screen(online: false)));
    expect(tester.getSize(find.byType(AppOfflineBanner)).height, lessThan(1));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(AppOfflineBanner)).height,
      greaterThan(20),
    );
  });
}

/// One `pumpWidget` = one frame, unlike `pumpApp`, which also pumps 300 ms.
Widget _bare(Widget home) => ProviderScope(
  child: MaterialApp(
    theme: AppTheme.of(),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: home,
  ),
);
```

- [ ] **Step 3: Run and see them fail**

Run: `flutter test --no-pub test/shared/widgets/feedback/app_offline_banner_test.dart`
Expected: compile errors.

- [ ] **Step 4: Implement `online_status_scope.dart`**

```dart
import 'package:flutter/widgets.dart';

/// Carries the app's online flag to shared widgets (the offline banner)
/// without them needing a registered `ConnectivityService`.
///
/// `app.dart` provides it from `onlineStatusProvider`. Without a scope
/// (widget tests, the catalog) [isOnlineOf] reports online.
class OnlineStatusScope extends InheritedWidget {
  const OnlineStatusScope({
    required this.isOnline,
    required super.child,
    super.key,
  });

  final bool isOnline;

  static bool isOnlineOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OnlineStatusScope>()?.isOnline ??
      true;

  @override
  bool updateShouldNotify(OnlineStatusScope oldWidget) =>
      oldWidget.isOnline != isOnline;
}
```

- [ ] **Step 5: Implement `app_offline_banner.dart`**

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/enums/app_tone.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_curve.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_duration.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/feedback/online_status_scope.dart';

/// A slim warning strip shown while [OnlineStatusScope] reports offline.
///
/// `AppScaffold` places it under the app bar; screens opt out with
/// `showOfflineBanner: false`. The [Semantics] live region is always in the
/// tree (empty while online) so screen readers announce the message when it
/// appears. Growth is animated with the house motion tokens and is instant
/// under reduced motion.
class AppOfflineBanner extends StatelessWidget {
  const AppOfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final online = OnlineStatusScope.isOnlineOf(context);
    final tone = AppTone.warning.resolve(context.appColors);

    final strip = online
            ? const SizedBox(width: double.infinity)
            : SafeArea(
                bottom: false,
                child: ColoredBox(
                  color: tone.container,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        AppIcon(AppIcons.offline, color: tone.onContainer),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            context.l10n.offlineBannerMessage,
                            style: context.appText.bodyMedium.copyWith(
                              color: tone.onContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );

    return Semantics(
      container: true,
      liveRegion: true,
      // Reduced motion: no AnimatedSize at all, so the strip appears in the
      // very first frame.
      child: context.reduceMotion
          ? strip
          : AnimatedSize(
              duration: AppDuration.normal,
              curve: AppCurve.enter,
              alignment: Alignment.topCenter,
              child: strip,
            ),
    );
  }
}
```

- [ ] **Step 6: Wire it into `AppScaffold`**

In `lib/shared/widgets/layouts/app_scaffold/app_scaffold.dart`:
- import `package:flutter_bedrock/shared/widgets/feedback/app_offline_banner.dart`;
- add the constructor parameter `this.showOfflineBanner = true,` after `this.scrollToTop = true,`;
- add the field with doc:

```dart
  /// Show the shared offline banner under the app bar while the app is
  /// offline (see `AppOfflineBanner`). On by default; set `false` for
  /// screens that present connectivity themselves.
  final bool showOfflineBanner;
```

- replace `final content = Padding(padding: padding, child: body);` with:

```dart
    final padded = Padding(padding: padding, child: body);
    // The banner sits above the page padding, full-bleed under the app bar
    // (or at the top of the safe area when there is no app bar).
    final content = showOfflineBanner
        ? Column(
            children: [
              const AppOfflineBanner(),
              Expanded(child: padded),
            ],
          )
        : padded;
```

- [ ] **Step 7: Feed the scope in `lib/app/app.dart`**

Import `online_status_scope.dart`. In the `builder:` replace the `child: LoadingOverlay(...)` argument of the `AnnotatedRegion` with:

```dart
          child: Consumer(
            builder: (context, ref, child) => OnlineStatusScope(
              isOnline: ref.watch(onlineStatusProvider).value ?? true,
              child: child!,
            ),
            child: LoadingOverlay(
              child: AppSkeletonizerScope(
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
```

(`onlineStatusProvider` comes from `core/di/providers.dart`, already imported.) A `Consumer` rebuilds only the scope, not `MaterialApp`.

- [ ] **Step 8: Catalog entry**

In `lib/catalog/catalog_examples.dart` feedback section, after the two `AppBuildErrorView` frames:

```dart
          const OnlineStatusScope(isOnline: false, child: AppOfflineBanner()),
```

- [ ] **Step 9: Run tests and guards**

```bash
flutter test --no-pub test/shared/widgets test/catalog test/app test/l10n_test.dart
dart run tool/check_material_icons.dart
dart run tool/check_design_tokens.dart
dart run tool/check_architecture.dart
```

Expected: all pass and clean. `test/app/appearance_test.dart` pumps `App` without registering a `ConnectivityService`; it must still pass (the provider falls back to `AssumeOnlineConnectivityService`).

- [ ] **Step 10: Format, analyze, commit**

```bash
dart format lib/shared/widgets/feedback/online_status_scope.dart lib/shared/widgets/feedback/app_offline_banner.dart lib/shared/widgets/layouts/app_scaffold/app_scaffold.dart lib/shared/widgets/app_icon/app_icons.dart lib/app/app.dart lib/catalog/catalog_examples.dart test/shared/widgets/feedback/app_offline_banner_test.dart
flutter analyze --fatal-infos --fatal-warnings
git add lib/shared lib/app/app.dart lib/l10n lib/catalog/catalog_examples.dart test/shared/widgets/feedback/app_offline_banner_test.dart
git commit -m "feat: offline banner in AppScaffold driven by online status

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: Retry interceptor

**Files:**
- Create: `lib/core/network/interceptors/retry_interceptor.dart`
- Modify: `lib/core/network/dio_client.dart`, `lib/core/network/base_api.dart` (`get`, `post`, `put`, `delete`), `lib/core/di/injector.dart` (pass `isOnline`)
- Test: `test/core/network/retry_interceptor_test.dart`

**Interfaces:**
- Consumes: `ConnectivityService.isOnline` (Task 5), `ErrorInterceptor`, `BaseApi`.
- Produces:
  - `class RetryPolicy { const RetryPolicy({int maxRetries = 2, Duration baseDelay = const Duration(milliseconds: 400), Duration maxDelay = const Duration(seconds: 4), Set<int> retryStatuses = const {502, 503, 504}, Set<String> defaultMethods = const {'GET', 'HEAD'}}); Duration backoff(int retry, double random); }`
  - `class RetryInterceptor extends Interceptor { RetryInterceptor({required Dio dio, RetryPolicy policy = const RetryPolicy(), Future<bool> Function()? isOnline, Future<void> Function(Duration)? delay, Random? random}); static const String retryKey = 'bedrock.retry'; static const String attemptKey = 'bedrock.retryAttempt'; static Map<String, dynamic>? extraFor(bool? retry); }`
  - `buildDio({..., Future<bool> Function()? isOnline})`
  - `BaseApi.get/post/put/delete(..., bool? retry)`

- [ ] **Step 1: Write the failing tests**

Create `test/core/network/retry_interceptor_test.dart`:

```dart
import 'dart:math';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/network/interceptors/error_interceptor.dart';
import 'package:flutter_bedrock/core/network/interceptors/retry_interceptor.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_test/flutter_test.dart';

/// Replies with the scripted outcomes in order: an `int` is a status code
/// (optionally with a Retry-After via [_WithRetryAfter]), a
/// [DioExceptionType] is thrown as a transport failure.
class _ScriptedAdapter implements HttpClientAdapter {
  _ScriptedAdapter(this.script);
  final List<Object> script;
  final requests = <RequestOptions>[];

  /// The Authorization header as sent on each attempt. Recorded by value:
  /// a retry reuses the same RequestOptions object.
  final authHeaders = <Object?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    authHeaders.add(options.headers['Authorization']);
    final next = script.removeAt(0);
    if (next is DioExceptionType) {
      throw DioException(requestOptions: options, type: next);
    }
    if (next is _WithRetryAfter) {
      return ResponseBody.fromString(
        '{}',
        next.status,
        headers: {
          'retry-after': [next.value],
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      '{"ok":true}',
      next! as int,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _WithRetryAfter {
  const _WithRetryAfter(this.status, this.value);
  final int status;
  final String value;
}

class _TokenInterceptor extends Interceptor {
  _TokenInterceptor(this.token);
  final String Function() token;
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    options.headers['Authorization'] = 'Bearer ${token()}';
    handler.next(options);
  }
}

typedef _Harness = ({
  Dio dio,
  BaseApi api,
  _ScriptedAdapter adapter,
  List<Duration> delays,
});

_Harness _harness(
  List<Object> script, {
  bool online = true,
  Future<void> Function(Duration)? onDelay,
  String Function()? token,
}) {
  final delays = <Duration>[];
  final adapter = _ScriptedAdapter(script);
  final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
    ..httpClientAdapter = adapter;
  dio.interceptors.addAll([
    if (token != null) _TokenInterceptor(token),
    RetryInterceptor(
      dio: dio,
      isOnline: () async => online,
      random: Random(7),
      delay: (d) async {
        delays.add(d);
        await onDelay?.call(d);
      },
    ),
    ErrorInterceptor(),
  ]);
  return (dio: dio, api: BaseApi(dio), adapter: adapter, delays: delays);
}

Object? _ok(Map<String, dynamic> json) => json['ok'];

void main() {
  test('GET 503, 503, 200 succeeds after exactly two retries', () async {
    final h = _harness([503, 503, 200]);
    final result = await h.api.get('/items', parser: _ok);
    expect(result, isA<Success<Object?>>());
    expect(h.adapter.requests, hasLength(3));
    expect(h.delays, hasLength(2));
    // Jitter bounds: retry n waits between 50% and 100% of 400ms × 2ⁿ.
    expect(h.delays[0].inMilliseconds, inInclusiveRange(200, 400));
    expect(h.delays[1].inMilliseconds, inInclusiveRange(400, 800));
  });

  test('gives up after three attempts with a typed ServerException', () async {
    final h = _harness([503, 502, 504]);
    final result = await h.api.get('/items', parser: _ok);
    expect(h.adapter.requests, hasLength(3));
    expect(result.errorOrNull, isA<ServerException>());
  });

  test('connection errors and timeouts are retried', () async {
    final h = _harness([
      DioExceptionType.connectionError,
      DioExceptionType.receiveTimeout,
      200,
    ]);
    final result = await h.api.get('/items', parser: _ok);
    expect(result, isA<Success<Object?>>());
    expect(h.adapter.requests, hasLength(3));
  });

  test('POST is not retried unless it opts in', () async {
    final h = _harness([503]);
    await h.api.post('/items', parser: _ok);
    expect(h.adapter.requests, hasLength(1));

    final opted = _harness([503, 200]);
    final result = await opted.api.post('/items', parser: _ok, retry: true);
    expect(result, isA<Success<Object?>>());
    expect(opted.adapter.requests, hasLength(2));
  });

  test('GET can opt out', () async {
    final h = _harness([503]);
    await h.api.get('/items', parser: _ok, retry: false);
    expect(h.adapter.requests, hasLength(1));
  });

  for (final status in [400, 404, 500]) {
    test('$status is not retried', () async {
      final h = _harness([status]);
      await h.api.get('/items', parser: _ok);
      expect(h.adapter.requests, hasLength(1));
    });
  }

  test('Retry-After within the cap replaces the backoff', () async {
    final h = _harness([const _WithRetryAfter(503, '2'), 200]);
    await h.api.get('/items', parser: _ok);
    expect(h.delays, [const Duration(seconds: 2)]);
  });

  test('Retry-After beyond the cap stops retrying', () async {
    final h = _harness([const _WithRetryAfter(503, '30')]);
    final result = await h.api.get('/items', parser: _ok);
    expect(h.adapter.requests, hasLength(1));
    expect(result.errorOrNull, isA<MaintenanceException>());
  });

  test('offline fails fast without retrying', () async {
    final h = _harness([DioExceptionType.connectionError], online: false);
    final result = await h.api.get('/items', parser: _ok);
    expect(h.adapter.requests, hasLength(1));
    expect(result.errorOrNull, isA<NetworkException>());
  });

  test('a request cancelled during backoff stops there', () async {
    final token = CancelToken();
    final h = _harness([503, 200], onDelay: (_) async => token.cancel());
    await expectLater(
      h.dio.get<dynamic>('/items', cancelToken: token),
      throwsA(
        isA<DioException>().having((e) => e.type, 'type', DioExceptionType.cancel),
      ),
    );
    expect(h.adapter.requests, hasLength(1));
  });

  test('multipart and stream requests are never retried', () async {
    final multipart = _harness([503]);
    await expectLater(
      multipart.dio.post<dynamic>(
        '/upload',
        data: FormData.fromMap({'a': '1'}),
        options: Options(extra: RetryInterceptor.extraFor(true)),
      ),
      throwsA(isA<DioException>()),
    );
    expect(multipart.adapter.requests, hasLength(1));

    final stream = _harness([503]);
    await expectLater(
      stream.dio.get<dynamic>(
        '/events',
        options: Options(responseType: ResponseType.stream),
      ),
      throwsA(isA<DioException>()),
    );
    expect(stream.adapter.requests, hasLength(1));
  });

  test('a retry carries the current Authorization header', () async {
    var current = 'old';
    final h = _harness(
      [503, 200],
      token: () => current,
      onDelay: (_) async => current = 'new',
    );
    await h.api.get('/items', parser: _ok);
    expect(h.adapter.authHeaders, ['Bearer old', 'Bearer new']);
  });

  test('backoff is capped', () {
    const policy = RetryPolicy();
    expect(policy.backoff(10, 1), const Duration(seconds: 4));
    expect(policy.backoff(0, 0), const Duration(milliseconds: 200));
  });
}
```

Check before running: `mapDioException` maps 503 to `MaintenanceException` (`app_exception.dart` says HTTP 503 → `MaintenanceException`). If `lib/core/error/error_mapper.dart` maps it differently, assert the type it actually returns for 503 and keep 502/504 → `ServerException`.

- [ ] **Step 2: Run and see them fail**

Run: `flutter test --no-pub test/core/network/retry_interceptor_test.dart`
Expected: compile errors (interceptor and `retry:` missing).

- [ ] **Step 3: Implement `lib/core/network/interceptors/retry_interceptor.dart`**

```dart
import 'dart:io' show HttpDate, HttpException;
import 'dart:math';

import 'package:dio/dio.dart';

/// When and how long the [RetryInterceptor] waits.
class RetryPolicy {
  const RetryPolicy({
    this.maxRetries = 2,
    this.baseDelay = const Duration(milliseconds: 400),
    this.maxDelay = const Duration(seconds: 4),
    this.retryStatuses = const {502, 503, 504},
    this.defaultMethods = const {'GET', 'HEAD'},
  });

  final int maxRetries;
  final Duration baseDelay;
  final Duration maxDelay;
  final Set<int> retryStatuses;

  /// Methods retried without opting in. Anything else needs `retry: true`.
  final Set<String> defaultMethods;

  /// Delay before retry [retry] (0-based): `min(maxDelay, baseDelay × 2ⁿ)`
  /// scaled by a jitter factor in [0.5, 1.0] from [random] in [0, 1).
  Duration backoff(int retry, double random) {
    final exponential = baseDelay * pow(2, retry);
    final capped = exponential > maxDelay ? maxDelay : exponential;
    return capped * (0.5 + random * 0.5);
  }
}

/// Retries safe requests that failed for transient reasons.
///
/// * Failures: connection errors, connect/send/receive timeouts, and
///   responses with a status in [RetryPolicy.retryStatuses]. Nothing else.
/// * Requests: [RetryPolicy.defaultMethods] (GET, HEAD) unless the request
///   sets [retryKey] in `Options.extra` (`BaseApi`'s `retry:` parameter);
///   never `FormData` bodies or `ResponseType.stream` (SSE).
/// * Waits [RetryPolicy.backoff], or a `Retry-After` header within
///   [RetryPolicy.maxDelay]; a longer `Retry-After` gives up at once.
/// * Fails fast while [isOnline] reports offline, and stops if the request
///   was cancelled during the wait.
///
/// Sits after `AuthInterceptor` and before `ErrorInterceptor`: a retry goes
/// through [Dio.fetch], so the current token is attached again.
class RetryInterceptor extends Interceptor {
  RetryInterceptor({
    required Dio dio,
    RetryPolicy policy = const RetryPolicy(),
    Future<bool> Function()? isOnline,
    Future<void> Function(Duration)? delay,
    Random? random,
  }) : _dio = dio,
       _policy = policy,
       _isOnline = isOnline ?? _alwaysOnline,
       _delay = delay ?? Future<void>.delayed,
       _random = random ?? Random();

  static const String retryKey = 'bedrock.retry';
  static const String attemptKey = 'bedrock.retryAttempt';

  /// `Options.extra` for a per-request override; `null` follows the policy.
  static Map<String, dynamic>? extraFor(bool? retry) =>
      retry == null ? null : {retryKey: retry};

  static Future<bool> _alwaysOnline() async => true;

  final Dio _dio;
  final RetryPolicy _policy;
  final Future<bool> Function() _isOnline;
  final Future<void> Function(Duration) _delay;
  final Random _random;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    final attempt = options.extra[attemptKey] as int? ?? 0;
    if (attempt >= _policy.maxRetries ||
        !_isRetryableRequest(options) ||
        !_isRetryableFailure(err)) {
      handler.next(err);
      return;
    }

    final wait = _waitFor(err, attempt);
    if (wait == null || !await _safeIsOnline()) {
      handler.next(err);
      return;
    }

    await _delay(wait);
    final cancelToken = options.cancelToken;
    if (cancelToken != null && cancelToken.isCancelled) {
      handler.next(
        DioException.requestCancelled(
          requestOptions: options,
          reason: cancelToken.cancelError?.error,
        ),
      );
      return;
    }

    options.extra[attemptKey] = attempt + 1;
    try {
      handler.resolve(await _dio.fetch<dynamic>(options));
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  bool _isRetryableRequest(RequestOptions options) {
    if (options.data is FormData) return false;
    if (options.responseType == ResponseType.stream) return false;
    final override = options.extra[retryKey];
    if (override is bool) return override;
    return _policy.defaultMethods.contains(options.method.toUpperCase());
  }

  bool _isRetryableFailure(DioException err) => switch (err.type) {
    DioExceptionType.connectionError ||
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout => true,
    DioExceptionType.badResponse => _policy.retryStatuses.contains(
      err.response?.statusCode,
    ),
    _ => false,
  };

  /// The wait before the next attempt, or `null` to stop retrying.
  Duration? _waitFor(DioException err, int attempt) {
    final header = err.response?.headers.value('retry-after');
    if (header != null) {
      final retryAfter = _parseRetryAfter(header.trim());
      if (retryAfter != null) {
        return retryAfter > _policy.maxDelay ? null : retryAfter;
      }
    }
    return _policy.backoff(attempt, _random.nextDouble());
  }

  static Duration? _parseRetryAfter(String value) {
    final seconds = int.tryParse(value);
    if (seconds != null) return Duration(seconds: max(0, seconds));
    try {
      final until = HttpDate.parse(value).difference(DateTime.now());
      return until.isNegative ? Duration.zero : until;
    } on FormatException {
      return null;
    } on HttpException {
      return null;
    }
  }

  Future<bool> _safeIsOnline() async {
    try {
      return await _isOnline();
    } on Object {
      return true;
    }
  }
}
```

Notes: `HttpDate.parse` throws `HttpException` on bad input. `Duration * pow(2, retry)` needs a `num`; `pow` returns `num`, which `Duration.operator *` accepts.

- [ ] **Step 4: Wire it into `buildDio`**

`lib/core/network/dio_client.dart`:

```dart
/// Interceptor order matters:
/// 1. [AuthInterceptor] — injects the bearer token.
/// 2. [RetryInterceptor] — retries transient failures of safe requests; a
///    retry re-enters the chain, so the current token is attached again.
/// 3. [ErrorInterceptor] — normalises [DioException] into typed AppExceptions.
/// 4. logging — records the (possibly normalised) outcome last.
Dio buildDio({
  required Env env,
  required SessionManager sessionManager,
  required AppLogger logger,
  HttpClientAdapter? adapter,
  Future<bool> Function()? isOnline,
}) {
  ...
  dio.interceptors.addAll([
    AuthInterceptor(sessionManager: sessionManager),
    RetryInterceptor(dio: dio, isOnline: isOnline),
    ErrorInterceptor(),
    buildLoggingInterceptor(talker: logger.talker, enabled: env.enableLogging),
  ]);
```

(Keep the existing `baseOptions`/`adapter` lines; add the import of `retry_interceptor.dart`.)

`lib/core/di/injector.dart`, in the `buildDio(` call add:

```dart
        isOnline: getIt<ConnectivityService>().isOnline,
```

- [ ] **Step 5: Add `retry` to `BaseApi`**

Import `retry_interceptor.dart` in `lib/core/network/base_api.dart`. For each of `get`, `post`, `put`, `delete`: add a named parameter `bool? retry,` after `headers`, documented once on `get`:

```dart
  /// [retry] overrides the retry policy for this call: `true` opts a
  /// non-GET request into retries (only for endpoints that are safe to
  /// repeat), `false` opts a GET out, `null` follows the policy.
```

and change each `options: Options(headers: headers)` in those four methods to:

```dart
      options: Options(
        headers: headers,
        extra: RetryInterceptor.extraFor(retry),
      ),
```

Do not change `getBytes`, `postMultipart`, `putMultipart`, `sse`, `sseEvents`.

- [ ] **Step 6: Run tests**

```bash
flutter test --no-pub test/core/network test/app/composition
dart run tool/check_architecture.dart
```

Expected: all pass, including the existing `base_api_test.dart` (its mocks match `options: any(named: 'options')`).

- [ ] **Step 7: Format, analyze, commit**

```bash
dart format lib/core/network lib/core/di/injector.dart test/core/network/retry_interceptor_test.dart
flutter analyze --fatal-infos --fatal-warnings
git add lib/core/network lib/core/di/injector.dart test/core/network/retry_interceptor_test.dart
git commit -m "feat(network): retry transient failures of safe requests with capped backoff

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 8: Docs, changelog, roadmap and full verification

**Files:**
- Create: `docs/error-handling-and-logging.md`
- Modify: `docs/README.md`, `docs/networking-and-api.md`, `docs/optional-capabilities.md`, `docs/core-infrastructure.md`, `docs/react-bedrock-parity.md`, `docs/component-inventory.md`, `CHANGELOG.md`, `docs/superpowers/2026-12-01-react-gap-roadmap.md`

- [ ] **Step 1: Write `docs/error-handling-and-logging.md`**

```markdown
# Error handling and logging

How Flutter Bedrock reports failures to the user and to you, without leaking secrets.

## The log pipeline

Every log goes through `AppLogger` (`lib/core/logging/app_logger.dart`):

1. The message, the optional `context` map and any error are **redacted once** (`Redactor`).
2. The redacted text goes to Talker, so the in-app log viewer never shows a secret.
3. The same data, as a `LogEntry`, goes to every registered `LogTransport` at or above its `minLevel`.

    logger.info('Loaded items', context: {'count': items.length});
    logger.error('Save failed', error: e, stackTrace: st, context: {'id': id});
    logger.handle(e, st, message: 'Unexpected');

The same error object reported twice (for example by `FlutterError.onError` and the zone) is sent once; a later report at a higher level still goes through. A transport that throws is isolated from the others.

The Dio and Riverpod Talker integrations write to Talker directly and do not reach transports. The Dio logger already hides `Authorization`, `Cookie`, `Set-Cookie` and `X-Api-Key` and never logs bodies. The push service logs notification payloads, which carry no credentials.

## Redaction rules

- **Keys:** a map value is replaced with `[REDACTED]` when its key, lower-cased with non-alphanumerics removed, contains `password`, `token`, `authorization`, `cookie`, `secret` or `apikey`.
- **Text:** `Bearer …` / `Basic …` credentials, JWT-shaped strings, cookie headers, and `key=value`, `key: value`, `"key": "value"` pairs with a sensitive key.
- Cycles become `[Circular]`, nesting beyond 8 levels `[Truncated]`, anything that cannot be processed `[unredactable]`.

Add project-specific keys by constructing the logger with `AppLogger(redactor: const Redactor(extraKeys: ['national_id']))` in `lib/core/di/injector.dart`.

## Crash reporting

No SDK ships. To add one:

1. Set `ENABLE_CRASH_REPORTING=true` in the flavor's `.env`.
2. Add the SDK to `pubspec.yaml` with an exact version.
3. Initialise it and return its transport from `buildCrashTransports` in `lib/app/composition/crash_reporting.dart`. The function only runs when the flag is on, so the SDK never starts while disabled.

### Sentry

    // pubspec: sentry_flutter: <exact version>
    Future<List<LogTransport>> buildCrashTransports(Env env) async {
      await SentryFlutter.init((options) {
        options.dsn = const String.fromEnvironment('SENTRY_DSN');
        options.environment = env.flavor.name;
        options.sendDefaultPii = false;
      });
      return [SentryTransport()];
    }

    class SentryTransport implements LogTransport {
      @override
      LogLevel get minLevel => LogLevel.info;

      @override
      void log(LogEntry entry) {
        if (entry.level == LogLevel.error && entry.errorType != null) {
          unawaited(Sentry.captureException(
            RedactedError(entry.errorType!, entry.errorMessage ?? ''),
            stackTrace: entry.stackTrace,
            withScope: (scope) => scope.setContexts('log', {
              'message': entry.message,
              ...entry.context,
            }),
          ));
        } else {
          unawaited(Sentry.addBreadcrumb(Breadcrumb(
            message: entry.message,
            data: entry.context,
            level: entry.level == LogLevel.warning
                ? SentryLevel.warning
                : SentryLevel.info,
          )));
        }
      }
    }

### Firebase Crashlytics

Firebase is initialised in `bootstrap.dart` only when push is enabled, so initialise it here if needed.

    // pubspec: firebase_crashlytics: <exact version>
    Future<List<LogTransport>> buildCrashTransports(Env env) async {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp();
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
      return [CrashlyticsTransport()];
    }

    class CrashlyticsTransport implements LogTransport {
      @override
      LogLevel get minLevel => LogLevel.info;

      @override
      void log(LogEntry entry) {
        final crashlytics = FirebaseCrashlytics.instance;
        if (entry.level == LogLevel.error && entry.errorType != null) {
          unawaited(crashlytics.recordError(
            RedactedError(entry.errorType!, entry.errorMessage ?? ''),
            entry.stackTrace,
            reason: entry.message,
          ));
        } else {
          unawaited(crashlytics.log('${entry.level.name}: ${entry.message}'));
        }
      }
    }

Both need their native setup (dSYM upload for iOS, the Crashlytics Gradle plugin for Android); follow the SDK's own guide.

## Build errors

In release and profile builds a widget that throws while building is replaced by `AppBuildErrorView`: a calm, localized message with no error details (the error is already logged). In a small slot, such as a list row, it shows only an icon. Debug builds keep Flutter's detailed red screen. Installed by `installErrorWidgetBuilder(verbose: kDebugMode)` in `bootstrap.dart`.

## Offline

`connectivity_plus` reports whether a network interface is up. `onlineStatusProvider` turns that into `true`/`false`, waiting 2 seconds before reporting offline (Android briefly drops the network during a Wi-Fi ↔ mobile handoff) and reporting online at once.

Every `AppScaffold` shows `AppOfflineBanner` under the app bar while offline. Opt out with `AppScaffold(showOfflineBanner: false)`. To refresh when the connection returns:

    ref.listen(onlineStatusProvider, (previous, next) {
      if (previous?.value == false && next.value == true) {
        ref.invalidate(itemsControllerProvider);
      }
    });

Wi-Fi without internet still reads as online; requests then fail with `NetworkException` as before.

## Retries

`RetryInterceptor` retries a request at most twice when it fails with a connection error, a timeout, or a 502/503/504 response. The wait is 400 ms × 2ⁿ (capped at 4 s) with jitter; a `Retry-After` header of 4 s or less is honoured and a longer one stops retrying. Requests are not retried while offline or after they are cancelled.

Only `GET` and `HEAD` retry by default. Opt another call in only when the endpoint is safe to repeat (idempotent `PUT`/`DELETE`, or a `POST` with an idempotency key):

    await api.put('/items/$id', data: body, parser: Item.fromJson, retry: true);

Opt a `GET` out with `retry: false`. Uploads (`postMultipart`, `putMultipart`) and SSE streams are never retried.
```

(In the real file, the indented code blocks above become fenced ```dart blocks; they are indented here only because this plan is itself inside a fence.)

- [ ] **Step 2: Index and cross-links**

- `docs/README.md` "Architecture and services": add `- [Error handling and logging](error-handling-and-logging.md)` after `Networking and API`.
- `docs/networking-and-api.md`: add a short "Retries and offline" paragraph linking to `error-handling-and-logging.md#retries`.
- `docs/optional-capabilities.md`: add a table row `| Crash reporting | Pick an SDK, add it pinned, return its transport from buildCrashTransports ([guide](error-handling-and-logging.md#crash-reporting)) | The SDK package, its native setup and the transport |`.
- `docs/core-infrastructure.md`: in the logging section, mention redaction and transports with a link.
- `docs/component-inventory.md`: Feedback row add `AppOfflineBanner`; Infrastructure row add `AppBuildErrorView (release build-error fallback)`.
- `docs/react-bedrock-parity.md`: change the "Error reporting" row to `| Error reporting | Redacting AppLogger with pluggable LogTransport, opt-in via ENABLE_CRASH_REPORTING; Sentry/Crashlytics examples ([guide](error-handling-and-logging.md)) | 2/10, resilience |` and add rows `| Error boundary | Release ErrorWidget.builder → AppBuildErrorView | resilience |`, `| Offline banner | connectivity_plus → onlineStatusProvider → AppOfflineBanner in AppScaffold | resilience |`, `| Query retry | Dio RetryInterceptor for GET/HEAD, opt-in elsewhere | resilience |`.

- [ ] **Step 3: CHANGELOG entry**

At the top of `CHANGELOG.md` (below the intro), using `TZ=Asia/Kuala_Lumpur date +%F` for the date:

```markdown
## <KL date> — Resilience

- `AppLogger` redacts secrets (keys, bearer tokens, JWTs, sensitive `key=value` pairs) before anything reaches Talker, and forwards redacted entries to pluggable `LogTransport`s. `ENABLE_CRASH_REPORTING` (off by default) gates a single registration point; Sentry and Crashlytics examples are in `docs/error-handling-and-logging.md`.
- Release builds show a localized `AppBuildErrorView` instead of Flutter's grey error box.
- An offline banner in `AppScaffold`, driven by `connectivity_plus` 7.3.2 with a 2-second grace period.
- A Dio `RetryInterceptor` retries GET/HEAD (and opted-in calls) on connection errors, timeouts and 502/503/504, at most twice with capped, jittered backoff.
- Breaking for custom code: `AppLogger.error` takes `error`/`stackTrace` as named parameters, and `AppLogger.handle`'s message is now `message:`.
```

- [ ] **Step 4: Roadmap**

In `docs/superpowers/2026-12-01-react-gap-roadmap.md`: set the header status line to "sub-projects 1-2 done"; set the Status log row for 2 to `| 2 | Resilience | Done | [spec](specs/2026-12-02-resilience-design.md) | [plan](plans/2026-12-02-resilience.md) | <KL date> |`; add a Carry-forward entry:

```markdown
- **Sub-project 2 (<KL date>):**
  - **Logging.** `AppLogger` redacts via `Redactor` and fans out to `LogTransport`s; `error`/`handle` take named `error`/`stackTrace`/`message`/`context`. Crash SDKs plug in at `buildCrashTransports` behind `ENABLE_CRASH_REPORTING`. Dio/Riverpod Talker logs do not reach transports.
  - **Offline.** `onlineStatusProvider` (2 s offline grace) → `OnlineStatusScope` in `app.dart` → `AppOfflineBanner` in `AppScaffold` (`showOfflineBanner`). Sub-project 3 can refresh lists on reconnect with `ref.listen(onlineStatusProvider, …)`.
  - **Retry.** `RetryInterceptor` between auth and error mapping; `BaseApi` verbs take `retry:`. Sub-project 3's list-controller standard should not add its own retry on top (Riverpod 3's provider retry is already disabled in the generator template).
  - Also recorded on 2026-12-02: `main` CI was red after PR #2 because the Build Android job ran out of runner disk; fixed in PR #3 (`.github/actions/free-disk-space`).
  - Deferred: network breadcrumbs for transports; reachability (Wi-Fi without internet); a maintenance screen for `MaintenanceException`.
```

- [ ] **Step 5: Full verification**

```bash
flutter gen-l10n && git status --short lib/l10n        # expect no changes
flutter analyze --fatal-infos --fatal-warnings          # expect only the known unnecessary_import info
flutter test --no-pub                                    # full suite
dart run tool/check_architecture.dart
dart run tool/check_native_config.dart
dart run tool/check_design_tokens.dart
dart run tool/check_material_icons.dart
dart run tool/verify_generators.dart
dart format --output=none --set-exit-if-changed $(git diff --name-only main -- '*.dart')
git diff main --stat -- pubspec.lock                     # only the Task 5 additions
```

Expected: every command succeeds. `verify_generators` proves generated features (which use `AppScaffold`) still pass analyze and tests with the banner. Record anything not verifiable locally (iOS Swift package build of `connectivity_plus`) for the PR description; CI "Build iOS" covers it.

- [ ] **Step 6: Commit**

```bash
git add docs CHANGELOG.md
git commit -m "docs: error handling and logging guide; resilience changelog and roadmap

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

- [ ] **Step 7: Hand back**

Report the verification output and stop. Pushing `feat/resilience` and opening the PR need the owner's go-ahead.
