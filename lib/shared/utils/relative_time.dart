import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:intl/intl.dart';

/// A human "time ago" for a timestamp: within the same day it counts up elapsed
/// time (Just now → seconds → minutes → hours); then "Yesterday", "N days ago"
/// (up to 3), and finally an absolute date.
///
/// Uses the shared `momentTime*` localizations (they read the same everywhere).
String relativeTimeAgo(AppLocalizations l10n, DateTime time) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final that = DateTime(time.year, time.month, time.day);
  final dayDiff = today.difference(that).inDays;

  if (dayDiff <= 0) {
    // Same calendar day (or a future clock skew) → elapsed time.
    final diff = now.difference(time);
    if (diff.inSeconds < 5) return l10n.momentTimeJustNow;
    if (diff.inSeconds < 60) return l10n.momentTimeSeconds(diff.inSeconds);
    if (diff.inMinutes < 60) return l10n.momentTimeMinutes(diff.inMinutes);
    return l10n.momentTimeHours(diff.inHours);
  }
  if (dayDiff == 1) return l10n.momentTimeYesterday;
  if (dayDiff <= 3) return l10n.momentTimeDays(dayDiff);
  return DateFormat.yMMMd().format(time);
}

/// A compact "time ago" — `11m`, `1h`, `2d`, `3w`, else a short date. Sub-minute
/// falls back to the localized "just now"; the unit letters aren't translated.
String relativeTimeShort(AppLocalizations l10n, DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return l10n.momentTimeJustNow;
  if (diff.inHours < 1) return '${diff.inMinutes}m';
  if (diff.inDays < 1) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';
  if (diff.inDays < 28) return '${diff.inDays ~/ 7}w';
  return DateFormat.MMMd().format(time);
}
