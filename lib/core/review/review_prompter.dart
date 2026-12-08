import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/review/review_platform.dart';
import 'package:flutter_bedrock/core/review/review_policy.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';

/// Asks for an app-store review at a good moment
/// (docs/product-services.md). Call [recordSignificantEvent] when the user
/// completes something worthwhile, then [maybeRequestReview] at a happy
/// point. Never call [maybeRequestReview] from a button: use the store
/// listing ("Rate this app") for that.
abstract interface class ReviewPrompter {
  /// `false` for [DisabledReviewPrompter] (`ENABLE_IN_APP_REVIEW=false`).
  bool get isEnabled;

  Future<void> recordSignificantEvent();

  Future<void> maybeRequestReview();
}

/// `ENABLE_IN_APP_REVIEW=false`: does nothing and stores nothing.
class DisabledReviewPrompter implements ReviewPrompter {
  const DisabledReviewPrompter();

  @override
  bool get isEnabled => false;

  @override
  Future<void> recordSignificantEvent() async {}

  @override
  Future<void> maybeRequestReview() async {}
}

/// Asks only when [ReviewPolicy] allows it, at most once per session, in
/// the foreground, and when the platform says review is available. The OS
/// never says whether the prompt showed, so the cooldown counts attempts.
class PolicyReviewPrompter implements ReviewPrompter {
  PolicyReviewPrompter({
    required ReviewPolicy policy,
    required ReviewPlatform platform,
    required KeyValueStore store,
    required AppLogger logger,
    DateTime Function() now = DateTime.now,
    bool Function()? isForeground,
  }) : _policy = policy,
       _platform = platform,
       _store = store,
       _logger = logger,
       _now = now,
       _isForeground = isForeground ?? _appIsForeground {
    if (_store.getString(PrefKeys.reviewFirstSeen) == null) {
      unawaited(
        _store.setString(PrefKeys.reviewFirstSeen, _timestamp(_now())),
      );
    }
  }

  final ReviewPolicy _policy;
  final ReviewPlatform _platform;
  final KeyValueStore _store;
  final AppLogger _logger;
  final DateTime Function() _now;
  final bool Function() _isForeground;
  bool _askedThisSession = false;

  static bool _appIsForeground() {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  static String _timestamp(DateTime time) => time.toUtc().toIso8601String();

  @override
  bool get isEnabled => true;

  @override
  Future<void> recordSignificantEvent() async {
    final count = _store.getInt(PrefKeys.reviewSignificantEvents) ?? 0;
    await _store.setInt(PrefKeys.reviewSignificantEvents, count + 1);
  }

  @override
  Future<void> maybeRequestReview() async {
    if (_askedThisSession || !_isForeground()) return;
    final now = _now();
    if (!_policy.isEligible(_state(now), now)) return;
    _askedThisSession = true;
    try {
      if (!await _platform.isAvailable()) return;
      await _platform.requestReview();
    } on Object catch (error) {
      _logger.warning(
        'In-app review failed',
        context: {'error': error.runtimeType.toString()},
      );
      return;
    }
    await _store.setString(PrefKeys.reviewLastRequested, _timestamp(now));
    await _store.setInt(PrefKeys.reviewSignificantEvents, 0);
  }

  ReviewState _state(DateTime now) => ReviewState(
    firstSeen:
        DateTime.tryParse(_store.getString(PrefKeys.reviewFirstSeen) ?? '') ??
        now,
    significantEvents: _store.getInt(PrefKeys.reviewSignificantEvents) ?? 0,
    lastRequested: DateTime.tryParse(
      _store.getString(PrefKeys.reviewLastRequested) ?? '',
    ),
  );
}
