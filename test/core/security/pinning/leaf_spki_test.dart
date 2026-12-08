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
    expect(
      () => subjectPublicKeyInfo(const [0x02, 0x01, 0x00]),
      throwsFormatException,
    );
    final truncated = certificateDer('rsa').sublist(0, 40);
    expect(() => subjectPublicKeyInfo(truncated), throwsFormatException);
  });
}
