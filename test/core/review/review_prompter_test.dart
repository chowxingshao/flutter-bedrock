import 'package:flutter_bedrock/core/review/review_policy.dart';
import 'package:flutter_bedrock/core/review/review_prompter.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/analytics_fakes.dart';
import '../../support/review_fakes.dart';

void main() {
  const policy = ReviewPolicy(
    minDaysInstalled: 3,
    minSignificantEvents: 2,
    cooldownDays: 90,
  );
  final installed = DateTime.utc(2026);
  late KeyValueStore store;
  late FakeReviewPlatform platform;
  late DateTime now;
  late bool foreground;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store = await KeyValueStore.create();
    platform = FakeReviewPlatform();
    now = installed;
    foreground = true;
  });

  PolicyReviewPrompter prompter() => PolicyReviewPrompter(
    policy: policy,
    platform: platform,
    store: store,
    logger: quietLogger(),
    now: () => now,
    isForeground: () => foreground,
  );

  Future<PolicyReviewPrompter> eligible() async {
    final p = prompter();
    await p.recordSignificantEvent();
    await p.recordSignificantEvent();
    now = installed.add(const Duration(days: 3));
    return p;
  }

  test('the disabled prompter is off and does nothing', () async {
    const disabled = DisabledReviewPrompter();
    expect(disabled.isEnabled, isFalse);
    await disabled.recordSignificantEvent();
    await disabled.maybeRequestReview();
  });

  test('records first launch once and counts events', () async {
    prompter();
    expect(
      store.getString(PrefKeys.reviewFirstSeen),
      '2026-01-01T00:00:00.000Z',
    );
    now = installed.add(const Duration(days: 5));
    final p = prompter();
    expect(
      store.getString(PrefKeys.reviewFirstSeen),
      '2026-01-01T00:00:00.000Z',
    );
    await p.recordSignificantEvent();
    await p.recordSignificantEvent();
    expect(store.getInt(PrefKeys.reviewSignificantEvents), 2);
  });

  test('not eligible: the platform is never asked', () async {
    final p = prompter();
    await p.recordSignificantEvent();
    now = installed.add(const Duration(days: 30));
    await p.maybeRequestReview();
    expect(platform.availabilityChecks, 0);
    expect(platform.requests, 0);
  });

  test('eligible: asks once, records the ask and resets the count', () async {
    final p = await eligible();
    await p.maybeRequestReview();
    expect(platform.requests, 1);
    expect(
      store.getString(PrefKeys.reviewLastRequested),
      '2026-01-04T00:00:00.000Z',
    );
    expect(store.getInt(PrefKeys.reviewSignificantEvents), 0);
  });

  test('asks at most once per session', () async {
    final p = await eligible();
    await p.maybeRequestReview();
    await p.recordSignificantEvent();
    await p.recordSignificantEvent();
    now = now.add(const Duration(days: 200));
    await p.maybeRequestReview();
    expect(platform.requests, 1);
  });

  test('never asks in the background', () async {
    final p = await eligible();
    foreground = false;
    await p.maybeRequestReview();
    expect(platform.availabilityChecks, 0);
    expect(platform.requests, 0);
  });

  test('an unavailable platform: no ask and no state change', () async {
    final p = await eligible();
    platform.available = false;
    await p.maybeRequestReview();
    expect(platform.requests, 0);
    expect(store.getString(PrefKeys.reviewLastRequested), isNull);
    expect(store.getInt(PrefKeys.reviewSignificantEvents), 2);
  });

  test('a platform error is logged and swallowed', () async {
    final logger = quietLogger();
    final p = PolicyReviewPrompter(
      policy: policy,
      platform: platform..error = StateError('play store down'),
      store: store,
      logger: logger,
      now: () => now,
      isForeground: () => true,
    );
    await p.recordSignificantEvent();
    await p.recordSignificantEvent();
    now = installed.add(const Duration(days: 3));
    await p.maybeRequestReview();
    expect(logText(logger), contains('In-app review failed'));
    expect(store.getString(PrefKeys.reviewLastRequested), isNull);
  });
}
