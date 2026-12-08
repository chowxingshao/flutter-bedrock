import 'package:flutter_bedrock/core/analytics/analytics_service.dart';
import 'package:flutter_bedrock/core/session/session_manager.dart';

/// Keeps the analytics user id in step with the session: the opaque
/// `CurrentUser.id` after sign-in, `null` after sign-out. Never the email or
/// display name. `App` starts it when analytics and auth are both on.
class AnalyticsUserBinding {
  AnalyticsUserBinding({
    required SessionManager session,
    required AnalyticsService analytics,
  }) : _session = session,
       _analytics = analytics;

  final SessionManager _session;
  final AnalyticsService _analytics;
  bool _synced = false;
  String? _last;

  void start() {
    _session.addListener(_sync);
    _sync();
  }

  void dispose() => _session.removeListener(_sync);

  void _sync() {
    final user = _session.currentUser;
    // Signed in but the user is not loaded yet (an offline restore): keep
    // the id already sent rather than clearing it.
    if (user == null && _session.isAuthenticated && _synced) return;
    final id = user?.id;
    if (_synced && id == _last) return;
    _synced = true;
    _last = id;
    _analytics.setUserId(id);
  }
}
