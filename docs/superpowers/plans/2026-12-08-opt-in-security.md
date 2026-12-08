# Opt-in security Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Ship two opt-in protections: an app-wide privacy screen that hides content in the app switcher, and leaf-SPKI certificate pinning that rejects a mismatching server before any request bytes are sent.

**Architecture:** Pinning is a `dart:io` `HttpOverrides` whose `HttpClient.connectionFactory` opens the TLS socket itself and checks the leaf's SPKI hash before handing the socket to `HttpClient`, so Dio, the reachability probe and `NetworkImage` are all covered. A mismatch becomes a new `CertificatePinningException`. The privacy screen asks the platform over a method channel (Android 13+ `setRecentsScreenshotEnabled(false)`, an iOS cover view on scene deactivation) and falls back to a Flutter overlay on Android 24-32.

**Tech Stack:** Flutter 3.44.6 / Dart 3.12.2, Dio 5, Riverpod 3, GetIt, `crypto` ^3.0.6, Kotlin (MainActivity), Swift (AppDelegate).

**Spec:** `docs/superpowers/specs/2026-12-08-opt-in-security-design.md` (read it first; this plan argues from it).

## Global Constraints

- Both flags default `false` (`ENABLE_PRIVACY_SCREEN`, `ENABLE_CERT_PINNING`); `.env.dev` sets `ENABLE_PRIVACY_SCREEN=true`; pinning is off in every `.env.*` file.
- Nothing initializes while a flag is off: no channel call, `HttpOverrides.global` untouched, `CERT_PINS`/`CERT_PINS_EXPIRE` not parsed.
- `CERT_PINS` format `host:pin,pin;host:pin,pin`; each pin is base64 of 32 bytes; at least 2 distinct pins per host; hosts exact, case-insensitive.
- `CERT_PINS_EXPIRE` is `YYYY-MM-DD`; from 00:00 Kuala Lumpur time (UTC+8, no DST) on that date pins are not enforced.
- No new packages. `crypto` moves from `dev_dependencies` to `dependencies` (same constraint `^3.0.6`).
- Core must not import features/demo/catalog (`dart run tool/check_architecture.dart`).
- User-facing strings in en, ms and zh ARBs; run `flutter gen-l10n`. On Windows, if `lib/l10n/generated/*.dart` shows CRLF-only changes, restore them with `git checkout -- lib/l10n/generated`.
- Commits are Conventional Commits and end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Commit with `git -c core.hooksPath=.githooks commit ...` (hooks are not installed in this checkout).
- Never log request bodies, tokens or expected pins; a mismatch log carries the host and the received hash only.
- Before each commit: `dart format lib test tool integration_test test_driver` and `flutter analyze --fatal-infos --fatal-warnings` on the touched files must be clean.
- Run tests with `flutter test --no-pub <paths>`.

## File map

| File | Task | Responsibility |
| --- | --- | --- |
| `lib/core/security/pinning/pin_set.dart` (new) | 1 | Parse and query `CERT_PINS` / `CERT_PINS_EXPIRE` |
| `lib/core/config/app_capabilities.dart`, `lib/core/config/env.dart` | 1 | Flags, `Env.certPins`, validation |
| `.env.dev`, `.env.staging`, `.env.prod`, `.env.example` | 1 | New keys |
| `lib/core/security/pinning/leaf_spki.dart` (new) | 2 | DER walk to SPKI, SHA-256 base64 |
| `test/fixtures/tls/*` (new), `test/support/tls_fixtures.dart` (new) | 2 | Test certificates, keys, a local HTTPS server |
| `pubspec.yaml` | 2 | `crypto` to `dependencies` |
| `lib/core/security/pinning/certificate_pin_mismatch.dart` (new) | 3 | The socket-level error |
| `lib/core/security/pinning/pinning_http_overrides.dart` (new) | 3 | The pinning `connectionFactory` |
| `lib/core/error/app_exception.dart`, `lib/core/error/error_mapper.dart` | 4 | `CertificatePinningException` and its mapping |
| `lib/core/network/interceptors/retry_interceptor.dart`, `.../reachability_interceptor.dart`, `lib/core/network/connectivity/http_reachability_probe.dart`, `lib/core/session/session_refresher.dart` | 4 | Pin failures are not retried, not "offline", do not end the session |
| `lib/l10n/app_{en,ms,zh}.arb`, `lib/shared/widgets/states/app_error_view.dart` | 4 | `errorInsecureConnection` |
| `lib/core/security/privacy_screen/privacy_screen.dart`, `privacy_overlay.dart` (new) | 5 | Mode, channel call, Flutter fallback cover |
| `lib/core/di/providers.dart`, `lib/app/app.dart` | 5 | `privacyScreenModeProvider`; overlay in the app builder |
| `lib/app/composition/security_composition.dart` (new), `lib/bootstrap.dart`, `integration_test/bedrock_test.dart` | 6 | Install pinning, enable the privacy screen |
| `android/app/src/main/kotlin/com/example/flutterbedrock/MainActivity.kt`, `ios/Runner/AppDelegate.swift` | 7 | Native privacy screen |
| `docs/security.md`, `docs/optional-capabilities.md`, `docs/error-handling-and-logging.md`, `docs/testing.md`, `README.md`, `CHANGELOG.md`, roadmap | 8 | Docs |

---

### Task 1: Config — flags, `PinSet`, `Env` validation

**Files:**
- Create: `lib/core/security/pinning/pin_set.dart`
- Modify: `lib/core/config/app_capabilities.dart`, `lib/core/config/env.dart`
- Modify: `.env.dev`, `.env.staging`, `.env.prod`, `.env.example`
- Test: `test/core/security/pinning/pin_set_test.dart` (new), `test/core/config/env_test.dart`

**Interfaces:**
- Produces: `class PinSet { PinSet(Map<String, Set<String>> pinsByHost, {DateTime? expiresOn}); factory PinSet.parse(String pins, String expire); final DateTime? expiresOn; Iterable<String> get hosts; Set<String>? pinsFor(String host); bool isExpired(DateTime now); }`
- Produces: `AppCapabilities.privacyScreen`, `AppCapabilities.certPinning` (both `bool`, default `false`); `Env.certPins` (`PinSet?`, non-null only when `capabilities.certPinning`).

- [ ] **Step 1: Write the failing `PinSet` tests**

Create `test/core/security/pinning/pin_set_test.dart`:

```dart
import 'package:flutter_bedrock/core/security/pinning/pin_set.dart';
import 'package:flutter_test/flutter_test.dart';

const _p1 = 'hDNM8RXZ7xilMRfAZ34r1/WxY2uzAifxPUdrARDnEoc=';
const _p2 = 'r2H+ZgB7eC4qvLPOCJe1Mi5pHS6jFkrmTm3Az9wK4Jw=';

void main() {
  test('parses hosts and pins, trimming whitespace and lower-casing hosts', () {
    final pins = PinSet.parse(
      ' API.example.com : $_p1 , $_p2 ; cdn.example.com:$_p2,$_p1 ; ',
      '',
    );
    expect(pins.hosts, unorderedEquals(['api.example.com', 'cdn.example.com']));
    expect(pins.pinsFor('api.example.com'), {_p1, _p2});
    expect(pins.pinsFor('Api.Example.COM'), {_p1, _p2});
    expect(pins.pinsFor('other.example.com'), isNull);
    expect(pins.expiresOn, isNull);
  });

  for (final (label, raw) in [
    ('empty', ''),
    ('only separators', ' ; ; '),
    ('no host', ':$_p1,$_p2'),
    ('no colon', 'api.example.com'),
    ('one pin', 'api.example.com:$_p1'),
    ('a repeated pin counts once', 'api.example.com:$_p1,$_p1'),
    ('not base64', 'api.example.com:$_p1,not*base64'),
    ('wrong length', 'api.example.com:$_p1,AAAAAAAAAAAAAAAAAAAAAA=='),
    ('host twice', 'a.com:$_p1,$_p2;A.com:$_p1,$_p2'),
  ]) {
    test('rejects CERT_PINS: $label', () {
      expect(() => PinSet.parse(raw, ''), throwsFormatException);
    });
  }

  test('parses CERT_PINS_EXPIRE and rejects bad dates', () {
    expect(
      PinSet.parse('a.com:$_p1,$_p2', '2027-01-01').expiresOn,
      DateTime.utc(2027),
    );
    for (final bad in ['2027-02-30', '27-01-01', '2027/01/01', 'soon']) {
      expect(
        () => PinSet.parse('a.com:$_p1,$_p2', bad),
        throwsFormatException,
        reason: bad,
      );
    }
  });

  test('expires from 00:00 Kuala Lumpur time on the expiry date', () {
    final pins = PinSet.parse('a.com:$_p1,$_p2', '2027-01-01');
    // 15:59 UTC on 31 Dec is 23:59 in Kuala Lumpur.
    expect(pins.isExpired(DateTime.utc(2026, 12, 31, 15, 59)), isFalse);
    // 16:00 UTC on 31 Dec is 00:00 on 1 Jan in Kuala Lumpur.
    expect(pins.isExpired(DateTime.utc(2026, 12, 31, 16)), isTrue);
    expect(pins.isExpired(DateTime.utc(2030)), isTrue);
  });

  test('without an expiry date pins never expire', () {
    final pins = PinSet.parse('a.com:$_p1,$_p2', ' ');
    expect(pins.isExpired(DateTime.utc(2100)), isFalse);
  });
}
```

- [ ] **Step 2: Run it to verify it fails**

Run: `flutter test --no-pub test/core/security/pinning/pin_set_test.dart`
Expected: FAIL (compile error: `pin_set.dart` does not exist).

- [ ] **Step 3: Implement `PinSet`**

Create `lib/core/security/pinning/pin_set.dart`:

