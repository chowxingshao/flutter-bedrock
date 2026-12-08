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
