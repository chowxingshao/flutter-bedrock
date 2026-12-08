// This service is consumed only through Riverpod (code-generated providers) and
// the GetIt service locator — runtime indirection that `unreachable_from_main`
// cannot trace, so it false-positives the entire library as unreachable.
// ignore_for_file: unreachable_from_main

import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpClient, Platform;
import 'dart:ui' show DartPluginRegistrant;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bedrock/core/logging/app_logger.dart';
import 'package:flutter_bedrock/core/notifications/notification_action_catalog.dart';
import 'package:flutter_bedrock/core/notifications/notification_action_executor.dart';
import 'package:flutter_bedrock/core/notifications/push_action.dart';
import 'package:flutter_bedrock/core/notifications/push_tap_source.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:talker_flutter/talker_flutter.dart';

/// The device platform. Mirror this against however your backend models push
/// device registration (many APIs expect an `Android` / `Ios` / `Web` style
/// enum).
enum PushPlatform {
  android,
  ios,
  web;

  /// A conventional wire value (`"Android"` / `"Ios"` / `"Web"`) — adjust to
  /// match your backend's actual device-registration contract.
  String get wireName => switch (this) {
    PushPlatform.android => 'Android',
    PushPlatform.ios => 'Ios',
    PushPlatform.web => 'Web',
  };
}

/// The running device's platform, in the shape a typical device-registration
/// endpoint expects. Standalone (not a [PushNotificationService] method) so
/// other device-registration flows can read it without depending on
/// push/FCM.
PushPlatform currentPushPlatform() {
  if (kIsWeb) return PushPlatform.web;
  return Platform.isIOS ? PushPlatform.ios : PushPlatform.android;
}

/// A `notification.resolved` control message: the actionable notification for
/// [subjectId] was handled (with [outcome]), so clear its buttons everywhere.
class PushResolved {
  const PushResolved({required this.subjectId, required this.outcome});
  final String? subjectId;
  final String outcome;
}

/// The Android channel for high-priority notifications. Its id must match the
/// `default_notification_channel_id` meta-data in AndroidManifest.xml. Top-level
/// so the background isolate can (re)create it too.
///
/// The name/description are hard-coded English, not `context.l10n`, on
/// purpose: this is a top-level `const` (no `BuildContext`) that a
/// **background isolate** (no localization delegates loaded) must also be
/// able to construct identically. They only ever surface in the OS's own
/// notification-settings screen, not in-app.
const AndroidNotificationChannel kNotificationChannel =
    AndroidNotificationChannel(
      'high_importance_channel',
      'Important Notifications',
      description: 'Used for important notifications.',
      importance: Importance.high,
    );

/// iOS notification **categories** — unlike Android, iOS action buttons must be
/// registered up-front at `initialize()` (their titles are static), and a data
/// notification references one by `categoryIdentifier` (= the notification
/// `type`). This template ships none — add your own here once you have real
/// actionable notification types, matching the action identifiers used by
/// [NotificationActionCatalog].
final List<DarwinNotificationCategory> _iosCategories = [];

/// Pretty-prints a push `data` map for logging — indented JSON, with the nested
/// `actions` JSON **string** decoded inline so it reads as an array rather than
/// an escaped blob.
String _prettyPush(Map<String, dynamic> data) {
  final display = Map<String, dynamic>.of(data);
  final actions = display['actions'];
  if (actions is String && actions.isNotEmpty) {
    try {
      display['actions'] = jsonDecode(actions);
    } on FormatException {
      // Leave the raw string if it isn't valid JSON.
    }
  }
  return const JsonEncoder.withIndent('  ').convert(display);
}

/// A first-class Talker log type for push events, so they appear tagged (e.g.
/// `[fcm-push]`) and coloured in the timeline — mirroring how `talker_dio_logger`
/// renders `[http-response]` — instead of a generic `[info]`. The pretty JSON is
/// formatted here so call sites stay clean.
class _PushLog extends TalkerLog {
  _PushLog(Map<String, dynamic> data, {String tag = 'fcm-push', String? note})
    : _tag = tag,
      super(note == null ? _prettyPush(data) : '$note\n${_prettyPush(data)}');

  final String _tag;

  @override
  String get title => _tag;

  @override
  AnsiPen get pen => AnsiPen()..xterm(45); // teal — distinct from HTTP logs
}

/// Handles a data-only FCM message delivered while the app is **backgrounded or
/// terminated**: builds the local notification itself (the OS renders nothing
/// for a data-only push). Top-level `@pragma('vm:entry-point')` so it survives
/// tree-shaking and runs in its own isolate.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // A background isolate has no registered plugins — needed so the local
  // notifications plugin (and any storage) work here.
  DartPluginRegistrant.ensureInitialized();
  // No AppLogger in the background isolate; print in debug builds so the raw
  // payload is visible while integrating.
  if (kDebugMode) {
    debugPrint('FCM push (background):\n${_prettyPush(message.data)}');
  }
  await Firebase.initializeApp();
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    ),
  );
  await plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()
      ?.createNotificationChannel(kNotificationChannel);

  await showDataNotification(plugin, message.data);
}

