import 'package:flutter_bedrock/core/review/review_platform.dart';
import 'package:flutter_bedrock/core/review/review_prompter.dart';

class FakeReviewPlatform implements ReviewPlatform {
  bool available = true;
  Error? error;
  int availabilityChecks = 0;
  int requests = 0;

  @override
  Future<bool> isAvailable() async {
    availabilityChecks++;
    return available;
  }

  @override
  Future<void> requestReview() async {
    final failure = error;
    if (failure != null) throw failure;
    requests++;
  }
}

/// An enabled [ReviewPrompter] that records the order of calls.
class RecordingReviewPrompter implements ReviewPrompter {
  final calls = <String>[];

  @override
  bool get isEnabled => true;

  @override
  Future<void> recordSignificantEvent() async => calls.add('record');

  @override
  Future<void> maybeRequestReview() async => calls.add('maybe');
}