```dart
import 'dart:convert';

/// Certificate pins (docs/security.md#certificate-pinning): for each host,
/// the base64 SHA-256 hashes of the leaf certificate's SubjectPublicKeyInfo.
///
/// Read from `CERT_PINS` (`host:pin,pin;host:pin,pin`) and
/// `CERT_PINS_EXPIRE` (`YYYY-MM-DD`, empty = never) by `Env`, and only while
/// `ENABLE_CERT_PINNING` is on.
class PinSet {
  PinSet(Map<String, Set<String>> pinsByHost, {this.expiresOn})
    : _pins = {
        for (final entry in pinsByHost.entries)
          entry.key.toLowerCase(): Set.unmodifiable(entry.value),
      };

  factory PinSet.parse(String pins, String expire) {
    final byHost = <String, Set<String>>{};
    for (final rawEntry in pins.split(';')) {
      final entry = rawEntry.trim();
      if (entry.isEmpty) continue;
      final colon = entry.indexOf(':');
      final host = colon < 0 ? '' : entry.substring(0, colon).trim();
      if (host.isEmpty) {
        throw const FormatException(
          'CERT_PINS entries must look like host:pin,pin',
        );
      }
      final key = host.toLowerCase();
      if (byHost.containsKey(key)) {
        throw FormatException('CERT_PINS lists $key twice');
      }
      final hostPins = <String>{};
      for (final rawPin in entry.substring(colon + 1).split(',')) {
        final pin = rawPin.trim();
        if (pin.isEmpty) continue;
        if (_decodedLength(pin) != 32) {
          throw FormatException(
            'CERT_PINS: each pin for $key must be the base64 SHA-256 hash '
            'of a public key (32 bytes)',
          );
        }
        hostPins.add(pin);
      }
      if (hostPins.length < 2) {
        throw FormatException(
          'CERT_PINS: $key needs at least 2 different pins '
          '(the current key and a backup key)',
        );
      }
      byHost[key] = hostPins;
    }
    if (byHost.isEmpty) {
      throw const FormatException(
        'CERT_PINS must list at least one host while ENABLE_CERT_PINNING is on',
      );
    }
    return PinSet(byHost, expiresOn: _parseDate(expire));
  }

  final Map<String, Set<String>> _pins;

  /// The first day pins are no longer enforced (a UTC date; compared with the
  /// Kuala Lumpur calendar date). `null` = enforced forever.
  final DateTime? expiresOn;

  Iterable<String> get hosts => _pins.keys;

  /// The pins for [host] (case-insensitive), or `null` when it is not pinned.
  Set<String>? pinsFor(String host) => _pins[host.toLowerCase()];

  /// Whether [now] is on or after [expiresOn] in Kuala Lumpur (UTC+8, no
  /// daylight saving).
  bool isExpired(DateTime now) {
    final expires = expiresOn;
    if (expires == null) return false;
    final kl = now.toUtc().add(const Duration(hours: 8));
    final today = DateTime.utc(kl.year, kl.month, kl.day);
    return !today.isBefore(expires);
  }

  static int _decodedLength(String pin) {
    try {
      return base64.decode(pin).length;
    } on FormatException {
      return -1;
    }
  }

  static DateTime? _parseDate(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value);
    if (match != null) {
      final year = int.parse(match[1]!);
      final month = int.parse(match[2]!);
      final day = int.parse(match[3]!);
      final date = DateTime.utc(year, month, day);
      if (date.year == year && date.month == month && date.day == day) {
        return date;
      }
    }
    throw const FormatException('CERT_PINS_EXPIRE must be a YYYY-MM-DD date');
  }
}
```

- [ ] **Step 4: Run the `PinSet` tests**

Run: `flutter test --no-pub test/core/security/pinning/pin_set_test.dart`
Expected: PASS.

- [ ] **Step 5: Write the failing `Env` tests**

Append inside `main()` of `test/core/config/env_test.dart` (add `import 'package:flutter_bedrock/core/security/pinning/pin_set.dart';` only if the analyzer needs it):

```dart
  group('opt-in security', () {
    const p1 = 'hDNM8RXZ7xilMRfAZ34r1/WxY2uzAifxPUdrARDnEoc=';
    const p2 = 'r2H+ZgB7eC4qvLPOCJe1Mi5pHS6jFkrmTm3Az9wK4Jw=';
    Map<String, String> remote(Map<String, String> extra) => {
      'API_MODE': 'remote',
      'API_BASE_URL': 'https://api.example.com/v1',
      ...extra,
    };

    test('both flags are off by default and pins are not parsed', () {
      final env = Env.fromMap(Flavor.dev, const {
        'CERT_PINS': 'junk',
        'CERT_PINS_EXPIRE': 'junk',
      });
      expect(env.capabilities.privacyScreen, isFalse);
      expect(env.capabilities.certPinning, isFalse);
      expect(env.certPins, isNull);
    });

    test('ENABLE_PRIVACY_SCREEN is parsed strictly', () {
      expect(
        Env.fromMap(Flavor.dev, const {
          'ENABLE_PRIVACY_SCREEN': 'true',
        }).capabilities.privacyScreen,
        isTrue,
      );
      expect(
        () => Env.fromMap(Flavor.dev, const {'ENABLE_PRIVACY_SCREEN': 'yes'}),
        throwsFormatException,
      );
    });

    test('pinning on exposes the parsed pins', () {
      final env = Env.fromMap(
        Flavor.staging,
        remote({
          'ENABLE_CERT_PINNING': 'true',
          'CERT_PINS': 'api.example.com:$p1,$p2',
          'CERT_PINS_EXPIRE': '2027-06-30',
        }),
      );
      expect(env.capabilities.certPinning, isTrue);
      expect(env.certPins!.pinsFor('api.example.com'), {p1, p2});
      expect(env.certPins!.expiresOn, DateTime.utc(2027, 6, 30));
    });

    test('pinning on rejects bad pins', () {
      expect(
        () => Env.fromMap(
          Flavor.staging,
          remote({
            'ENABLE_CERT_PINNING': 'true',
            'CERT_PINS': 'api.example.com:$p1',
          }),
        ),
        throwsFormatException,
      );
      expect(
        () => Env.fromMap(
          Flavor.staging,
          remote({'ENABLE_CERT_PINNING': 'true'}),
        ),
        throwsFormatException,
      );
    });

    test('remote mode requires the API host to be pinned', () {
      expect(
        () => Env.fromMap(
          Flavor.staging,
          remote({
            'ENABLE_CERT_PINNING': 'true',
            'CERT_PINS': 'cdn.example.com:$p1,$p2',
          }),
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('api.example.com'),
          ),
        ),
      );
    });

    test('mock mode does not require the API host to be pinned', () {
      final env = Env.fromMap(Flavor.dev, {
        'ENABLE_CERT_PINNING': 'true',
        'CERT_PINS': 'cdn.example.com:$p1,$p2',
      });
      expect(env.certPins!.pinsFor('cdn.example.com'), isNotNull);
    });

    test('pinning on rejects a bad expiry date', () {
      expect(
        () => Env.fromMap(
          Flavor.staging,
          remote({
            'ENABLE_CERT_PINNING': 'true',
            'CERT_PINS': 'api.example.com:$p1,$p2',
            'CERT_PINS_EXPIRE': '2027-13-01',
          }),
        ),
        throwsFormatException,
      );
    });
  });
```

- [ ] **Step 6: Run them to verify they fail**

Run: `flutter test --no-pub test/core/config/env_test.dart`
Expected: FAIL (compile errors: `privacyScreen`, `certPinning`, `certPins` undefined).

- [ ] **Step 7: Add the capabilities**

In `lib/core/config/app_capabilities.dart`, add constructor parameters after `this.inAppReview = false,`:

```dart
    this.privacyScreen = false,
    this.certPinning = false,
```

and fields after `final bool inAppReview;`:

```dart

  /// Hides app content in the app switcher (lib/core/security/privacy_screen,
  /// docs/security.md#privacy-screen). Off: no platform channel call and no
  /// overlay in the widget tree.
  final bool privacyScreen;

  /// Checks pinned hosts' leaf public keys before any request bytes are sent
  /// (lib/core/security/pinning, docs/security.md#certificate-pinning).
  /// Off: `CERT_PINS` is not parsed and `HttpOverrides.global` is untouched.
  final bool certPinning;
```

- [ ] **Step 8: Parse and validate in `Env`**

In `lib/core/config/env.dart`:

1. Add `import 'package:flutter_bedrock/core/security/pinning/pin_set.dart';`.
2. Add `this.certPins,` to the `Env._({...})` parameter list after `this.reviewCooldownDays = 90,`.
3. In `Env.fromMap`, before `final env = Env._(`, add:

```dart
    final certPinning = flag('ENABLE_CERT_PINNING', fallback: false);
    // Parsed only while pinning is on, so a placeholder never blocks startup.
    final certPins = certPinning
        ? PinSet.parse(
            values['CERT_PINS'] ?? '',
            values['CERT_PINS_EXPIRE'] ?? '',
          )
        : null;
```

4. In the `Env._(` call add `certPins: certPins,` after `reviewCooldownDays: ...,`, and in `AppCapabilities(` add after `inAppReview: ...,`:

```dart
        privacyScreen: flag('ENABLE_PRIVACY_SCREEN', fallback: false),
        certPinning: certPinning,
```

5. Add the field after `final int reviewCooldownDays;`:

```dart

  /// Certificate pins (`CERT_PINS`, `CERT_PINS_EXPIRE`); `null` unless
  /// `ENABLE_CERT_PINNING` is on (docs/security.md#certificate-pinning).
  final PinSet? certPins;
```

6. At the end of `validate()`, after the production HTTPS check, add:

```dart
    final pins = certPins;
    if (pins != null &&
        apiMode == ApiMode.remote &&
        pins.pinsFor(uri.host) == null) {
      throw FormatException(
        'CERT_PINS must include the API_BASE_URL host (${uri.host}) '
        'while ENABLE_CERT_PINNING is on',
      );
    }
```

- [ ] **Step 9: Add the keys to every env file**

Insert this block directly above the final `ENABLE_LOGGING=` line of `.env.staging`, `.env.prod` and `.env.example`:

```
# Opt-in security (docs/security.md).
ENABLE_PRIVACY_SCREEN=false
ENABLE_CERT_PINNING=false
# host:pin,pin;host:pin,pin - base64 SHA-256 of each leaf public key (SPKI),
# at least 2 per host (current + backup). Pins are public, not secrets.
CERT_PINS=
# YYYY-MM-DD (Kuala Lumpur). From this date pins stop being enforced; empty = always.
CERT_PINS_EXPIRE=
```

In `.env.dev` insert the same block but with `ENABLE_PRIVACY_SCREEN=true`.

- [ ] **Step 10: Run the config tests**

Run: `flutter test --no-pub test/core/config test/core/security`
Expected: PASS.

- [ ] **Step 11: Commit**

