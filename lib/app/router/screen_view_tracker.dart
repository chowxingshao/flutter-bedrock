import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:go_router/go_router.dart';

/// Reports a screen view for every new page, with the route pattern
/// (`/items/:id`), never the filled-in path or its query.
///
/// Listens to the router delegate rather than a `NavigatorObserver`, so
/// shell tab switches are reported too. A change of query alone (the Items
/// search box rewrites `?q=`) is not a new view. `App` starts it after the
/// first frame when analytics is on.
class ScreenViewTracker {
  ScreenViewTracker({
    required GoRouter router,
    required AnalyticsService analytics,
  }) : _router = router,
       _analytics = analytics;

  final GoRouter _router;
  final AnalyticsService _analytics;
  String? _lastPath;

  void start() {
    _router.routerDelegate.addListener(_onChange);
    _onChange();
  }

  void dispose() => _router.routerDelegate.removeListener(_onChange);

  void _onChange() {
    final GoRouterState state;
    try {
      state = _router.state;
    } on Object {
      // The not-found page has no matched route.
      return;
    }
    final pattern = state.fullPath;
    final path = state.uri.path;
    if (pattern == null || pattern.isEmpty || path == _lastPath) return;
    _lastPath = path;
    _analytics.screenView(pattern);
  }
}
