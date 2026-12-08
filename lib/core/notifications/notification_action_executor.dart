// Runs a notification action **one-tap in the background** — no app launch.
//
// On Android an action with `showsUserInterface: false` delivers the tap to
// this top-level `@pragma('vm:entry-point')` handler in a **separate isolate**;
// on iOS a non-`foreground` category action does the same. The isolate has no
// `Env`, no GetIt graph and no Riverpod, so everything here is self-contained: a
// bare Dio, the session token read from secure storage, base URL from prefs.

import 'dart:convert';
import 'dart:ui' show DartPluginRegistrant;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bedrock/core/notifications/notification_action_catalog.dart';
import 'package:flutter_bedrock/core/storage/key_value_store.dart';
import 'package:flutter_bedrock/core/storage/secure_storage.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The tray action-button handler (background isolate). Must be top-level +
/// `@pragma('vm:entry-point')`.
@pragma('vm:entry-point')
Future<void> notificationActionBackgroundHandler(
  NotificationResponse response,
) async {
  // A background isolate has NO registered plugins — without this,
  // SharedPreferences / FlutterSecureStorage throw MissingPluginException.
  DartPluginRegistrant.ensureInitialized();
  try {
    await runNotificationAction(response);
    // The isolate has no error handlers; surface anything while debugging.
    // ignore: avoid_catches_without_on_clauses
  } catch (e, st) {
    _log('handler threw: $e\n$st');
  }
}

/// Resolves the tapped action from the payload + `actionId`, maps it to a REST
/// call ([NotificationActionCatalog]), and runs it with the stored session.
/// Returns `true` on success.
Future<bool> runNotificationAction(NotificationResponse response) async {
  final actionId = response.actionId;
  final payload = response.payload;
  _log('tapped: actionId=$actionId, hasPayload=${payload != null}');
  if (actionId == null || payload == null || payload.isEmpty) return false;

  final data = _decode(payload);
  if (data == null) {
    _log('payload not a JSON object');
    return false;
  }

  final type = '${data['type'] ?? ''}';
  final resolved = NotificationActionCatalog.resolve(
    type: type,
    key: actionId,
    data: data,
  );
  if (resolved == null) {
    _log('no mapping for (type=$type, key=$actionId)');
    return false;
  }

  final body = resolved.inputField == null
      ? null
      : {resolved.inputField!: response.input ?? ''};

  final ok = await _run(
    method: resolved.method,
    path: resolved.path,
    body: body,
  );
  _log('result: ${ok ? 'success' : 'failed'}');
  return ok;
}

/// Calls the endpoint with the stored session token. Never throws.
///
/// Token refresh is `SessionRefreshInterceptor`'s job in the app isolate; this
/// background isolate does not refresh (out of scope), so with short-lived
/// access tokens a background action may get a 401 and simply fail. Any
/// tokens a background isolate persists are picked up by
/// `SessionManager.reload()` when the app resumes.
Future<bool> _run({
  required String method,
  required String path,
  Map<String, dynamic>? body,
}) async {
  final baseUrl = (await SharedPreferences.getInstance()).getString(
    PrefKeys.apiBaseUrl,
  );
  if (baseUrl == null || baseUrl.isEmpty) {
    _log('no apiBaseUrl in prefs');
    return false;
  }

  final secure = buildSecureStorage();
  final sessionToken = await secure.read(key: SecureStorageKeys.sessionToken);
  if (sessionToken == null || sessionToken.isEmpty) {
    _log('no session token');
    return false;
  }

  // Not certificate-pinned: HttpOverrides.global is per isolate and this
  // background isolate never installs PinningHttpOverrides. A project that
  // wires this up with pinning on must install it here (or not send tokens).
  // Non-throwing client (we inspect status codes ourselves).
  final dio = Dio(BaseOptions(baseUrl: baseUrl, validateStatus: (_) => true));

  try {
    _log('$method $baseUrl$path');
    final res = await dio.request<dynamic>(
      path,
      // Send an empty JSON object rather than null for a no-input action (e.g.
      // approve) — some backends bind a body and reject a missing one.
      data: body ?? const <String, dynamic>{},
      options: Options(
        method: method.toUpperCase(),
        headers: {'Authorization': 'Bearer $sessionToken'},
      ),
    );
    final status = res.statusCode ?? 0;
    _log('→ $status');
    return status >= 200 && status < 300;
    // Best-effort background call — swallow any network error rather than crash
    // the isolate; the feed stays the source of truth.
    // ignore: avoid_catches_without_on_clauses
  } catch (e) {
    _log('request error: $e');
    return false;
  }
}

Map<String, dynamic>? _decode(String payload) {
  try {
    final decoded = jsonDecode(payload);
    return decoded is Map<String, dynamic> ? decoded : null;
  } on FormatException {
    return null;
  }
}

/// Debug-only trace (background isolate has no AppLogger → device console,
/// visible via `flutter logs` / logcat).
void _log(String message) {
  if (kDebugMode) debugPrint('[notification-action] $message');
}
