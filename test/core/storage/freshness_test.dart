import 'package:flutter_bedrock/core/storage/freshness.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 4, 12);
  final policy = FreshnessPolicy(
    maxAge: const Duration(minutes: 1),
    maxStale: const Duration(days: 7),
    now: () => now,
  );

  test('younger than maxAge is fresh', () {
    expect(policy.of(now), Freshness.fresh);
    expect(
      policy.of(now.subtract(const Duration(seconds: 59))),
      Freshness.fresh,
    );
  });

  test('from maxAge up to maxStale is stale', () {
    expect(
      policy.of(now.subtract(const Duration(minutes: 1))),
      Freshness.stale,
    );
    expect(
      policy.of(now.subtract(const Duration(days: 7, seconds: -1))),
      Freshness.stale,
    );
  });

  test('maxStale or older is expired', () {
    expect(policy.of(now.subtract(const Duration(days: 7))), Freshness.expired);
    expect(
      policy.of(now.subtract(const Duration(days: 30))),
      Freshness.expired,
    );
  });

  test('a time in the future counts as fresh', () {
    expect(policy.of(now.add(const Duration(hours: 1))), Freshness.fresh);
  });
}
