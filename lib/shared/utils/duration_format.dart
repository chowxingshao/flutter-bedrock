import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter/widgets.dart';

/// Humanises a sub-day [duration] as localized text — e.g. `"45 minutes"`,
/// `"2 hours"`, or `"2 hours 30 minutes"`. For multi-day spans, callers show a
/// date range instead. Uses the shared `eventDuration*` strings.
String humanizeDuration(BuildContext context, Duration duration) {
  final l10n = context.l10n;
  final minutes = duration.inMinutes;
  if (minutes < 60) return l10n.eventDurationMinutes(minutes);
  final hours = minutes ~/ 60;
  final mins = minutes % 60;
  if (mins == 0) return l10n.eventDurationHours(hours);
  return '${l10n.eventDurationHours(hours)} ${l10n.eventDurationMinutes(mins)}';
}
