/// The REST call a notification action resolves to, once the client has mapped
/// it from `(type, key)`.
class ResolvedNotificationAction {
  const ResolvedNotificationAction({
    required this.method,
    required this.path,
    this.inputField,
    this.inputRequired = false,
  });

  /// HTTP verb (`POST` / `PUT` / `DELETE`).
  final String method;

  /// Relative API path (already includes the entity id).
  final String path;

  /// Body field to collect free text into before calling (e.g. a reject
  /// `reason`); null = no input needed.
  final String? inputField;

  /// Whether [inputField] is mandatory.
  final bool inputRequired;
}

/// Maps a notification's `(type, action.key)` to a REST endpoint to call.
///
/// **Empty stub.** This template ships no notification-action mappings — a
/// real backend would describe its actions as `{key, label, kind}` in the
/// push payload and this catalog would be the client's half of that
/// contract (see `push_notification_service.dart` / `push_action.dart` for
/// the payload shape, and `notification_action_executor.dart` for how a
/// resolved action gets run from a background isolate). Add cases to
/// [resolve] once you have real actions to wire up.
///
/// Lives in `core` (pure Dart, no Flutter/Riverpod) so both an in-app
/// controller and an FCM **background isolate** executor can use it.
abstract final class NotificationActionCatalog {
  /// Resolves the call for [type] + [key], pulling the entity id from [data].
  /// Returns null for an unknown pair or a missing id (the action is
  /// ignored). Always `null` until you add your own cases.
  static ResolvedNotificationAction? resolve({
    required String type,
    required String key,
    required Map<String, dynamic>? data,
  }) {
    return null;
  }
}
