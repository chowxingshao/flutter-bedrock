import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/app_motion.dart';
import 'package:flutter/material.dart';
import 'package:motor/motor.dart';

/// A number that counts (decelerating, no bounce) to its new [value] instead
/// of jumping — response motion, so it retargets from whatever it's
/// currently showing when [value] changes (a date-range change, a data
/// refresh), rather than restarting from 0 every time.
///
/// Settles instantly on its very first build instead of counting up from 0
/// — most call sites (a stat tile, an entitlement balance) want the number
/// to just *be* correct the moment it first appears, and only count on a
/// later change. Pass [animateOnFirstBuild] to count up on mount instead.
///
/// **Never inside a `ListView.builder` row** — a recycled element would
/// count from an unrelated row's last value instead of settling at its own
/// (the same recycling hazard documented on `AppReveal`). Use it on a
/// fixed/above-the-fold tile, not a scrolled list item.
class AppAnimatedNumber extends StatelessWidget {
  const AppAnimatedNumber({
    required this.value,
    this.format,
    this.style,
    this.placeholder = '—',
    this.animateOnFirstBuild = false,
    super.key,
  });

  /// The number to display. `null` shows [placeholder] instead, with no
  /// motion (there's nothing to count from/to yet).
  final num? value;

  /// Formats the (possibly mid-count) value for display. Defaults to a
  /// rounded integer — pass e.g. `(v) => formatLeaveDays(v.toDouble())` for a
  /// decimal balance.
  final String Function(num value)? format;

  final TextStyle? style;

  /// Shown in place of the count when [value] is null.
  final String placeholder;

  /// Count up from 0 on the very first build instead of settling instantly.
  final bool animateOnFirstBuild;

  @override
  Widget build(BuildContext context) {
    final target = value;
    if (target == null) {
      return Text(placeholder, style: style);
    }
    // No count-up animation at all under reduced motion — a decelerating
    // count is still motion, and there's a correct final value to just show.
    if (context.reduceMotion) {
      return Text(_display(target), style: style);
    }

    return SingleMotionBuilder(
      motion: AppMotion.count,
      value: target.toDouble(),
      from: animateOnFirstBuild ? 0 : target.toDouble(),
      builder: (context, animated, _) => Text(_display(animated), style: style),
    );
  }

  String _display(num v) => format?.call(v) ?? v.round().toString();
}