```bash
git add lib/core/security/pinning/pin_set.dart lib/core/config test/core/config test/core/security .env.dev .env.staging .env.prod .env.example
git -c core.hooksPath=.githooks commit -m "feat: add privacy screen and certificate pinning config" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 2: Leaf SPKI extraction and TLS test fixtures

**Files:**
- Create: `lib/core/security/pinning/leaf_spki.dart`
- Create: `test/fixtures/tls/rsa_cert.pem`, `rsa_key.pem`, `ec_cert.pem`, `ec_key.pem`, `README.md`
- Create: `test/support/tls_fixtures.dart`
- Modify: `pubspec.yaml` (move `crypto`), `pubspec.lock` only if `flutter pub get` rewrites the dependency kind
- Test: `test/core/security/pinning/leaf_spki_test.dart`

**Interfaces:**
- Produces: `List<int> subjectPublicKeyInfo(List<int> certificateDer)` (throws `FormatException` on malformed DER); `String spkiSha256Base64(List<int> certificateDer)`.
- Produces (tests): `const rsaPin`, `const ecPin`, `List<int> certificateDer(String name)`, `SecurityContext clientContextTrusting(String name)`, `class TlsTestServer { static Future<TlsTestServer> start({String name = 'rsa'}); static Future<TlsTestServer> startPlain(); int requests; int get port; Uri uri(String host, {String path = '/', String scheme = 'https'}); Future<void> close(); }`.

- [ ] **Step 1: Copy the fixtures**

The controller generated these with OpenSSL 3.2.3 (self-signed, `CN=localhost`, SAN `DNS:localhost, IP:127.0.0.1`, valid 100 years). Copy them; do NOT regenerate (the expected hashes below belong to these exact keys):

```bash
mkdir -p test/fixtures/tls
cp /c/Users/user/AppData/Local/Temp/claude/s/218491206452/scratchpad/tls/*.pem test/fixtures/tls/
ls test/fixtures/tls
```

Expected: `ec_cert.pem ec_key.pem rsa_cert.pem rsa_key.pem`.

Create `test/fixtures/tls/README.md`:

````markdown
# TLS test fixtures

Self-signed certificates for `localhost` / `127.0.0.1`, used only by the pinning tests. The private keys are test-only and protect nothing.

Generated with OpenSSL 3.2.3:

```bash
openssl req -x509 -newkey rsa:2048 -nodes -keyout rsa_key.pem -out rsa_cert.pem -days 36500 \
  -subj "/CN=localhost" -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout ec_key.pem -out ec_cert.pem -days 36500 \
  -subj "/CN=localhost" -addext "subjectAltName=DNS:localhost,IP:127.0.0.1"
```

Expected SPKI pins (`test/support/tls_fixtures.dart`), computed with:

```bash
openssl x509 -in rsa_cert.pem -pubkey -noout | openssl pkey -pubin -outform der \
  | openssl dgst -sha256 -binary | openssl enc -base64
```

- `rsa_cert.pem`: `hDNM8RXZ7xilMRfAZ34r1/WxY2uzAifxPUdrARDnEoc=`
- `ec_cert.pem`: `r2H+ZgB7eC4qvLPOCJe1Mi5pHS6jFkrmTm3Az9wK4Jw=`

Regenerating changes both pins; update the constants and this file together.
````

- [ ] **Step 2: Add the test helpers**

Create `test/support/tls_fixtures.dart`:

```dart
import 'dart:convert';
import 'dart:io';

/// SPKI pins of the fixtures in test/fixtures/tls (see its README).
const rsaPin = 'hDNM8RXZ7xilMRfAZ34r1/WxY2uzAifxPUdrARDnEoc=';
const ecPin = 'r2H+ZgB7eC4qvLPOCJe1Mi5pHS6jFkrmTm3Az9wK4Jw=';

/// A valid pin that matches neither fixture.
const otherPin = '47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=';

const _dir = 'test/fixtures/tls';

/// The DER bytes of `<name>_cert.pem` (`rsa` or `ec`).
List<int> certificateDer(String name) {
  final pem = File('$_dir/${name}_cert.pem').readAsStringSync();
  final body = pem
      .split(RegExp(r'\r?\n'))
      .where((line) => !line.startsWith('-----'))
      .join()
      .replaceAll(RegExp(r'\s'), '');
  return base64.decode(body);
}

/// A client context that trusts only the `<name>` fixture certificate.
SecurityContext clientContextTrusting(String name) =>
    SecurityContext()..setTrustedCertificates('$_dir/${name}_cert.pem');

/// A local server on 127.0.0.1 that answers every request with `ok` and
/// counts the requests it received.
class TlsTestServer {
  TlsTestServer._(this._server) {
    _server.listen((request) {
      requests++;
      request.response
        ..write('ok')
        ..close();
    });
  }

  /// HTTPS with the `<name>` fixture (`rsa` or `ec`).
  static Future<TlsTestServer> start({String name = 'rsa'}) async {
    final context = SecurityContext()
      ..useCertificateChain('$_dir/${name}_cert.pem')
      ..usePrivateKey('$_dir/${name}_key.pem');
    return TlsTestServer._(
      await HttpServer.bindSecure(InternetAddress.loopbackIPv4, 0, context),
    );
  }

  /// Plain HTTP.
  static Future<TlsTestServer> startPlain() async =>
      TlsTestServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;
  int requests = 0;
  int get port => _server.port;

  Uri uri(String host, {String path = '/', String scheme = 'https'}) =>
      Uri.parse('$scheme://$host:$port$path');

  Future<void> close() => _server.close(force: true);
}
```

- [ ] **Step 3: Write the failing SPKI tests**

Create `test/core/security/pinning/leaf_spki_test.dart`:

```dart
import 'package:flutter_bedrock/core/security/pinning/leaf_spki.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/tls_fixtures.dart';

void main() {
  test('RSA leaf: the SPKI hash matches openssl', () {
    expect(spkiSha256Base64(certificateDer('rsa')), rsaPin);
  });

  test('EC leaf: the SPKI hash matches openssl', () {
    expect(spkiSha256Base64(certificateDer('ec')), ecPin);
  });

  test('the SPKI is a DER SEQUENCE inside the certificate', () {
    final der = certificateDer('ec');
    final spki = subjectPublicKeyInfo(der);
    expect(spki.first, 0x30);
    expect(spki.length, lessThan(der.length));
  });

  test('malformed DER throws FormatException', () {
    expect(() => subjectPublicKeyInfo(const []), throwsFormatException);
    expect(() => subjectPublicKeyInfo(const [0x02, 0x01, 0x00]),
        throwsFormatException);
    final truncated = certificateDer('rsa').sublist(0, 40);
    expect(() => subjectPublicKeyInfo(truncated), throwsFormatException);
  });
}
```

- [ ] **Step 4: Run it to verify it fails**

Run: `flutter test --no-pub test/core/security/pinning/leaf_spki_test.dart`
Expected: FAIL (compile error: `leaf_spki.dart` does not exist).

- [ ] **Step 5: Move `crypto` to `dependencies`**

In `pubspec.yaml`, delete the `  crypto: ^3.0.6` line under `dev_dependencies:` and add `  crypto: ^3.0.6` under `dependencies:` in alphabetical position among the existing entries. Run `flutter pub get`. Expected: no version change in `pubspec.lock` (only `dependency: "direct dev"` → `"direct main"` for `crypto`).

- [ ] **Step 6: Implement the DER walker**

Create `lib/core/security/pinning/leaf_spki.dart`:

```dart
import 'dart:convert';

import 'package:crypto/crypto.dart';

/// The base64 SHA-256 hash of the certificate's SubjectPublicKeyInfo: the
/// value `CERT_PINS` lists (the same as the `openssl ... | openssl dgst
/// -sha256` one-liner in docs/security.md).
String spkiSha256Base64(List<int> certificateDer) =>
    base64.encode(sha256.convert(subjectPublicKeyInfo(certificateDer)).bytes);

/// The DER-encoded SubjectPublicKeyInfo (tag, length and value) of an X.509
/// certificate. Throws [FormatException] when [certificateDer] is not a
/// well-formed certificate.
///
/// Certificate ::= SEQUENCE { tbsCertificate, signatureAlgorithm, signature }
/// TBSCertificate ::= SEQUENCE { [0] version OPTIONAL, serialNumber,
///   signature, issuer, validity, subject, subjectPublicKeyInfo, ... }
List<int> subjectPublicKeyInfo(List<int> certificateDer) {
  final certificate = _read(certificateDer, 0, tag: _sequence);
  final tbs = _read(certificateDer, certificate.contentStart, tag: _sequence);
  var element = _read(certificateDer, tbs.contentStart);
  if (element.tag == _version) {
    element = _read(certificateDer, element.end, tag: _integer);
  } else if (element.tag != _integer) {
    throw const FormatException('Certificate: expected a serial number');
  }
  // signature algorithm, issuer, validity, subject
  var position = element.end;
  for (var i = 0; i < 4; i++) {
    position = _read(certificateDer, position, tag: _sequence).end;
  }
  final spki = _read(certificateDer, position, tag: _sequence);
  if (spki.end > tbs.end) {
    throw const FormatException('Certificate: SPKI outside tbsCertificate');
  }
  return certificateDer.sublist(spki.start, spki.end);
}

const _sequence = 0x30;
const _integer = 0x02;
const _version = 0xA0;

class _Tlv {
  const _Tlv(this.tag, this.start, this.contentStart, this.end);
  final int tag;
  final int start;
  final int contentStart;
  final int end;
}

_Tlv _read(List<int> der, int start, {int? tag}) {
  if (start < 0 || start + 2 > der.length) {
    throw const FormatException('Certificate: truncated DER');
  }
  final actualTag = der[start];
  if (tag != null && actualTag != tag) {
    throw FormatException('Certificate: unexpected DER tag $actualTag');
  }
  var length = der[start + 1];
  var contentStart = start + 2;
  if (length >= 0x80) {
    final octets = length & 0x7f;
    if (octets == 0 || octets > 4 || contentStart + octets > der.length) {
      throw const FormatException('Certificate: bad DER length');
    }
    length = 0;
    for (var i = 0; i < octets; i++) {
      length = (length << 8) | der[contentStart + i];
    }
    contentStart += octets;
  }
  final end = contentStart + length;
  if (end > der.length) {
    throw const FormatException('Certificate: truncated DER');
  }
  return _Tlv(actualTag, start, contentStart, end);
}
```

- [ ] **Step 7: Run the SPKI tests**

Run: `flutter test --no-pub test/core/security/pinning/leaf_spki_test.dart`
Expected: PASS (4 tests).

- [ ] **Step 8: Commit**

```bash
git add lib/core/security/pinning/leaf_spki.dart test/fixtures/tls test/support/tls_fixtures.dart test/core/security/pinning/leaf_spki_test.dart pubspec.yaml pubspec.lock
git -c core.hooksPath=.githooks commit -m "feat: extract leaf SPKI hashes for certificate pinning" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 3: `PinningHttpOverrides`

**Files:**
- Create: `lib/core/security/pinning/certificate_pin_mismatch.dart`
- Create: `lib/core/security/pinning/pinning_http_overrides.dart`
- Test: `test/core/security/pinning/pinning_http_overrides_test.dart`

**Interfaces:**
- Consumes: `PinSet` (Task 1), `spkiSha256Base64` (Task 2), `TlsTestServer`, `clientContextTrusting`, `rsaPin`, `ecPin`, `otherPin` (Task 2 test support).
- Produces: `class CertificatePinMismatch implements IOException { const CertificatePinMismatch({required String host, required String? receivedPin}); final String host; final String? receivedPin; }`
- Produces: `class PinningHttpOverrides extends HttpOverrides { PinningHttpOverrides(PinSet pins, {SecurityContext? context, void Function(CertificatePinMismatch mismatch)? onMismatch}); final PinSet pins; }`

Facts from the pre-plan spike (do not re-litigate): `HttpClient` accepts an already-secured `SecureSocket` returned through `connectionFactory` with no second handshake; a failed connection task reaches Dio as `DioExceptionType.unknown` with `error` set to the thrown object; inside an `HttpOverrides`, build the client with `super.createHttpClient(context)` — calling `HttpClient(...)` there recurses into the override.

- [ ] **Step 1: Write the failing tests**

Create `test/core/security/pinning/pinning_http_overrides_test.dart`:

```dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_bedrock/core/security/pinning/certificate_pin_mismatch.dart';
import 'package:flutter_bedrock/core/security/pinning/pin_set.dart';
import 'package:flutter_bedrock/core/security/pinning/pinning_http_overrides.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/tls_fixtures.dart';

Future<String> _get(Uri uri) async {
  final client = HttpClient();
  try {
    final response = await (await client.getUrl(uri)).close();
    return await response.transform(utf8.decoder).join();
  } finally {
    client.close(force: true);
  }
}

void main() {
  late TlsTestServer server;
  final mismatches = <CertificatePinMismatch>[];

  setUp(() async {
    mismatches.clear();
    server = await TlsTestServer.start();
  });
  tearDown(() => server.close());

  Future<T> withPins<T>(
    Map<String, Set<String>> pins,
    Future<T> Function() body,
  ) => HttpOverrides.runWithHttpOverrides(
    body,
    PinningHttpOverrides(
      PinSet(pins),
      context: clientContextTrusting('rsa'),
      onMismatch: mismatches.add,
    ),
  );

  test('a matching pin connects and the request is served', () async {
    final body = await withPins({
      'localhost': {otherPin, rsaPin},
    }, () => _get(server.uri('localhost')));
    expect(body, 'ok');
    expect(server.requests, 1);
    expect(mismatches, isEmpty);
  });

  test('a mismatch fails before any request bytes are sent', () async {
    final error = await withPins({
      'localhost': {otherPin, ecPin},
    }, () async {
      try {
        await _get(server.uri('localhost'));
        return null;
      } on Object catch (e) {
        return e;
      }
    });
    expect(error, isA<CertificatePinMismatch>());
    final mismatch = error! as CertificatePinMismatch;
    expect(mismatch.host, 'localhost');
    expect(mismatch.receivedPin, rsaPin);
    expect(mismatch.toString(), isNot(contains(otherPin)));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(server.requests, 0);
    expect(mismatches, hasLength(1));
  });

  test('hosts are matched case-insensitively', () async {
    final body = await withPins({
      'LOCALHOST': {otherPin, rsaPin},
    }, () => _get(server.uri('localhost')));
    expect(body, 'ok');
  });

  test('an unpinned host connects normally under the same override', () async {
    final body = await withPins({
      'localhost': {otherPin, ecPin},
    }, () => _get(server.uri('127.0.0.1')));
    expect(body, 'ok');
    expect(server.requests, 1);
    expect(mismatches, isEmpty);
  });

  test('plain http to a pinned host is not checked', () async {
    final plain = await TlsTestServer.startPlain();
    addTearDown(plain.close);
    final body = await withPins({
      'localhost': {otherPin, ecPin},
    }, () => _get(plain.uri('localhost', scheme: 'http')));
    expect(body, 'ok');
    expect(plain.requests, 1);
  });

  test('normal chain validation still applies to pinned hosts', () async {
    // The default context does not trust the self-signed fixture, so the
    // handshake fails before the pin check even with the right pin.
    final error = await HttpOverrides.runWithHttpOverrides(() async {
      try {
        await _get(server.uri('localhost'));
        return null;
      } on Object catch (e) {
        return e;
      }
    }, PinningHttpOverrides(PinSet({'localhost': {otherPin, rsaPin}})));
    expect(error, isA<HandshakeException>());
    expect(server.requests, 0);
  });
}
```

- [ ] **Step 2: Run it to verify it fails**

Run: `flutter test --no-pub test/core/security/pinning/pinning_http_overrides_test.dart`
Expected: FAIL (compile errors: missing files).

- [ ] **Step 3: Implement the mismatch error**

Create `lib/core/security/pinning/certificate_pin_mismatch.dart`:

```dart
import 'dart:io';

/// A pinned host presented a leaf certificate whose public key is not in its
/// pin set. The connection was closed before any request bytes were sent.
/// `mapDioException` turns it into a `CertificatePinningException`.
class CertificatePinMismatch implements IOException {
  const CertificatePinMismatch({required this.host, required this.receivedPin});

  final String host;

  /// The base64 SHA-256 SPKI hash the server presented, or `null` when it
  /// presented no readable certificate. Never the expected pins.
  final String? receivedPin;

  @override
  String toString() =>
      'CertificatePinMismatch: $host presented '
      '${receivedPin ?? 'no readable certificate'}';
}
```

- [ ] **Step 4: Implement the overrides**

Create `lib/core/security/pinning/pinning_http_overrides.dart`:

```dart
import 'dart:io';

import 'package:flutter_bedrock/core/security/pinning/certificate_pin_mismatch.dart';
import 'package:flutter_bedrock/core/security/pinning/leaf_spki.dart';
import 'package:flutter_bedrock/core/security/pinning/pin_set.dart';

/// Certificate pinning for every dart:io [HttpClient] (Dio's default adapter,
/// the reachability probe, `NetworkImage`): set as `HttpOverrides.global` by
/// `installCertificatePinning` (docs/security.md#certificate-pinning).
///
/// For an `https` URL whose host is in [pins], the connection factory opens
/// the TLS socket itself (normal chain validation still applies), hashes the
/// leaf's SubjectPublicKeyInfo and hands the socket to [HttpClient] only on a
/// match. On a mismatch the socket is destroyed before the request is written
/// and the connection fails with [CertificatePinMismatch].
///
/// Every connection made through these clients is direct: `findProxy` is not
/// honoured, and a client's `badCertificateCallback` is not consulted.
class PinningHttpOverrides extends HttpOverrides {
  PinningHttpOverrides(this.pins, {this.context, this.onMismatch});

  final PinSet pins;

  /// Trust roots for the TLS handshake; `null` uses the platform's. Tests
  /// pass one that trusts a local certificate.
  final SecurityContext? context;

  /// Called once per rejected connection, before the error is thrown.
  final void Function(CertificatePinMismatch mismatch)? onMismatch;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final effective = this.context ?? context;
    // super, not HttpClient(): the constructor would call this override again.
    return super.createHttpClient(effective)
      ..connectionFactory = (uri, proxyHost, proxyPort) =>
          _connect(uri, effective);
  }

  Future<ConnectionTask<Socket>> _connect(
    Uri uri,
    SecurityContext? context,
  ) async {
    final host = uri.host;
    final port = uri.port;
    if (uri.scheme != 'https') return Socket.startConnect(host, port);
    final task = await SecureSocket.startConnect(host, port, context: context);
    final expected = pins.pinsFor(host);
    if (expected == null) return task;
    final checked = task.socket.then<Socket>((socket) {
      final received = _pinOf(socket.peerCertificate);
      if (received != null && expected.contains(received)) return socket;
      socket.destroy();
      final mismatch = CertificatePinMismatch(
        host: host,
        receivedPin: received,
      );
      onMismatch?.call(mismatch);
      throw mismatch;
    });
    return ConnectionTask.fromSocket(checked, task.cancel);
  }
}

String? _pinOf(X509Certificate? certificate) {
  if (certificate == null) return null;
  try {
    return spkiSha256Base64(certificate.der);
  } on FormatException {
    return null;
  }
}
```

- [ ] **Step 5: Run the tests**

Run: `flutter test --no-pub test/core/security/pinning`
Expected: PASS. If "normal chain validation still applies" reports a different error type than `HandshakeException`, check whether it is a `TlsException` subclass and assert `isA<TlsException>()` instead; do not weaken the `server.requests == 0` assertion.

- [ ] **Step 6: Commit**

```bash
git add lib/core/security/pinning test/core/security/pinning
git -c core.hooksPath=.githooks commit -m "feat: pin leaf public keys before sending requests" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 4: Pin failures through the network stack

**Files:**
- Modify: `lib/core/error/app_exception.dart`, `lib/core/error/error_mapper.dart`
- Modify: `lib/core/network/interceptors/retry_interceptor.dart`, `lib/core/network/interceptors/reachability_interceptor.dart`, `lib/core/network/connectivity/http_reachability_probe.dart`
- Modify: `lib/core/session/session_refresher.dart`
- Modify: `lib/l10n/app_en.arb`, `lib/l10n/app_ms.arb`, `lib/l10n/app_zh.arb` (then `flutter gen-l10n`), `lib/shared/widgets/states/app_error_view.dart`
- Test: `test/core/error/error_mapper_test.dart`, `test/core/session/session_refresher_test.dart`, `test/core/network/reachability_interceptor_test.dart`, `test/core/network/http_reachability_probe_test.dart`, `test/core/security/pinning/pinning_dio_test.dart` (new), the existing `AppErrorView` test (find it with `grep -rln "AppErrorView" test`)

**Interfaces:**
- Consumes: `CertificatePinMismatch`, `PinningHttpOverrides` (Task 3), `TlsTestServer`, `clientContextTrusting`, `otherPin`, `ecPin` (Task 2).
- Produces: `final class CertificatePinningException extends AppException` (same constructor shape as `NetworkException`); ARB key `errorInsecureConnection`.

- [ ] **Step 1: Write the failing unit tests**

Append to `main()` in `test/core/error/error_mapper_test.dart` (add `import 'package:flutter_bedrock/core/security/pinning/certificate_pin_mismatch.dart';`):

```dart
  test('a pin mismatch maps to CertificatePinningException', () {
    final options = RequestOptions(path: '/x');
    for (final type in [
      DioExceptionType.unknown,
      DioExceptionType.connectionError,
    ]) {
      final error = mapDioException(
        DioException(
          requestOptions: options,
          type: type,
          error: const CertificatePinMismatch(
            host: 'api.example.com',
            receivedPin: 'abc=',
          ),
        ),
      );
      expect(error, isA<CertificatePinningException>(), reason: '$type');
      expect(error.message, isNot(contains('abc=')));
    }
  });
```

Append to `test/core/session/session_refresher_test.dart` `main()` (import `app_exception.dart` if not already):

```dart
  test('a pin failure during refresh is transient, so the session stays', () {
    expect(
      isTransientFailure(const CertificatePinningException('x')),
      isTrue,
    );
  });
```

Append to `test/core/network/reachability_interceptor_test.dart` `main()` (import `certificate_pin_mismatch.dart`):

```dart
  test('a pin mismatch is not a connection failure', () {
    for (final type in [
      DioExceptionType.unknown,
      DioExceptionType.connectionError,
    ]) {
      expect(
        isConnectionFailure(
          DioException(
            requestOptions: RequestOptions(path: '/'),
            type: type,
            error: const CertificatePinMismatch(host: 'h', receivedPin: null),
          ),
        ),
        isFalse,
        reason: '$type',
      );
    }
  });
```

- [ ] **Step 2: Run them to verify they fail**

Run: `flutter test --no-pub test/core/error/error_mapper_test.dart test/core/session/session_refresher_test.dart test/core/network/reachability_interceptor_test.dart`
Expected: FAIL (`CertificatePinningException` undefined).

- [ ] **Step 3: Add the exception and map it**

In `lib/core/error/app_exception.dart`, after `NetworkException`:

```dart

/// A pinned host's certificate did not match its pins
/// (docs/security.md#certificate-pinning). The request was never sent. Not
/// retried, not treated as offline, and does not end the session.
final class CertificatePinningException extends AppException {
  const CertificatePinningException(
    super.message, {
    super.code,
    super.cause,
    super.stackTrace,
  });
}
```

In `lib/core/error/error_mapper.dart`, add `import 'package:flutter_bedrock/core/security/pinning/certificate_pin_mismatch.dart';` and make these the first statements of `mapDioException`, before `final response = e.response;`:

```dart
  // Checked before the type: Dio reports a rejected connection as `unknown`
  // (or `connectionError`), and the pin mismatch is the precise cause.
  if (e.error is CertificatePinMismatch) {
    return CertificatePinningException(
      'A secure connection to the server could not be verified.',
      cause: e,
      stackTrace: e.stackTrace,
    );
  }
```

In `lib/core/session/session_refresher.dart`, add `error is CertificatePinningException ||` to the first condition of `isTransientFailure`, and add to its doc comment: "A certificate pin failure also keeps the session: the network, not the account, is the problem."

In `lib/core/network/interceptors/reachability_interceptor.dart`, import `certificate_pin_mismatch.dart` and change `isConnectionFailure` to:

```dart
/// Failures that say nothing answered: the request never got a reply. A
/// certificate pin mismatch is not one: something answered on that host.
bool isConnectionFailure(DioException error) =>
    error.error is! CertificatePinMismatch &&
    switch (error.type) {
      DioExceptionType.connectionError ||
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => true,
      _ => false,
    };
```

In `lib/core/network/interceptors/retry_interceptor.dart`, import `certificate_pin_mismatch.dart` and make `_isRetryableFailure` start with the guard (keep the existing switch as the second operand):

```dart
  bool _isRetryableFailure(DioException err) =>
      err.error is! CertificatePinMismatch &&
      switch (err.type) {
        // ...existing cases unchanged...
      };
```

In `lib/core/network/connectivity/http_reachability_probe.dart`, import `certificate_pin_mismatch.dart` and replace `call()` with:

```dart
  Future<bool> call() async {
    try {
      await _dio.get<String>(_path);
      return true;
    } on DioException catch (e) {
      // A pin mismatch means something answered on that host; reporting
      // "offline" would hide the security error the screens show.
      return e.error is CertificatePinMismatch;
    } on Object {
      return false;
    }
  }
```

and add to the class doc: "A certificate pin mismatch counts as reachable."

- [ ] **Step 4: Run the unit tests**

Run: `flutter test --no-pub test/core/error test/core/session test/core/network/reachability_interceptor_test.dart`
Expected: PASS.

- [ ] **Step 5: Write the real-TLS Dio tests**

Create `test/core/security/pinning/pinning_dio_test.dart`:

```dart
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/network/connectivity/http_reachability_probe.dart';
import 'package:flutter_bedrock/core/network/connectivity/reachability_connectivity_service.dart';
import 'package:flutter_bedrock/core/network/interceptors/error_interceptor.dart';
import 'package:flutter_bedrock/core/network/interceptors/reachability_interceptor.dart';
import 'package:flutter_bedrock/core/network/interceptors/retry_interceptor.dart';
import 'package:flutter_bedrock/core/security/pinning/pin_set.dart';
import 'package:flutter_bedrock/core/security/pinning/pinning_http_overrides.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/tls_fixtures.dart';

class _Reporter implements ReachabilityReporter {
  int checks = 0;
  int successes = 0;
  @override
  Future<void> checkNow() async => checks++;
  @override
  void reportSuccess() => successes++;
}

void main() {
  late TlsTestServer server;
  setUp(() async => server = await TlsTestServer.start());
  tearDown(() => server.close());

  Future<T> pinned<T>(Set<String> pins, Future<T> Function() body) =>
      HttpOverrides.runWithHttpOverrides(
        body,
        PinningHttpOverrides(
          PinSet({'localhost': pins}),
          context: clientContextTrusting('rsa'),
        ),
      );

  test('through Dio: one attempt, typed failure, not offline', () async {
    final reporter = _Reporter();
    final failure = await pinned({otherPin, ecPin}, () async {
      final dio = Dio(BaseOptions(baseUrl: server.uri('localhost').toString()));
      dio.interceptors.addAll([
        ReachabilityInterceptor(reporter),
        RetryInterceptor(dio: dio, delay: (_) async {}),
        ErrorInterceptor(),
      ]);
      try {
        await dio.get<String>(
          '/items',
          options: Options(headers: {'Authorization': 'Bearer secret'}),
        );
        return null;
      } on DioException catch (e) {
        return e.error;
      } finally {
        dio.close(force: true);
      }
    });
    expect(failure, isA<CertificatePinningException>());
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(server.requests, 0);
    expect(reporter.checks, 0);
    expect(reporter.successes, 0);
  });

  test('through Dio: a matching pin succeeds', () async {
    final body = await pinned({otherPin, rsaPin}, () async {
      final dio = Dio();
      try {
        return (await dio.get<String>(server.uri('localhost').toString()))
            .data;
      } finally {
        dio.close(force: true);
      }
    });
    expect(body, 'ok');
  });

  test('the reachability probe is pinned and reports reachable', () async {
    final reachable = await pinned({otherPin, ecPin}, () async {
      final probe = HttpReachabilityProbe(
        baseUrl: server.uri('localhost').toString(),
        path: '/health',
      );
      try {
        return await probe.call();
      } finally {
        probe.close();
      }
    });
    expect(reachable, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(server.requests, 0);
  });

  test('a stalled TLS handshake still hits Dio\'s connect timeout', () async {
    // Accepts TCP but never answers the TLS handshake.
    final silent = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final held = <Socket>[];
    silent.listen(held.add);
    addTearDown(() async {
      for (final socket in held) {
        socket.destroy();
      }
      await silent.close();
    });
    final type = await pinned({otherPin, rsaPin}, () async {
      final dio = Dio(
        BaseOptions(connectTimeout: const Duration(milliseconds: 500)),
      );
      try {
        await dio.get<String>('https://localhost:${silent.port}/');
        return null;
      } on DioException catch (e) {
        return e.type;
      } finally {
        dio.close(force: true);
      }
    });
    expect(type, DioExceptionType.connectionTimeout);
  });
}
```

- [ ] **Step 6: Run them**

Run: `flutter test --no-pub test/core/security/pinning/pinning_dio_test.dart`
Expected: PASS. If the stalled-handshake test fails because Dio does not time out (the request hangs until the test framework's timeout), STOP and report to the controller with the observed behaviour: a hung pinned handshake would block requests forever, and the fix (a handshake timeout inside `_connect`, e.g. `task.socket.timeout(...)` using `HttpClient.connectionTimeout`) is a design change the controller must approve.

- [ ] **Step 7: Localize the message**

Add to `lib/l10n/app_en.arb`, directly after the `"errorMaintenanceMessage"` line:

```json
  "errorInsecureConnection": "Can't connect securely. If you're on public or work Wi-Fi, try another network.",
  "@errorInsecureConnection": {
    "description": "Error view text when a pinned server's certificate does not match (possible interception)."
  },
```

Add after `"errorMaintenanceMessage"` in `lib/l10n/app_ms.arb`:

```json
  "errorInsecureConnection": "Tidak dapat menyambung dengan selamat. Jika anda menggunakan Wi-Fi awam atau pejabat, cuba rangkaian lain.",
```

and in `lib/l10n/app_zh.arb`:

```json
  "errorInsecureConnection": "无法建立安全连接。如果您正在使用公共或公司 Wi-Fi,请尝试其他网络。",
```

Run `flutter gen-l10n`.

- [ ] **Step 8: Show it in `AppErrorView`**

In `lib/shared/widgets/states/app_error_view.dart` `build`, replace the `text` computation with:

```dart
    // A 503 gets localized maintenance copy and a certificate pin failure
    // gets localized security copy instead of the mapper's English message
    // (docs/app-gates.md, docs/security.md); an explicit message still wins.
    final maintenance = exception is MaintenanceException;
    final insecure = exception is CertificatePinningException;
    final text =
        message ??
        (maintenance
            ? l10n.errorMaintenanceMessage
            : insecure
            ? l10n.errorInsecureConnection
            : exception?.message) ??
        l10n.errorGeneric;
```

(Delete the old two-line comment above `final maintenance`.) Add a test next to the existing maintenance test in the `AppErrorView` test file, mirroring it: pump `AppErrorView(exception: const CertificatePinningException('english'))` and expect `find.text("Can't connect securely. If you're on public or work Wi-Fi, try another network.")` once and `find.text('english')` nowhere.

- [ ] **Step 9: Run the affected suites**

Run: `flutter test --no-pub test/core test/shared test/l10n_test.dart`
Expected: PASS.

- [ ] **Step 10: Commit**

```bash
git add lib/core lib/l10n lib/shared/widgets/states/app_error_view.dart test/core test/shared
git -c core.hooksPath=.githooks commit -m "feat: map certificate pin failures to CertificatePinningException" -m "Pin failures are not retried, do not mark the app offline and keep the session." -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

(If `git status` shows CRLF-only changes in `lib/l10n/generated`, run `git checkout -- lib/l10n/generated` first, then re-run `flutter gen-l10n` only if the new key is missing from the generated files.)

---

### Task 5: Privacy screen — Dart side

**Files:**
- Create: `lib/core/security/privacy_screen/privacy_screen.dart`, `lib/core/security/privacy_screen/privacy_overlay.dart`
- Modify: `lib/core/di/providers.dart`, `lib/app/app.dart`
- Test: `test/core/security/privacy_screen/privacy_screen_test.dart`, `test/core/security/privacy_screen/privacy_overlay_test.dart` (new)

**Interfaces:**
- Produces: `enum PrivacyScreenMode { off, native, overlay }`; `class PrivacyScreen { PrivacyScreen({MethodChannel? channel, AppLogger? logger}); static const channelName = 'flutter_bedrock/privacy_screen'; Future<PrivacyScreenMode> enable(); }`
- Produces: `class PrivacyOverlay extends StatefulWidget { const PrivacyOverlay({required PrivacyScreenMode mode, required Widget child}); static const coverKey = ValueKey<String>('privacy-cover'); }`
- Produces: `final privacyScreenModeProvider = Provider<PrivacyScreenMode>((ref) => PrivacyScreenMode.off);`

- [ ] **Step 1: Write the failing channel tests**

Create `test/core/security/privacy_screen/privacy_screen_test.dart`:

```dart
import 'package:flutter/services.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/security/privacy_screen/privacy_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(PrivacyScreen.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <String>[];
  late Talker talker;

  setUp(() {
    calls.clear();
    talker = Talker(settings: TalkerSettings(useConsoleLogs: false));
  });
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<PrivacyScreenMode> enableWith(Object? Function() reply) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return reply();
    });
    return PrivacyScreen(logger: AppLogger(talker: talker)).enable();
  }

  test('native protection reported: native mode', () async {
    expect(await enableWith(() => true), PrivacyScreenMode.native);
    expect(calls, ['enable']);
  });

  test('native protection unavailable: overlay mode', () async {
    expect(await enableWith(() => false), PrivacyScreenMode.overlay);
  });

  test('platform error: overlay mode with a warning', () async {
    final mode = await enableWith(
      () => throw PlatformException(code: 'boom'),
    );
    expect(mode, PrivacyScreenMode.overlay);
    expect(talker.history.map((e) => e.message).join(), contains('boom'));
  });

  test('no native handler: overlay mode with a warning', () async {
    final mode = await PrivacyScreen(logger: AppLogger(talker: talker))
        .enable();
    expect(mode, PrivacyScreenMode.overlay);
    expect(talker.history, isNotEmpty);
  });
}
```

(If `talker.history` entries expose the text under a different getter than `message`, use `generateTextMessage()`; check `test/core/logging/app_logger_test.dart` for the pattern this repo uses.)

- [ ] **Step 2: Write the failing overlay tests**

Create `test/core/security/privacy_screen/privacy_overlay_test.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/security/privacy_screen/privacy_overlay.dart';
import 'package:flutter_bedrock/core/security/privacy_screen/privacy_screen.dart';
import 'package:flutter_test/flutter_test.dart';

class _Counter extends StatefulWidget {
  const _Counter();
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => setState(() => count++),
    child: Text('count $count'),
  );
}

Future<void> _pump(
  WidgetTester tester,
  PrivacyScreenMode mode, {
  ThemeMode theme = ThemeMode.light,
}) => tester.pumpWidget(
  MaterialApp(
    theme: ThemeData(brightness: Brightness.light),
    darkTheme: ThemeData(brightness: Brightness.dark),
    themeMode: theme,
    builder: (context, child) => PrivacyOverlay(mode: mode, child: child!),
    home: const Scaffold(body: Center(child: _Counter())),
  ),
);

Future<void> _lifecycle(WidgetTester tester, AppLifecycleState state) async {
  tester.binding.handleAppLifecycleStateChanged(state);
  await tester.pump();
}

void main() {
  final cover = find.byKey(PrivacyOverlay.coverKey);

  testWidgets('overlay mode covers while not resumed and keeps state', (
    tester,
  ) async {
    await _pump(tester, PrivacyScreenMode.overlay);
    await _lifecycle(tester, AppLifecycleState.resumed);
    await tester.tap(find.text('count 0'));
    await tester.pump();
    expect(cover, findsNothing);

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      await _lifecycle(tester, state);
      expect(cover, findsOneWidget, reason: '$state');
    }
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
    ]) {
      await _lifecycle(tester, state);
      expect(cover, findsOneWidget, reason: '$state');
    }
    await _lifecycle(tester, AppLifecycleState.resumed);
    expect(cover, findsNothing);
    expect(find.text('count 1'), findsOneWidget);
  });

  for (final theme in [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('the cover is the full-screen surface colour ($theme)', (
      tester,
    ) async {
      await _pump(tester, PrivacyScreenMode.overlay, theme: theme);
      await _lifecycle(tester, AppLifecycleState.resumed);
      await _lifecycle(tester, AppLifecycleState.inactive);
      final box = tester.widget<ColoredBox>(
        find.descendant(of: cover, matching: find.byType(ColoredBox)),
      );
      final context = tester.element(find.byType(_Counter));
      expect(box.color, Theme.of(context).colorScheme.surface);
      expect(tester.getSize(cover), tester.view.physicalSize / tester.view.devicePixelRatio);
      await _lifecycle(tester, AppLifecycleState.resumed);
    });
  }

  for (final mode in [PrivacyScreenMode.off, PrivacyScreenMode.native]) {
    testWidgets('$mode: lifecycle changes never add a cover', (tester) async {
      await _pump(tester, mode);
      await _lifecycle(tester, AppLifecycleState.resumed);
      await _lifecycle(tester, AppLifecycleState.inactive);
      expect(cover, findsNothing);
      await _lifecycle(tester, AppLifecycleState.resumed);
    });
  }
}
```

- [ ] **Step 3: Run both to verify they fail**

Run: `flutter test --no-pub test/core/security/privacy_screen`
Expected: FAIL (missing files).

- [ ] **Step 4: Implement `PrivacyScreen`**

Create `lib/core/security/privacy_screen/privacy_screen.dart`:

```dart
import 'package:flutter/services.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';

/// How the app hides its content in the app switcher
/// (docs/security.md#privacy-screen).
enum PrivacyScreenMode {
  /// `ENABLE_PRIVACY_SCREEN` is off.
  off,

  /// The platform hides the snapshot: Android 13+ and iOS.
  native,

  /// `PrivacyOverlay` covers the app while it is not resumed: Android 24-32,
  /// or when the native call failed. Best effort.
  overlay,
}

/// Asks the platform to hide the app-switcher snapshot. Called once at
/// startup by `enablePrivacyScreen`, and only while the flag is on.
class PrivacyScreen {
  PrivacyScreen({MethodChannel? channel, AppLogger? logger})
    : _channel = channel ?? const MethodChannel(channelName),
      _logger = logger;

  static const channelName = 'flutter_bedrock/privacy_screen';

  final MethodChannel _channel;
  final AppLogger? _logger;

  Future<PrivacyScreenMode> enable() async {
    try {
      final native = await _channel.invokeMethod<bool>('enable') ?? false;
      return native ? PrivacyScreenMode.native : PrivacyScreenMode.overlay;
    } on MissingPluginException {
      _logger?.warning(
        'Privacy screen: no native handler; using the Flutter overlay',
      );
    } on PlatformException catch (e) {
      _logger?.warning(
        'Privacy screen: native enable failed (${e.code}); '
        'using the Flutter overlay',
      );
    }
    return PrivacyScreenMode.overlay;
  }
}
```

- [ ] **Step 5: Implement `PrivacyOverlay`**

Create `lib/core/security/privacy_screen/privacy_overlay.dart`:

```dart
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/security/privacy_screen/privacy_screen.dart';

/// The Flutter fallback privacy screen (docs/security.md#privacy-screen): in
/// [PrivacyScreenMode.overlay] it covers [child] with the surface colour
/// while the app is inactive, hidden or paused. In any other mode it returns
/// [child] and listens to nothing. The covered app stays mounted.
///
/// Best effort: Android may take its Recents snapshot before this frame is
/// drawn. Android 13+ and iOS use native protection instead.
class PrivacyOverlay extends StatefulWidget {
  const PrivacyOverlay({required this.mode, required this.child, super.key});

  static const coverKey = ValueKey<String>('privacy-cover');

  final PrivacyScreenMode mode;
  final Widget child;

  @override
  State<PrivacyOverlay> createState() => _PrivacyOverlayState();
}

class _PrivacyOverlayState extends State<PrivacyOverlay> {
  AppLifecycleListener? _listener;
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(PrivacyOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mode != widget.mode) _sync();
  }

  void _sync() {
    if (widget.mode == PrivacyScreenMode.overlay) {
      _listener ??= AppLifecycleListener(onStateChange: _onStateChange);
    } else {
      _listener?.dispose();
      _listener = null;
      _covered = false;
    }
  }

  void _onStateChange(AppLifecycleState state) {
    final covered = switch (state) {
      AppLifecycleState.inactive ||
      AppLifecycleState.hidden ||
      AppLifecycleState.paused => true,
      AppLifecycleState.resumed => false,
      AppLifecycleState.detached => _covered,
    };
    if (covered != _covered) setState(() => _covered = covered);
  }

  @override
  void dispose() {
    _listener?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.mode != PrivacyScreenMode.overlay) return widget.child;
    return Stack(
      alignment: Alignment.topLeft,
      children: [
        widget.child,
        if (_covered)
          Positioned.fill(
            key: PrivacyOverlay.coverKey,
            child: ExcludeSemantics(
              child: ColoredBox(color: Theme.of(context).colorScheme.surface),
            ),
          ),
      ],
    );
  }
}
```

- [ ] **Step 6: Run the privacy tests**

Run: `flutter test --no-pub test/core/security/privacy_screen`
Expected: PASS. If the size assertion in the colour test is flaky because of `Positioned.fill` sizing, replace it with `expect(tester.getRect(cover), tester.getRect(find.byType(PrivacyOverlay)))`.

- [ ] **Step 7: Provide the mode and wrap the app**

In `lib/core/di/providers.dart`, import `privacy_screen.dart` and add after `reviewPrompterProvider`:

```dart

/// How the app hides content in the app switcher. `bootstrap` overrides it
/// with the mode `enablePrivacyScreen` returned; `off` everywhere else
/// (docs/security.md#privacy-screen).
final privacyScreenModeProvider = Provider<PrivacyScreenMode>(
  (ref) => PrivacyScreenMode.off,
);
```

In `lib/app/app.dart`, import `privacy_overlay.dart`, and in the `MaterialApp.router` `builder`, wrap the existing `Consumer(...)` that is the `child:` of `AnnotatedRegion` so it becomes:

```dart
          child: PrivacyOverlay(
            mode: ref.watch(privacyScreenModeProvider),
            child: Consumer(
              // ...existing Consumer unchanged...
            ),
          ),
```

(`ref` is the `ConsumerState`'s ref already used in this `build`.)

- [ ] **Step 8: Run the app and screen suites**

Run: `flutter test --no-pub test/app test/core/security`
Expected: PASS (the provider defaults to `off`, so existing app tests and goldens see no change).

- [ ] **Step 9: Commit**

```bash
git add lib/core/security/privacy_screen lib/core/di/providers.dart lib/app/app.dart test/core/security/privacy_screen
git -c core.hooksPath=.githooks commit -m "feat: add the privacy screen mode and Flutter fallback cover" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 6: Security composition, bootstrap and integration launch

**Files:**
- Create: `lib/app/composition/security_composition.dart`
- Modify: `lib/bootstrap.dart`, `integration_test/bedrock_test.dart`
- Test: `test/app/composition/security_composition_test.dart` (new)

**Interfaces:**
- Consumes: `Env.certPins`, `AppCapabilities.certPinning/privacyScreen` (Task 1), `PinningHttpOverrides`, `CertificatePinMismatch` (Task 3), `PrivacyScreen`, `PrivacyScreenMode`, `privacyScreenModeProvider` (Task 5).
- Produces: `enum PinningStatus { off, enforced, expired }`; `PinningStatus installCertificatePinning(Env env, {DateTime Function() clock = DateTime.now, void Function(CertificatePinMismatch mismatch)? onMismatch})`; `Future<PrivacyScreenMode> enablePrivacyScreen(Env env, {AppLogger? logger, PrivacyScreen? screen})`.

- [ ] **Step 1: Write the failing tests**

Create `test/app/composition/security_composition_test.dart`:

```dart
import 'dart:io';

import 'package:flutter_bedrock/app/composition/security_composition.dart';
import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';
import 'package:flutter_bedrock/core/security/pinning/pinning_http_overrides.dart';
import 'package:flutter_bedrock/core/security/privacy_screen/privacy_screen.dart';
import 'package:flutter_test/flutter_test.dart';

const _p1 = 'hDNM8RXZ7xilMRfAZ34r1/WxY2uzAifxPUdrARDnEoc=';
const _p2 = 'r2H+ZgB7eC4qvLPOCJe1Mi5pHS6jFkrmTm3Az9wK4Jw=';

class _FakePrivacyScreen extends PrivacyScreen {
  int calls = 0;
  @override
  Future<PrivacyScreenMode> enable() async {
    calls++;
    return PrivacyScreenMode.native;
  }
}

Env _env(Map<String, String> values) => Env.fromMap(Flavor.dev, values);

void main() {
  setUp(() => HttpOverrides.global = null);
  tearDown(() => HttpOverrides.global = null);

  test('pinning off: nothing is installed', () {
    expect(installCertificatePinning(_env(const {})), PinningStatus.off);
    expect(HttpOverrides.current, isNull);
  });

  test('pinning on: the pinning overrides become global', () {
    final env = _env({
      'ENABLE_CERT_PINNING': 'true',
      'CERT_PINS': 'cdn.example.com:$_p1,$_p2',
      'CERT_PINS_EXPIRE': '2027-01-01',
    });
    final status = installCertificatePinning(
      env,
      clock: () => DateTime.utc(2026, 12, 31, 15, 59),
    );
    expect(status, PinningStatus.enforced);
    expect(HttpOverrides.current, isA<PinningHttpOverrides>());
  });

  test('pinning on but expired: nothing is installed', () {
    final env = _env({
      'ENABLE_CERT_PINNING': 'true',
      'CERT_PINS': 'cdn.example.com:$_p1,$_p2',
      'CERT_PINS_EXPIRE': '2027-01-01',
    });
    final status = installCertificatePinning(
      env,
      clock: () => DateTime.utc(2026, 12, 31, 16),
    );
    expect(status, PinningStatus.expired);
    expect(HttpOverrides.current, isNull);
  });

  test('privacy screen off: the platform is never asked', () async {
    final screen = _FakePrivacyScreen();
    expect(
      await enablePrivacyScreen(_env(const {}), screen: screen),
      PrivacyScreenMode.off,
    );
    expect(screen.calls, 0);
  });

  test('privacy screen on: the platform decides the mode', () async {
    final screen = _FakePrivacyScreen();
    expect(
      await enablePrivacyScreen(
        _env(const {'ENABLE_PRIVACY_SCREEN': 'true'}),
        screen: screen,
      ),
      PrivacyScreenMode.native,
    );
    expect(screen.calls, 1);
  });
}
```

- [ ] **Step 2: Run it to verify it fails**

Run: `flutter test --no-pub test/app/composition/security_composition_test.dart`
Expected: FAIL (missing file).

- [ ] **Step 3: Implement the composition**

Create `lib/app/composition/security_composition.dart`:

```dart
import 'dart:io';

import 'package:flutter_bedrock/core/config/env.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/security/pinning/certificate_pin_mismatch.dart';
import 'package:flutter_bedrock/core/security/pinning/pinning_http_overrides.dart';
import 'package:flutter_bedrock/core/security/privacy_screen/privacy_screen.dart';

enum PinningStatus {
  /// `ENABLE_CERT_PINNING` is off.
  off,

  /// `PinningHttpOverrides` is `HttpOverrides.global`.
  enforced,

  /// `CERT_PINS_EXPIRE` has passed; nothing was installed.
  expired,
}

/// Makes every dart:io `HttpClient` check `CERT_PINS`
/// (docs/security.md#certificate-pinning). Call before
/// `configureDependencies`, so every client the app builds is pinned. Off or
/// expired: `HttpOverrides.global` is not touched.
PinningStatus installCertificatePinning(
  Env env, {
  DateTime Function() clock = DateTime.now,
  void Function(CertificatePinMismatch mismatch)? onMismatch,
}) {
  final pins = env.certPins;
  if (!env.capabilities.certPinning || pins == null) return PinningStatus.off;
  if (pins.isExpired(clock())) return PinningStatus.expired;
  HttpOverrides.global = PinningHttpOverrides(pins, onMismatch: onMismatch);
  return PinningStatus.enforced;
}

/// Asks the platform to hide the app-switcher snapshot when
/// `ENABLE_PRIVACY_SCREEN` is on (docs/security.md#privacy-screen). Off: the
/// platform is never asked and the mode is `off`.
Future<PrivacyScreenMode> enablePrivacyScreen(
  Env env, {
  AppLogger? logger,
  PrivacyScreen? screen,
}) async {
  if (!env.capabilities.privacyScreen) return PrivacyScreenMode.off;
  return (screen ?? PrivacyScreen(logger: logger)).enable();
}
```

- [ ] **Step 4: Run the composition tests**

Run: `flutter test --no-pub test/app/composition/security_composition_test.dart`
Expected: PASS.

- [ ] **Step 5: Wire bootstrap**

In `lib/bootstrap.dart`:

1. Imports: `package:flutter_bedrock/app/composition/security_composition.dart` and `package:flutter_bedrock/core/di/providers.dart` (for `privacyScreenModeProvider`; check the file does not already import it).
2. Directly after `final env = await Env.load(flavor);` add:

```dart
      // Certificate pinning (docs/security.md): before any HTTP client is
      // built, so Dio, the reachability probe and NetworkImage are pinned.
      final pinning = installCertificatePinning(
        env,
        onMismatch: (mismatch) {
          if (!getIt.isRegistered<AppLogger>()) return;
          getIt<AppLogger>().error(
            'Certificate pin mismatch',
            error: mismatch,
            context: {
              'host': mismatch.host,
              'receivedPin': mismatch.receivedPin,
            },
          );
        },
      );
```

3. Directly after `final logger = getIt<AppLogger>();` add:

```dart
      if (pinning == PinningStatus.expired) {
        logger.warning(
          'CERT_PINS_EXPIRE has passed: certificate pinning is not enforced',
          context: {'expiresOn': env.certPins?.expiresOn?.toIso8601String()},
        );
      }
```

4. Directly before `runApp(` add:

```dart
      // Privacy screen (docs/security.md): asks the platform once; off means
      // no channel call.
      final privacyMode = await enablePrivacyScreen(env, logger: logger);
```

and add `privacyScreenModeProvider.overrideWithValue(privacyMode),` as the first entry of the `ProviderScope` `overrides` list.

5. Update the numbered doc comment of `bootstrap`: after "2. Load the flavor's `.env`, then build the DI graph." insert "2a. Install certificate pinning first when ENABLE_CERT_PINNING is on (docs/security.md)." and before "6. Run the app ..." insert "5b. Ask the platform for the privacy screen when ENABLE_PRIVACY_SCREEN is on."

- [ ] **Step 6: Wire the integration launch**

In `integration_test/bedrock_test.dart`:

1. Imports: `package:flutter_bedrock/app/composition/security_composition.dart`, `package:flutter_bedrock/core/di/providers.dart` (if not already imported), `package:flutter_bedrock/core/security/privacy_screen/privacy_screen.dart`.
2. In `launch`, after `await registerProductServices(...)`, add:

```dart
    // Same path as bootstrap. Pinning stays off in .env.dev (mock transport).
    final privacyMode = await enablePrivacyScreen(
      env,
      logger: getIt<AppLogger>(),
    );
```

3. Add `privacyScreenModeProvider.overrideWithValue(privacyMode),` as the first entry of the `ProviderScope` `overrides` list in `launch`.
4. In the `'mobile CRUD validation appearance and locale'` flow, directly after `await launch(tester);`, add:

```dart
    // .env.dev turns the privacy screen on; the CI emulator (API 35) and any
    // Android 13+ device use the native Recents protection.
    expect(
      ProviderScope.containerOf(
        tester.element(find.byType(App)),
      ).read(privacyScreenModeProvider),
      PrivacyScreenMode.native,
    );
```

(This assertion only passes once Task 7's native code exists; the controller runs the emulator suite after Task 7. Do not run the integration suite in this task.)

- [ ] **Step 7: Run the unit suites and analyze**

Run: `flutter test --no-pub test/app` then `flutter analyze --fatal-infos --fatal-warnings`
Expected: PASS / "No issues found!".

- [ ] **Step 8: Commit**

```bash
git add lib/app/composition/security_composition.dart lib/bootstrap.dart integration_test/bedrock_test.dart test/app/composition/security_composition_test.dart
git -c core.hooksPath=.githooks commit -m "feat: install pinning and the privacy screen at startup" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

### Task 7: Native privacy screen (Android, iOS)

**Files:**
- Modify: `android/app/src/main/kotlin/com/example/flutterbedrock/MainActivity.kt`
- Modify: `ios/Runner/AppDelegate.swift`

**Interfaces:**
- Consumes: channel `flutter_bedrock/privacy_screen`, method `enable` (no arguments) → `bool` (Task 5).

No macOS is available: the iOS change is compiled only by CI's Build iOS job. Keep it to APIs named here.

- [ ] **Step 1: Android**

Replace `MainActivity.kt` with:

```kotlin
package com.example.flutterbedrock

import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A recreated activity keeps the protection Dart asked for earlier.
        if (hideFromRecents) applyRecentsProtection()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Privacy screen (docs/security.md#privacy-screen). Dart calls
        // `enable` once, only when ENABLE_PRIVACY_SCREEN is on.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PRIVACY_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "enable" -> {
                        hideFromRecents = true
                        result.success(applyRecentsProtection())
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Android 13+ shows a blank Recents card; screenshots still work. Older
     * versions return false and Dart falls back to its overlay.
     */
    private fun applyRecentsProtection(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return false
        setRecentsScreenshotEnabled(false)
        return true
    }

    private companion object {
        const val PRIVACY_CHANNEL = "flutter_bedrock/privacy_screen"

        /** Process-wide, so a recreated activity re-applies it. */
        var hideFromRecents = false
    }
}
```

- [ ] **Step 2: Build the Android dev APK**

Run: `flutter build apk --debug --flavor dev -t lib/main_dev.dart` (check `ls lib/main_*.dart` for the dev entry point name).
Expected: `Built build/app/outputs/flutter-apk/app-dev-debug.apk`.

- [ ] **Step 3: iOS**

Replace `ios/Runner/AppDelegate.swift` with:

```swift
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BedrockPrivacyScreen") {
      PrivacyScreen.shared.register(messenger: registrar.messenger())
    }
  }
}

