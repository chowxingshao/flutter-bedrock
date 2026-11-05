import 'package:dio/dio.dart';
import 'package:talker_dio_logger/talker_dio_logger.dart';
import 'package:talker_flutter/talker_flutter.dart';

/// Builds a Dio interceptor that logs requests/responses/errors into the same
/// [Talker] timeline as the rest of the app.
///
/// Pass the shared Talker instance (from `AppLogger`) so network logs appear
/// alongside provider and general logs. Disable in production via [enabled].
TalkerDioLogger buildLoggingInterceptor({
  required Talker talker,
  required bool enabled,
}) {
  return TalkerDioLogger(
    talker: talker,
    settings: TalkerDioLoggerSettings(
      enabled: enabled,
      printRequestHeaders: true,
      // Bodies may contain credentials, tokens or personal data in any endpoint.
      printRequestData: false,
      printResponseData: false,
      printErrorData: false,
      printErrorHeaders: false,
      // Never log the bearer token.
      hiddenHeaders: {'Authorization', 'Cookie', 'Set-Cookie', 'X-Api-Key'},
      responseDataConverter: _summarizeResponseData,
    ),
  );
}

/// Formats [response.data] for the log, summarizing anything that isn't
/// sensible to pretty-print as JSON instead of dumping it verbatim.
///
/// Without this, a binary response body (`ResponseType.bytes` — attachment
/// downloads, GIFs, generated PDFs) is a raw `List<int>`, which the default
/// JSON formatter happily pretty-prints ONE ARRAY ELEMENT PER LINE: a single
/// 200KB image produces ~200,000 log lines and looks like the console has
/// hung. An SSE stream response (`ResponseType.stream`) is a `ResponseBody`
/// object with no `toJson()`, which silently fails to format at all. Both are
/// summarized to a one-line description instead; everything else (normal JSON
/// bodies) falls back to the package's default formatter.
String _summarizeResponseData(Response<dynamic> response) {
  final data = response.data;
  if (data is List<int>) return '‹binary body, ${data.length} bytes›';
  if (data is ResponseBody) return '‹streaming response body›';
  return const TalkerJsonFormatter().format(data);
}
