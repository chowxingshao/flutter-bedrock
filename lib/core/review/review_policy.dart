import 'package:flutter/foundation.dart';

/// What the review policy knows about this install.
@immutable
class ReviewState {
  const ReviewState({
    required this.firstSeen,
    required this.significantEvents,
    this.lastRequested,
  });

  /// The first launch with in-app review on.
  final DateTime firstSeen;

  /// Significant events since the last ask.
  final int significantEvents;

  /// The last time the app asked, if ever.
  final DateTime? lastRequested;
}

/// When the app may ask for a review (docs/product-services.md). The OS
/// applies its own quota on top: an eligible ask may show nothing.
@immutable
class ReviewPolicy {
  const ReviewPolicy({
    required this.minDaysInstalled,
    required this.minSignificantEvents,
    required this.cooldownDays,
  });

  final int minDaysInstalled;
  final int minSignificantEvents;
  final int cooldownDays;

  bool isEligible(ReviewState state, DateTime now) {
    if (now.difference(state.firstSeen) < Duration(days: minDaysInstalled)) {
      return false;
    }
    if (state.significantEvents < minSignificantEvents) return false;
    final last = state.lastRequested;
    return last == null || now.difference(last) >= Duration(days: cooldownDays);
  }
}
