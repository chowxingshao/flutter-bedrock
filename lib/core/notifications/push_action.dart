import 'dart:convert';

/// One quick-action button as delivered in an **FCM data** payload. The backend
/// sends `{key, label, kind}`; the client maps `(type, key)` → endpoint via
/// `NotificationActionCatalog`. This is the `core`-layer counterpart to the
/// feature's `NotificationAction` (core must not depend on a feature).
class PushAction {
  const PushAction({required this.key, required this.label, this.kind});

  /// Stable action id (e.g. `approve`) — also the native action button id.
  final String key;

  /// Already-localized button label.
  final String label;

  /// Visual weight (`Primary` / `Destructive` / `Default`); may be null.
  final String? kind;
}

/// The structured notification carried by a data-only FCM push (all fields are
/// flat strings; `actions` arrives as a JSON string, entity ids are top-level).
class PushNotificationData {
  const PushNotificationData({
    required this.type,
    required this.title,
    required this.body,
    required this.data,
    this.notificationId,
    this.deepLink,
    this.imageUrl,
    this.mediaKind,
    this.subjectId,
    this.highPriority = false,
    this.actions = const [],
  });

  /// Machine type key (e.g. `leave.submitted`, or `notification.resolved`).
  final String type;
  final String title;
  final String body;

  /// The full flat data map (entity ids etc.) — used to resolve action calls.
  final Map<String, dynamic> data;

  final String? notificationId;
  final String? deepLink;
  final String? imageUrl;
  final String? mediaKind;
  final String? subjectId;
  final bool highPriority;
  final List<PushAction> actions;

  /// A `notification.resolved` control message tells clients to clear the
  /// buttons for [subjectId] (handled elsewhere).
  bool get isResolved => type == 'notification.resolved';
}

/// Parses a data-only push's `data` map into a [PushNotificationData]. Never
/// throws — a malformed `actions` string just yields no buttons.
PushNotificationData parsePushNotification(Map<String, dynamic> data) {
  return PushNotificationData(
    type: '${data['type'] ?? ''}',
    title: '${data['title'] ?? ''}',
    body: '${data['body'] ?? ''}',
    data: data,
    notificationId: _stringOrNull(data['notificationId']),
    deepLink: _stringOrNull(data['deepLink']),
    imageUrl: _stringOrNull(data['imageUrl']),
    mediaKind: _stringOrNull(data['mediaKind']),
    subjectId: _stringOrNull(data['subjectId']),
    highPriority: '${data['priority']}' == 'High',
    actions: _parseActions(data['actions']),
  );
}

List<PushAction> _parseActions(Object? raw) {
  if (raw is! String || raw.isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(_actionFromJson)
        .toList();
  } on FormatException {
    return const [];
  }
}

PushAction _actionFromJson(Map<String, dynamic> json) => PushAction(
  key: '${json['key'] ?? ''}',
  label: '${json['label'] ?? ''}',
  kind: _stringOrNull(json['kind']),
);

String? _stringOrNull(Object? value) {
  if (value == null) return null;
  final text = value is String ? value : value.toString();
  return text.isEmpty ? null : text;
}
