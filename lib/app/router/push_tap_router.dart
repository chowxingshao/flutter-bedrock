import 'dart:async';

import 'package:flutter_bedrock/app/router/push_tap_location.dart';
import 'package:flutter_bedrock/app/router/route_policy.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/notifications/push_tap_source.dart';
import 'package:go_router/go_router.dart';

/// Opens the page a tapped notification names (docs/deep-links.md).
///
/// Tabs are opened with `go`; any other route is pushed over the current
/// page, so Back returns and an open form is kept. Sign-in and permissions
/// are left to the router's redirect. A link [pushTapLocation] refuses is
/// logged and ignored. A tap that arrives before the router has parsed its
/// first route (cold start) waits for it.
class PushTapRouter {
  PushTapRouter({
    required PushTapSource source,
    required GoRouter router,
    required AppLogger logger,
  }) : _source = source,
       _router = router,
       _logger = logger;

  final PushTapSource _source;
  final GoRouter _router;
  final AppLogger _logger;
  StreamSubscription<PushTap>? _subscription;
  String? _queued;

  void start() {
    final pending = _source.takePendingTap();
    if (pending != null) _handle(pending);
    _subscription = _source.onNotificationTap.listen(_handle);
  }

  void dispose() {
    unawaited(_subscription?.cancel());
    if (_queued != null) {
      _router.routerDelegate.removeListener(_openQueued);
      _queued = null;
    }
  }

  void _handle(PushTap tap) {
    final location = pushTapLocation(tap.data);
    if (location == null) {
      final raw = tap.data['deepLink'];
      _logger.info('Push tap ignored: ${describeForLog(raw)}');
      return;
    }
    if (_router.routerDelegate.currentConfiguration.isEmpty) {
      if (_queued == null) _router.routerDelegate.addListener(_openQueued);
      _queued = location;
      return;
    }
    _open(location);
  }

  /// The untrusted [raw] link as a short, single log line: at most
  /// [_maxLoggedLength] characters (then `…`), with control characters and
  /// line separators shown as `?` so a payload cannot forge log lines.
  static String describeForLog(Object? raw) {
    if (raw == null) return '(no deepLink)';
    final runes = raw.toString().runes;
    final kept = String.fromCharCodes(runes.take(_maxLoggedLength));
    final clean = kept.replaceAll(_unprintable, '?');
    return runes.length > _maxLoggedLength ? '$clean\u2026' : clean;
  }

  static const _maxLoggedLength = 200;
  static final _unprintable = RegExp(r'[\x00-\x1F\x7F-\x9F\u2028\u2029]');

  void _openQueued() {
    final location = _queued;
    if (location == null ||
        _router.routerDelegate.currentConfiguration.isEmpty) {
      return;
    }
    _router.routerDelegate.removeListener(_openQueued);
    _queued = null;
    _open(location);
  }

  /// Opens [location] the way a notification tap does: a shell tab with
  /// `go`, any other route pushed over the current page.
  static void openLocation(GoRouter router, String location) {
    if (policyFor(Uri.parse(location).path)?.shellTab ?? false) {
      router.go(location);
    } else {
      unawaited(router.push<void>(location));
    }
  }

  void _open(String location) => openLocation(_router, location);
}