/// Builds and shows the local notification for a data-only push (title, body,
/// action buttons). A `notification.resolved` message instead cancels the tray
/// item for its subject. Shared by the foreground and background paths.
Future<void> showDataNotification(
  FlutterLocalNotificationsPlugin plugin,
  Map<String, dynamic> data,
) async {
  final n = parsePushNotification(data);

  if (n.isResolved) {
    // Clear the (button-bearing) tray item for this subject — handled elsewhere.
    if (n.subjectId != null) await plugin.cancel(id: n.subjectId!.hashCode);
    return;
  }
  if (n.title.isEmpty && n.body.isEmpty) return;

  // Android: show the media as a big-picture notification when the push
  // carries one. iOS rich media needs a Notification Service Extension and a
  // hybrid payload — out of scope for this template.
  final bigPicture = await _androidBigPicture(n);

  await plugin.show(
    id: _stableId(n),
    title: n.title,
    body: n.body,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        kNotificationChannel.id,
        kNotificationChannel.name,
        channelDescription: kNotificationChannel.description,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/ic_launcher',
        actions: _buildAndroidActions(n),
        styleInformation: bigPicture,
      ),
      // Reference the pre-registered iOS category (by type) so its action
      // buttons show; null for a plain notification.
      iOS: DarwinNotificationDetails(
        categoryIdentifier: n.actions.isEmpty ? null : n.type,
      ),
    ),
    payload: jsonEncode(data),
  );
}

/// A stable tray id: keyed on the subject for actionable notifications (so a
/// `notification.resolved` message can cancel the exact item), else on the
/// notification/title.
int _stableId(PushNotificationData n) =>
    (n.subjectId ?? n.notificationId ?? n.title).hashCode;

/// Native Android buttons for the push's actions (Android shows at most three).
/// Left at `showsUserInterface: false` (the default) so a tap runs **one-tap in
/// the background** — no app launch — via `notificationActionBackgroundHandler`.
/// An action the catalog says needs text (e.g. a reject reason) gets an inline
/// RemoteInput, so it's still one interaction without opening the app.
List<AndroidNotificationAction>? _buildAndroidActions(PushNotificationData n) {
  if (n.actions.isEmpty) return null;
  return [
    for (final action in n.actions.take(3))
      if (NotificationActionCatalog.resolve(
            type: n.type,
            key: action.key,
            data: n.data,
          )?.inputField !=
          null)
        AndroidNotificationAction(
          action.key,
          action.label,
          inputs: [AndroidNotificationActionInput(label: action.label)],
        )
      else
        AndroidNotificationAction(action.key, action.label),
  ];
}

/// Builds an Android big-picture style from the push's [PushNotificationData.imageUrl]
/// (a thumbnail collapsed, the full image expanded). Android only. Only
/// **absolute** URLs are used — the background isolate has no app base URL to
/// resolve host-relative paths. Any failure (bad URL, timeout, non-200) returns
/// null so the notification falls back to a plain text card rather than being
/// delayed indefinitely.
Future<BigPictureStyleInformation?> _androidBigPicture(
  PushNotificationData n,
) async {
  if (!Platform.isAndroid) return null;
  final raw = n.imageUrl;
  if (raw == null || raw.isEmpty) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null || !uri.hasScheme || uri.host.isEmpty) return null;

  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.getUrl(uri);
    final response = await request.close();
    if (response.statusCode != 200) return null;
    final bytes = await consolidateHttpClientResponseBytes(
      response,
    ).timeout(const Duration(seconds: 10));
    if (bytes.isEmpty) return null;

    final bitmap = ByteArrayAndroidBitmap(bytes);
    return BigPictureStyleInformation(
      bitmap,
      largeIcon: bitmap, // thumbnail while collapsed
      hideExpandedLargeIcon: true, // avoid a duplicate icon once expanded
      contentTitle: n.title,
      summaryText: n.body,
    );
  } on Exception {
    return null;
  } finally {
    client.close();
  }
}

/// Wraps Firebase Cloud Messaging + local notifications behind a small, typed
/// surface. Push is **data-only** on every platform, so the app builds every
/// notification itself in foreground, background and terminated states.
///
/// Push is **opt-in and guarded**: `Firebase.initializeApp()` is wrapped in a
/// try/catch in `bootstrap.dart`, so the app runs fine with no Firebase
/// config at all — this service simply never gets initialised in that case.
/// [getToken] exposes the FCM registration token; **register it with your
/// backend** once you have a device-registration endpoint (there is none in
/// this template).
class PushNotificationService implements PushTapSource {
  PushNotificationService(this._logger);

  final AppLogger _logger;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final PendingTapStream _taps = PendingTapStream();
  final StreamController<PushResolved> _resolved =
      StreamController<PushResolved>.broadcast();

