import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/app_motion.dart';
import 'package:motor/motor.dart';

String _round(double value) => value.round().toString();

/// A number that counts to each new [value]: totals, points, stats.
///
/// ```dart
/// AppCountUp(value: cart.total, format: (v) => currency.format(v))
/// AppCountUp(value: points, from: 0) // counts up on first show
/// ```
///
/// * Without [from], the first build shows [value]; with it, it counts from
///   [from] on mount.
/// * A new value mid-count retargets smoothly (Motor, `AppMotion.count`).
/// * Tabular figures keep digits from jittering. Screen readers hear only the
///   final formatted value. Under reduced motion it jumps to the value.
class AppCountUp extends StatelessWidget {
  const AppCountUp({
    required this.value,
    this.from,
    this.format,
    this.style,
    super.key,
  });

  final num value;
  final num? from;

  /// Formats each frame's number; default rounds to an integer.
  final String Function(double value)? format;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final format = this.format ?? _round;
    final figures = (style ?? const TextStyle()).copyWith(
      fontFeatures: [
        ...?style?.fontFeatures,
        const FontFeature.tabularFigures(),
      ],
    );
    return Semantics(
      label: format(value.toDouble()),
      excludeSemantics: true,
      // Not Motor's NoMotion: it holds the start value and never reaches the
      // target, so reduced motion renders the value directly.
      child: context.reduceMotion
          ? Text(format(value.toDouble()), style: figures)
          : SingleMotionBuilder(
              motion: AppMotion.count,
              value: value.toDouble(),
              from: from?.toDouble(),
              builder: (context, current, _) =>
                  Text(format(current), style: figures),
            ),
    );
  }
}