/// Privacy screen (docs/security.md#privacy-screen): while enabled, covers
/// each scene's window with the launch screen when the scene deactivates, so
/// the app-switcher snapshot shows no content. Dart calls `enable` once, only
/// when ENABLE_PRIVACY_SCREEN is on. Lives here because a new Swift file
/// would need hand edits to project.pbxproj.
final class PrivacyScreen: NSObject {
  static let shared = PrivacyScreen()

  private var channel: FlutterMethodChannel?
  private var enabled = false
  private var covers: [ObjectIdentifier: UIView] = [:]

  func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "flutter_bedrock/privacy_screen", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "enable" else {
        result(FlutterMethodNotImplemented)
        return
      }
      self?.enable()
      result(true)
    }
    self.channel = channel
  }

  private func enable() {
    guard !enabled else { return }
    enabled = true
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(sceneWillDeactivate(_:)),
      name: UIScene.willDeactivateNotification, object: nil)
    center.addObserver(
      self, selector: #selector(sceneDidActivate(_:)),
      name: UIScene.didActivateNotification, object: nil)
  }

  @objc private func sceneWillDeactivate(_ notification: Notification) {
    guard let scene = notification.object as? UIWindowScene,
      let window = scene.windows.first(where: { $0.isKeyWindow }) ?? scene.windows.first
    else { return }
    let key = ObjectIdentifier(scene)
    guard covers[key] == nil else { return }
    let cover = makeCover(frame: window.bounds)
    window.addSubview(cover)
    covers[key] = cover
  }

  @objc private func sceneDidActivate(_ notification: Notification) {
    guard let scene = notification.object as? UIScene else { return }
    covers.removeValue(forKey: ObjectIdentifier(scene))?.removeFromSuperview()
  }

  private func makeCover(frame: CGRect) -> UIView {
    let launch = UIStoryboard(name: "LaunchScreen", bundle: nil)
      .instantiateInitialViewController()?.view
    let cover = launch ?? UIView()
    if cover.backgroundColor == nil { cover.backgroundColor = .systemBackground }
    cover.frame = frame
    cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    cover.accessibilityElementsHidden = true
    return cover
  }
}
```

- [ ] **Step 4: Native config check**

Run: `dart run tool/check_native_config.dart`
Expected: all settings OK (same count as before: 141).

- [ ] **Step 5: Commit**

```bash
git add android/app/src/main/kotlin/com/example/flutterbedrock/MainActivity.kt ios/Runner/AppDelegate.swift
git -c core.hooksPath=.githooks commit -m "feat: hide the app-switcher snapshot natively on Android 13+ and iOS" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

