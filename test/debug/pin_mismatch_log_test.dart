import 'package:flutter_bedrock/debug/pin_mismatch_log.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keeps the newest mismatches up to capacity', () {
    final log = PinMismatchLog(capacity: 2);
    var notified = 0;
    log
      ..addListener(() => notified++)
      ..record(host: 'a.example.com', receivedPin: 'p1')
      ..record(host: 'b.example.com', receivedPin: 'p2')
      ..record(host: 'c.example.com', receivedPin: 'p3');
    expect(log.entries.map((e) => e.host), ['c.example.com', 'b.example.com']);
    expect(notified, 3);
  });
}
