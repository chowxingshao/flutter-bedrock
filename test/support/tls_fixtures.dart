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
