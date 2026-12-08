import 'package:flutter_bedrock/core/review/review_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const policy = ReviewPolicy(
    minDaysInstalled: 3,
    minSignificantEvents: 3,
    cooldownDays: 90,
  );
  final installed = DateTime.utc(2026);
  const day = Duration(days: 1);
  const second = Duration(seconds: 1);

  ReviewState state({int events = 3, DateTime? last}) => ReviewState(
    firstSeen: installed,
    significantEvents: events,
    lastRequested: last,
  );

  final cases = <(String, ReviewState, DateTime, bool)>[
    (
      'one second short of the install age',
      state(),
      installed.add(day * 3 - second),
      false,
    ),
    ('exactly the install age', state(), installed.add(day * 3), true),
    ('one event short', state(events: 2), installed.add(day * 10), false),
    (
      'more events than needed',
      state(events: 9),
      installed.add(day * 10),
      true,
    ),
    (
      'one second inside the cooldown',
      state(last: installed.add(day * 10)),
      installed.add(day * 100 - second),
      false,
    ),
    (
      'exactly the cooldown',
      state(last: installed.add(day * 10)),
      installed.add(day * 100),
      true,
    ),
  ];
  for (final (name, s, now, expected) in cases) {
    test(name, () => expect(policy.isEligible(s, now), expected));
  }

  test('zero install days allows the first day', () {
    const eager = ReviewPolicy(
      minDaysInstalled: 0,
      minSignificantEvents: 1,
      cooldownDays: 1,
    );
    expect(
      eager.isEligible(
        ReviewState(firstSeen: installed, significantEvents: 1),
        installed,
      ),
      isTrue,
    );
  });
}