- [ ] **Step 6 (controller): Emulator suite**

The controller (not the implementer) runs, with `emulator-5554` awake (`adb shell input keyevent KEYCODE_WAKEUP`, `adb shell wm dismiss-keyguard`):

Run: `flutter test integration_test/bedrock_test.dart --flavor dev -d emulator-5554`
Expected: 8/8 flows pass, including the new `PrivacyScreenMode.native` assertion. Also open Recents once by hand (`adb shell input keyevent KEYCODE_APP_SWITCH`, then `adb exec-out screencap -p > recents.png`) on the dev build and look at the card: it should be blank. Record the result in the ledger.

---

### Task 8: Docs, changelog and roadmap

**Files:**
- Modify: `docs/security.md`, `docs/optional-capabilities.md`, `docs/error-handling-and-logging.md`, `docs/testing.md`, `README.md`, `CHANGELOG.md`, `docs/superpowers/2026-12-07-production-readiness-roadmap.md`

- [ ] **Step 1: `docs/security.md`**

1. Replace the first sentence of `## Not included` ("There is no certificate pinning.") with: "Certificate pinning and the privacy screen are opt-in (below). Screenshot blocking, root/jailbreak detection, a biometric app lock and WebView pinning are not included." Keep the rest of that paragraph, but drop its last sentence ("Add certificate pinning if your threat model needs it.").
2. Insert before `## Not included` two sections:

