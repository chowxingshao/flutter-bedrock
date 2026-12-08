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
