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
    ('wildcard host', '*.example.com:$_p1,$_p2'),
    ('scheme in host', 'https://a.com:$_p1,$_p2'),
    ('port in host', 'a.com:443:$_p1,$_p2'),
    ('inner whitespace in host', 'a b.com:$_p1,$_p2'),
    ('url-safe pin', "a.com:${_p1.replaceAll('/', '_')},$_p2"),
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
