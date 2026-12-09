import 'package:flutter_bedrock/debug/debug_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats times and remaining durations', () {
    expect(formatDebugTime(null), '—');
    expect(
      formatDebugTime(DateTime(2026, 12, 9, 7, 5, 3)),
      '2026-12-09 07:05:03',
    );
    final now = DateTime(2026, 12, 9, 10);
    expect(
      formatDebugRemaining(now.add(const Duration(seconds: 40)), now),
      'in 40s',
    );
    expect(
      formatDebugRemaining(now.add(const Duration(hours: 1, minutes: 2)), now),
      'in 1h 2m',
    );
    expect(
      formatDebugRemaining(now.add(const Duration(days: 6, hours: 3)), now),
      'in 6d 3h',
    );
    expect(
      formatDebugRemaining(now.subtract(const Duration(minutes: 3)), now),
      'expired 3m ago',
    );
  });
}
