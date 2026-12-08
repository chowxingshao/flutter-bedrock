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
  late HttpOverrides? previous;
  setUp(() {
    previous = HttpOverrides.current;
    HttpOverrides.global = null;
  });
  tearDown(() => HttpOverrides.global = previous);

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
