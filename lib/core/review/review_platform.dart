import 'package:in_app_review/in_app_review.dart';

/// The OS review prompt, behind an interface so tests never touch the
/// plugin.
abstract interface class ReviewPlatform {
  Future<bool> isAvailable();
  Future<void> requestReview();
}

/// `in_app_review`. Android needs the Play Store; iOS shows nothing through
/// TestFlight (docs/product-services.md, "Testing the prompt").
class InAppReviewPlatform implements ReviewPlatform {
  const InAppReviewPlatform();

  @override
  Future<bool> isAvailable() => InAppReview.instance.isAvailable();

  @override
  Future<void> requestReview() => InAppReview.instance.requestReview();
}
