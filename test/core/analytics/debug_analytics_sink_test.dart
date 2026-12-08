import 'package:flutter_bedrock/core/analytics/debug_analytics_sink.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/analytics_fakes.dart';

void main() {
  test('logs events and screen views, never the user id', () async {
    final logger = quietLogger();
    final sink = DebugAnalyticsSink(logger);
    await sink.logEvent('item_created', {'status': 'active'});
    await sink.logScreenView('/items/:id');
    await sink.setUserId('secret-user-42');
    await sink.setCollectionEnabled(enabled: false);
    final text = logText(logger);
    expect(text, contains('analytics: item_created'));
    expect(text, contains('status'));
    expect(text, contains('analytics: screen_view /items/:id'));
    expect(text, contains('analytics: user id set'));
    expect(text, contains('analytics: collection off'));
    expect(text, isNot(contains('secret-user-42')));
  });
}
