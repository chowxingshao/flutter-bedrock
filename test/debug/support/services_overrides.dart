import 'dart:async';

import 'package:flutter_bedrock/core/analytics/analytics_event.dart';
import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:flutter_bedrock/core/network/connectivity/connectivity_service.dart';
import 'package:flutter_bedrock/core/review/review_prompter.dart';

/// Valid 32-byte base64 pins (same as test/core/security/pinning).
const testPin1 = 'hDNM8RXZ7xilMRfAZ34r1/WxY2uzAifxPUdrARDnEoc=';
const testPin2 = 'r2H+ZgB7eC4qvLPOCJe1Mi5pHS6jFkrmTm3Az9wK4Jw=';

/// An analytics service that is on.
class EnabledAnalytics implements AnalyticsService {
  EnabledAnalytics({this.consentGiven = true});

  final bool consentGiven;

  @override
  bool get isEnabled => true;

  @override
  bool get consented => consentGiven;

  @override
  void log(AnalyticsEvent event) {}

  @override
  void screenView(String pattern) {}

  @override
  void setUserId(String? id) {}

  @override
  Future<void> setConsent({required bool value}) async {}
}

/// A review prompter that is on and does nothing.
class EnabledReviewPrompter implements ReviewPrompter {
  const EnabledReviewPrompter();

  @override
  bool get isEnabled => true;

  @override
  Future<void> recordSignificantEvent() async {}

  @override
  Future<void> maybeRequestReview() async {}
}

/// An interface-level connectivity fake.
class FakeInterface implements ConnectivityService {
  FakeInterface({this.up = true});

  bool up;

  @override
  Future<bool> isOnline() async => up;

  @override
  Stream<bool> get onlineChanges => const Stream.empty();
}
