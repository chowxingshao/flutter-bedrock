import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('demo tokens report issue time plus their lifetime', () {
    final issued = DateTime(2026, 12, 9, 9);
    final backend = MockBackend(clock: () => issued);
    final issuedMillis = issued.millisecondsSinceEpoch;
    expect(
      backend.tokenExpiresAt('demo.a.$issuedMillis.1'),
      issued.add(backend.accessTokenLifetime),
    );
    expect(
      backend.tokenExpiresAt('demo.r.$issuedMillis.1'),
      issued.add(backend.refreshTokenLifetime),
    );
  });

  test('anything else is unknown', () {
    final backend = MockBackend();
    for (final token in ['', 'a.b.c', 'demo.x.1.1', 'demo.a.notanumber.1']) {
      expect(backend.tokenExpiresAt(token), isNull, reason: token);
    }
  });
}
