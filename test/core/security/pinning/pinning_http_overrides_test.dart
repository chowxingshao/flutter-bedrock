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

class _ProxyEnvOverrides extends PinningHttpOverrides {
  _ProxyEnvOverrides(super.pins, {super.context});

  @override
  String findProxyFromEnvironment(Uri url, Map<String, String>? environment) =>
      'PROXY proxy.invalid:3128';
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
    final error = await withPins(
      {
        'localhost': {otherPin, ecPin},
      },
      () async {
        try {
          await _get(server.uri('localhost'));
          return null;
        } on Object catch (e) {
          return e;
        }
      },
    );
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
    final error = await HttpOverrides.runWithHttpOverrides(
      () async {
        try {
          await _get(server.uri('localhost'));
          return null;
        } on Object catch (e) {
          return e;
        }
      },
      PinningHttpOverrides(
        PinSet({
          'localhost': {otherPin, rsaPin},
        }),
      ),
    );
    expect(error, isA<HandshakeException>());
    expect(server.requests, 0);
  });

  test('an environment proxy is ignored: the request still succeeds', () async {
    // With a proxy HttpClient would send CONNECT over the already-TLS socket
    // and the request would fail; pinned clients must go direct.
    final body = await HttpOverrides.runWithHttpOverrides(
      () => _get(server.uri('localhost')),
      _ProxyEnvOverrides(
        PinSet({
          'localhost': {otherPin, rsaPin},
        }),
        context: clientContextTrusting('rsa'),
      ),
    );
    expect(body, 'ok');
    expect(server.requests, 1);
  });

  test('an onMismatch that throws does not mask the mismatch', () async {
    final error = await HttpOverrides.runWithHttpOverrides(
      () async {
        try {
          await _get(server.uri('localhost'));
          return null;
        } on Object catch (e) {
          return e;
        }
      },
      PinningHttpOverrides(
        PinSet({
          'localhost': {otherPin, ecPin},
        }),
        context: clientContextTrusting('rsa'),
        onMismatch: (_) => throw StateError('boom'),
      ),
    );
    expect(error, isA<CertificatePinMismatch>());
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(server.requests, 0);
  });
}