````markdown
## Privacy screen

`ENABLE_PRIVACY_SCREEN=true` (on in `.env.dev`, off elsewhere) hides app content in the app switcher, on every screen. Screenshots and screen recording keep working.

| Platform | Mode | How |
| --- | --- | --- |
| Android 13+ (API 33) | native | `setRecentsScreenshotEnabled(false)` in `MainActivity`: the Recents card is blank. |
| iOS | native | `AppDelegate.swift` covers the window with the launch screen when the scene deactivates and removes it when it activates. The cover also shows behind Control Center, the notification shade and the Face ID prompt. |
| Android 7-12 (API 24-32) | overlay | `PrivacyOverlay` paints the surface colour over the app while it is inactive, hidden or paused. Best effort: Android may capture the Recents snapshot before that frame. |

Startup asks the platform once (`enablePrivacyScreen`, `lib/app/composition/security_composition.dart`); a failed call falls back to the overlay with a warning. With the flag off no channel call is made and the overlay is not in the tree. To also block screenshots, add `FLAG_SECURE` in `MainActivity` (a product decision; it also blocks screen recording and some accessibility tools).

## Certificate pinning

`ENABLE_CERT_PINNING=true` checks pinned hosts before any request bytes are sent. Off by default in every flavor.

**What is covered.** Every dart:io `HttpClient`: the main Dio, the reachability probe and `NetworkImage`. `PinningHttpOverrides` becomes `HttpOverrides.global` at startup; its connection factory opens the TLS socket, lets normal certificate validation run, then compares the SHA-256 hash of the leaf certificate's public key (SPKI) with the host's pins. Hosts not in `CERT_PINS` connect normally. **Not covered:** native SDKs (Firebase and other plugins do their own networking), WebViews, platform `URLSession`/`OkHttp` code, and plain `http://` URLs. Pinned connections are always direct (no HTTP proxy).

