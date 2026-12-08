import 'package:flutter_bedrock/core/notifications/push_tap_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a tap with no listener is kept, latest wins', () {
    final taps = PendingTapStream()
      ..add(const PushTap({'deepLink': '/items/1'}))
      ..add(const PushTap({'deepLink': '/items/2'}));
    expect(taps.takePending()?.data['deepLink'], '/items/2');
    expect(taps.takePending(), isNull, reason: 'taking clears it');
  });

  test('a tap with a listener is delivered, not kept', () async {
    final taps = PendingTapStream();
    final received = <PushTap>[];
    final subscription = taps.stream.listen(received.add);
    taps.add(const PushTap({'deepLink': '/items/1'}));
    await Future<void>.delayed(Duration.zero);
    expect(received.single.data['deepLink'], '/items/1');
    expect(taps.takePending(), isNull);
    await subscription.cancel();
  });
}