  bool _initialised = false;

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  /// Stream of notification taps, for the app to deep-link on.
  @override
  Stream<PushTap> get onNotificationTap => _taps.stream;

  /// The tap that fired before anything listened (cold start), once.
  @override
  PushTap? takePendingTap() => _taps.takePending();

  /// Stream of `notification.resolved` messages, for the app to clear buttons.
  Stream<PushResolved> get onNotificationResolved => _resolved.stream;

  /// Emits whenever FCM rotates the registration token; re-register it with
  /// your backend.
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  /// The platform value a typical device-registration endpoint expects.
  PushPlatform get platform => currentPushPlatform();

  /// One-time setup: permissions, the Android channel, and message handlers.
  @override
  Future<void> init() async {
    if (_initialised) return;
    _initialised = true;

    final settings = await _messaging.requestPermission();
    _logger.info('Push permission: ${settings.authorizationStatus.name}');

    // NB: iOS foreground presentation is left at the default (present nothing),
    // so even the new alert pushes are handled by [_onMessage] in the
    // foreground (we build our own local notification) — no duplicate banner.

    final initSettings = InitializationSettings(
      android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
      // Register the iOS action categories up-front (see [_iosCategories]).
      iOS: DarwinInitializationSettings(notificationCategories: _iosCategories),
    );
    await _localNotifications.initialize(
      settings: initSettings,
      // Body taps arrive here (deep-link). Action-button taps run one-tap in a
      // background isolate via [notificationActionBackgroundHandler]; the
      // foreground handler also runs them (some platforms route there) so it's
      // covered either way.
      onDidReceiveNotificationResponse: _onResponse,
      onDidReceiveBackgroundNotificationResponse:
          notificationActionBackgroundHandler,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(kNotificationChannel);

    // Foreground messages: build the notification ourselves (data-only on
    // Android/Web; on iOS we still build our own in the foreground).
    FirebaseMessaging.onMessage.listen(_onMessage);

    // iOS receives real system notifications (alert push), so a tap while the
    // app is backgrounded/terminated is routed by FCM — not the local plugin.
    // (Android/Web pushes are data-only, so these never fire there.)
    FirebaseMessaging.onMessageOpenedApp.listen(_onRemoteTap);
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) _onRemoteTap(initialMessage);

    // Cold start via tapping one of our own local notifications (Android +
    // iOS-foreground), whose tap comes through the local-notifications plugin.
    final launch = await _localNotifications.getNotificationAppLaunchDetails();
    final response = launch?.notificationResponse;
    if ((launch?.didNotificationLaunchApp ?? false) && response != null) {
      _onResponse(response);
    }
  }

  /// Current FCM registration token, or `null` if unavailable. Register this
  /// with your backend's device-registration endpoint.
  Future<String?> getToken() => _messaging.getToken();

  /// Deletes the token (e.g. on sign-out) so this device stops receiving
  /// pushes.
  Future<void> deleteToken() => _messaging.deleteToken();

  void _onMessage(RemoteMessage message) {
    final data = message.data;
    _logger.talker.logCustom(_PushLog(data));
    if (parsePushNotification(data).isResolved) {
      _emitResolved(data);
      unawaited(
        showDataNotification(_localNotifications, data),
      ); // cancels tray
      return;
    }
    unawaited(showDataNotification(_localNotifications, data));
  }

  /// A tap on a **system** notification (an iOS alert push shown by the OS while
  /// backgrounded/terminated) — routed here by FCM rather than the
  /// local-notifications plugin. Deep-links via the same [PushTap] stream.
  void _onRemoteTap(RemoteMessage message) {
    final data = message.data;
    if (data.isEmpty) return;
    _logger.talker.logCustom(_PushLog(data, tag: 'fcm-tap'));
    _taps.add(PushTap(data));
  }

  /// A tap on a notification (or its action button). An `actionId` means an
  /// action button was tapped → run it; otherwise it's a body tap → deep-link.
  void _onResponse(NotificationResponse response) {
    final payload = response.payload;
    if (payload == null || payload.isEmpty) return;

    final Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(payload);
      if (decoded is! Map<String, dynamic>) return;
      data = decoded;
    } on FormatException catch (e, st) {
      _logger.handle(e, st, message: 'Malformed notification payload');
      return;
    }

    final actionId = response.actionId;
    if (actionId != null && actionId.isNotEmpty) {
      // Foreground action tap (some platforms route here instead of the
      // background isolate) — run it one-tap via the same executor.
      _logger.talker.logCustom(
        _PushLog(data, tag: 'fcm-action', note: 'Action: $actionId'),
      );
      unawaited(runNotificationAction(response));
      return;
    }
    _logger.talker.logCustom(_PushLog(data, tag: 'fcm-tap'));
    _taps.add(PushTap(data));
  }

  void _emitResolved(Map<String, dynamic> data) {
    final n = parsePushNotification(data);
    _resolved.add(
      PushResolved(subjectId: n.subjectId, outcome: '${data['outcome'] ?? ''}'),
    );
  }
}