**Configure.** In each `.env.<flavor>`:

```
ENABLE_CERT_PINNING=true
CERT_PINS=api.example.com:<current>,<backup>;cdn.example.com:<current>,<backup>
CERT_PINS_EXPIRE=2027-06-30
```

Each pin is the base64 SHA-256 of a public key. Get the current one from the live server:

```bash
openssl s_client -connect api.example.com:443 -servername api.example.com </dev/null 2>/dev/null \
  | openssl x509 -pubkey -noout | openssl pkey -pubin -outform der \
  | openssl dgst -sha256 -binary | openssl enc -base64
```

or from a key file: `openssl pkey -in backup_key.pem -pubout -outform der | openssl dgst -sha256 -binary | openssl enc -base64`. Startup refuses fewer than 2 pins per host, a pin that is not a 32-byte base64 hash, a bad date, and (in remote mode) an `API_BASE_URL` host that is not pinned. Pins are hashes of public keys, not secrets: committing them is fine.

**Backup key.** Generate a second key pair now, keep its private key offline (not on the server), and ship its pin next to the current one. If the server key is lost or compromised, you can move to the backup key without waiting for an app update.

**Rotation.**

1. Generate the next key pair and add its pin to `CERT_PINS` (keep the current and backup pins).
2. Release, and wait until most installs have that build (the force-update gate, docs/app-gates.md, can require it).
3. Issue the server certificate on the new key and deploy it.
4. In a later release, remove the retired key's pin. Keep at least 2 pins at all times.

