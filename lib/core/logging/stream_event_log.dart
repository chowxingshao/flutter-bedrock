import 'package:talker_flutter/talker_flutter.dart';

/// A first-class Talker log type for realtime SSE stream lifecycle events
/// (chat, announcements, …), so they appear tagged and coloured in the
/// timeline — mirroring how push events get their own `[fcm-push]` entry
/// (see `_PushLog` in `core/notifications/push_notification_service.dart`)
/// and HTTP calls get `[http-request]`/`[http-response]` — instead of a
/// generic `[debug]`/`[info]`/`[error]` line indistinguishable from
/// everything else in the timeline.
///
/// [tag] names the stream (e.g. `chat-stream`, `announcements-stream`) so
/// multiple live streams stay visually distinguishable and filterable in the
/// Talker screen. Use via `talker.logCustom(StreamEventLog(...))`, not
/// `logger.debug`/`.info`/etc.
class StreamEventLog extends TalkerLog {
  StreamEventLog(super.message, {required String tag, LogLevel? level})
    : _tag = tag,
      _level = level ?? LogLevel.debug;

  final String _tag;
  final LogLevel _level;

  @override
  String get title => _tag;

  @override
  LogLevel get logLevel => _level;

  @override
  AnsiPen get pen => AnsiPen()..xterm(214); // amber — distinct from HTTP + FCM
}
