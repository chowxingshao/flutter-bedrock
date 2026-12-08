import 'package:flutter_bedrock/core/analytics/analytics_event.dart';

/// Everything the Items feature reports to analytics
/// (docs/product-services.md). Add a named constructor per event; keep
/// params free of personal data.
abstract final class ItemsEvents {
  /// A new item was saved. [status] is `active` or `archived`.
  static AnalyticsEvent created({required String status}) =>
      AnalyticsEvent('item_created', {'status': status});
}
