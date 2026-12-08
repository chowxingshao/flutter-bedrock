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
      // Direct only: a proxy would tunnel over the already-TLS socket.
      ..findProxy = ((_) => 'DIRECT')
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
      try {
        onMismatch?.call(mismatch);
      } on Object catch (_) {
        // A failing callback must never replace the mismatch.
      }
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
