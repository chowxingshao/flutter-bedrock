import 'dart:convert';

import 'package:flutter_bedrock/debug/token_expiry.dart';
import 'package:flutter_test/flutter_test.dart';

String _jwt(Map<String, Object?> payload) {
  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part(payload)}.c2lnbmF0dXJl';
}

/// A JWT whose payload is written out by hand, for JSON that jsonEncode
/// cannot emit (e.g. `1e999`, which decodes to infinity).
String _rawJwt(String payloadJson) {
  String part(String text) =>
      base64Url.encode(utf8.encode(text)).replaceAll('=', '');
  return '${part('{"alg":"HS256"}')}.${part(payloadJson)}.c2lnbmF0dXJl';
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

  test('an exp that is not a usable DateTime is unknown', () {
    expect(jwtExpiry(_jwt({'exp': 1e300})), isNull);
    expect(jwtExpiry(_rawJwt('{"exp":1e999}')), isNull);
    expect(jwtExpiry(_rawJwt('{"exp":-1e999}')), isNull);
    // Integer exp: exp * 1000 would wrap in 64-bit arithmetic.
    expect(jwtExpiry(_rawJwt('{"exp":18446744073709552}')), isNull);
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