Reusing the same key on renewal (for example certbot `--reuse-key`) keeps the pin unchanged; most CAs and ACME clients make a new key by default, so check before renewing.

**Expiry.** From `CERT_PINS_EXPIRE` (00:00 Kuala Lumpur time) the app stops enforcing pins and logs a warning, so a build nobody updated is not locked out by a rotation it never saw. Set it to roughly the planned key lifetime plus a margin, and move it forward in each release. Empty means pins are enforced forever. Expiry is checked at startup.

**When a pin does not match.** The socket is closed before the request is written, so no token or body leaves the device. The request fails with `CertificatePinningException`; `AppErrorView` shows "Can't connect securely. If you're on public or work Wi-Fi, try another network." The request is not retried, the offline banner does not show (the probe counts it as reachable), and a token refresh that fails this way keeps the session. The mismatch is logged as an error with the host and the received hash (never the expected pins); with crash reporting on it is sent as a non-fatal. A bad pin in a release locks every install out of that host, so test pins against staging first, and keep the force-update gate on a host that is not pinned with the same keys if you can.
````

- [ ] **Step 2: Other guides**

1. `docs/optional-capabilities.md`: add two rows to the table after the In-app review row:

```markdown
| Privacy screen | Decide whether switcher-only protection is enough (screenshots stay allowed) ([guide](security.md#privacy-screen)) | `lib/core/security/privacy_screen/`, the `PrivacyOverlay` wrapper in `lib/app/app.dart`, `enablePrivacyScreen` in bootstrap and the integration launch, the channel code in `MainActivity.kt` and `AppDelegate.swift` |
| Certificate pinning | Real pins for every flavor's hosts, an offline backup key, a rotation plan and `CERT_PINS_EXPIRE` ([guide](security.md#certificate-pinning)) | `lib/core/security/pinning/`, `installCertificatePinning` in bootstrap, `CertificatePinningException` and its checks (error mapper, retry, reachability, session refresh), `CERT_PINS*` keys |
```

2. `docs/error-handling-and-logging.md`: wherever the `AppException` subtypes are listed, add `CertificatePinningException` ("a pinned host's certificate did not match; not retried, not offline, keeps the session; see security.md#certificate-pinning"). Use `grep -n "NetworkException" docs/error-handling-and-logging.md` to find the list.
3. `docs/testing.md`: add a line under the relevant unit-test section: "TLS tests use the self-signed fixtures in `test/fixtures/tls` and `TlsTestServer` (`test/support/tls_fixtures.dart`), a real HTTPS server on 127.0.0.1; they run on every OS."
4. `README.md`: wherever the optional capabilities / env flags are listed (`grep -n "ENABLE_IN_APP_REVIEW\|In-app review" README.md`), add the privacy screen and certificate pinning in the same style, linking `docs/security.md`.

- [ ] **Step 3: `CHANGELOG.md`**

Insert under the header, above `## 2026-12-08 19:31 — Product services` (use the current Kuala Lumpur time; get it with `TZ=Asia/Kuala_Lumpur date '+%Y-%m-%d %H:%M'`):

```markdown
## 2026-12-08 HH:MM — Opt-in security

- Added: opt-in privacy screen (`ENABLE_PRIVACY_SCREEN`, on in `.env.dev`): app content is hidden in the app switcher on every screen — Android 13+ blanks the Recents card, iOS covers the window with the launch screen, Android 7-12 falls back to a Flutter overlay. Screenshots still work (docs/security.md#privacy-screen).
- Added: opt-in certificate pinning (`ENABLE_CERT_PINNING`, `CERT_PINS`, `CERT_PINS_EXPIRE`): leaf public-key (SPKI) pins per host, checked for every dart:io client before any request bytes are sent; at least 2 pins per host; an optional expiry date after which pins stop being enforced (docs/security.md#certificate-pinning).
- Added: `CertificatePinningException` with localized copy in `AppErrorView`; a pin failure is not retried, does not show the offline banner and keeps the session.
- Changed: `crypto` is a regular dependency (it was dev-only).
```

- [ ] **Step 4: Roadmap**

In `docs/superpowers/2026-12-07-production-readiness-roadmap.md`:

1. Status line (line 3): add "6 (opt-in security, PR #N)" to the done list and change "Next: sub-project 6, opt-in security." to "Next: sub-project 7, debug drawer." (The controller fills in the PR number after opening the PR.)
2. Status log table row 6: `| 6 | Opt-in security | Done | 2026-12-08 | PR #N | specs/2026-12-08-opt-in-security-design.md |` — match the column meaning of the existing row 5 exactly (read it first).
3. Under the carry-forward notes, after the sub-project 5 bullet, add a "Sub-project 6 (2026-12-08, PR #N)" bullet with: **What exists** (files from the File map above, the two flags and the `CERT_PINS*` keys, `docs/security.md`); **Deviations from the spec** (the four from the spec's "Changes after approval" section, plus anything the execution ledger records); **For sub-project 7** (the debug drawer can show the privacy mode from `privacyScreenModeProvider` and the pinning status, and list recent pin mismatches from the log); **Deferred** (real pins against a production host are untested; the iOS cover is compiled by CI but never seen on a device; the Android 24-32 overlay is best effort; native SDK and WebView traffic is not pinned); and mark sub-project 4's "For sub-project 6" probe note as closed (the probe is pinned through `HttpOverrides.global`).

- [ ] **Step 5: Verify links and commit**

Run: `dart run tool/check_architecture.dart && flutter test --no-pub test/tool`
Expected: PASS (the rulebook/doc guards run in `test/tool`).

```bash
git add docs CHANGELOG.md README.md
git -c core.hooksPath=.githooks commit -m "docs: document the privacy screen and certificate pinning" -m "Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>"
```

---

## Final verification (controller)

- `dart format --output=none --set-exit-if-changed lib test tool integration_test test_driver` → 0 changed
- `flutter analyze --fatal-infos --fatal-warnings` → No issues found!
- `flutter test --no-pub` → all pass (previous baseline: 1079 passed, 70 skipped)
- `dart run tool/check_architecture.dart`, `dart run tool/check_native_config.dart`, `dart run tool/check_design_tokens.dart`
- `flutter gen-l10n` then `git status` → no drift (ignore CRLF-only changes in `lib/l10n/generated`)
- Emulator: `flutter test integration_test/bedrock_test.dart --flavor dev -d emulator-5554` → 8/8
- PR CI: all checks green, including Build iOS (the only compile of `AppDelegate.swift`).
