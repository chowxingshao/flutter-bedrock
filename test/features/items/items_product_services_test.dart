import 'package:flutter/material.dart';
import 'package:flutter_bedrock/app/router/routes.dart';
import 'package:flutter_bedrock/core/analytics/analytics_scrubber.dart';
import 'package:flutter_bedrock/core/di/providers.dart';
import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_bedrock/core/remote_config/remote_config.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/features/items/analytics/items_events.dart';
import 'package:flutter_bedrock/features/items/config/items_config.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/analytics_fakes.dart';
import '../../support/pump_router.dart';
import '../../support/remote_config_fakes.dart';
import '../../support/review_fakes.dart';

void main() {
  test('the declared event and key follow the naming rules', () {
    final event = ItemsEvents.created(status: 'active');
    expect(AnalyticsScrubber.isValidName(event.name), isTrue);
    expect(event.params.keys.every(AnalyticsScrubber.isValidName), isTrue);
    expect(ConfigKey.isValidName(ItemsConfig.createEnabled.name), isTrue);
  });

  test('the demo backend serves the key with its default', () {
    expect(
      MockBackend.defaultRemoteConfig[ItemsConfig.createEnabled.name],
      ItemsConfig.createEnabled.defaultValue,
    );
  });

  testWidgets('remote config can hide New item, and bring it back live', (
    tester,
  ) async {
    final source = FakeConfigSource()
      ..next = {ItemsConfig.createEnabled.name: false};
    final config = CachedRemoteConfig(
      store: await storeWithConfig(),
      logger: quietLogger(),
      source: source,
    );
    addTearDown(config.dispose);
    await pumpRouter(
      tester,
      Routes.home,
      overrides: [remoteConfigProvider.overrideWithValue(config)],
    );
    // App fetched after the first frame.
    expect(source.calls, 1);
    expect(find.text('New item'), findsNothing);

    source.next = {ItemsConfig.createEnabled.name: true};
    await config.refresh(force: true);
    await tester.pumpAndSettle();
    expect(find.text('New item'), findsOneWidget);
  });

  testWidgets('saving a new item logs it and may ask for a review', (
    tester,
  ) async {
    final analytics = RecordingAnalyticsService();
    final review = RecordingReviewPrompter();
    await pumpRouter(
      tester,
      Routes.itemNew,
      overrides: [
        analyticsProvider.overrideWithValue(analytics),
        reviewPrompterProvider.overrideWithValue(review),
      ],
    );
    await tester.enterText(find.byType(TextFormField).first, 'Lamp shade');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(analytics.events, [ItemsEvents.created(status: 'active')]);
    expect(review.calls, ['record', 'maybe']);
  });

  testWidgets('editing an item neither logs nor asks', (tester) async {
    final analytics = RecordingAnalyticsService();
    final review = RecordingReviewPrompter();
    await pumpRouter(
      tester,
      Routes.itemEditPath('1'),
      overrides: [
        analyticsProvider.overrideWithValue(analytics),
        reviewPrompterProvider.overrideWithValue(review),
      ],
    );
    await tester.enterText(find.byType(TextFormField).first, 'Desk lamp 2');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(analytics.events, isEmpty);
    expect(review.calls, isEmpty);
  });
}
