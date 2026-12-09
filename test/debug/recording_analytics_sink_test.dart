import 'package:flutter_bedrock/debug/recording_analytics_sink.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keeps the newest events up to capacity and notifies', () async {
    var tick = 0;
    final sink = RecordingAnalyticsSink(
      capacity: 3,
      now: () => DateTime(2026, 12, 9, 10, 0, tick++),
    );
    var notified = 0;
    sink.addListener(() => notified++);
    for (var i = 0; i < 4; i++) {
      await sink.logEvent('e$i', {'i': i});
    }
    await sink.logScreenView('/items');
    expect(sink.events.map((e) => e.name), ['screen_view', 'e3', 'e2']);
    expect(sink.events.first.params, {'screen': '/items'});
    expect(notified, 5);
    expect(() => sink.events.add(sink.events.first), throwsUnsupportedError);
  });

  test('user ids and collection changes are not recorded', () async {
    final sink = RecordingAnalyticsSink();
    await sink.setUserId('user-42');
    await sink.setCollectionEnabled(enabled: false);
    expect(sink.events, isEmpty);
  });
}
