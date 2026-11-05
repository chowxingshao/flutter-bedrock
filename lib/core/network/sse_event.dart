import 'package:flutter_bedrock/core/utils/typedefs.dart';

/// One frame from a Server-Sent Events stream that multiplexes several event
/// types on a single connection (e.g. the chat stream, whose `event:` line is
/// `message.created`, `typing`, `read`, …).
///
/// [BaseApi.sse] discards the `event:` name (fine for a single-type stream like
/// announcements); [BaseApi.sseEvents] surfaces it here alongside the decoded
/// `data:` payload so callers can dispatch on the type.
class SseEvent {
  const SseEvent({required this.event, required this.data});

  /// The SSE `event:` name, or `null` for an unnamed (default) event.
  final String? event;

  /// The decoded JSON object from the frame's `data:` line(s).
  final Json data;
}
