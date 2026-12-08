import 'package:flutter/foundation.dart';

/// One analytics event: a snake_case [name] and primitive [params]
/// (`String`, `num` or `bool`).
///
/// Features declare their events as named constructors in their own folder,
/// so one file shows what a feature tracks:
///
/// ```dart
/// abstract final class ItemsEvents {
///   static AnalyticsEvent created({required String status}) =>
///       AnalyticsEvent('item_created', {'status': status});
/// }
/// ```
@immutable
class AnalyticsEvent {
  const AnalyticsEvent(this.name, [this.params = const {}]);

  final String name;
  final Map<String, Object> params;

  @override
  bool operator ==(Object other) =>
      other is AnalyticsEvent &&
      other.name == name &&
      mapEquals(other.params, params);

  @override
  int get hashCode => Object.hash(
    name,
    Object.hashAllUnordered(
      params.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );

  @override
  String toString() => 'AnalyticsEvent($name, $params)';
}
