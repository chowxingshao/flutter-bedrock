import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/error/error_mapper.dart';
import 'package:flutter_bedrock/core/network/interceptors/retry_interceptor.dart';
import 'package:flutter_bedrock/core/network/sse_event.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';

/// A thin, testable abstraction over [Dio] that every remote data source uses
/// instead of touching Dio directly.
///
/// Each verb takes a [JsonParser] describing how to turn the response body
/// into a model, and returns a [Result] — success with the parsed value, or a
/// typed [AppException] failure. No exceptions escape to callers.
///
/// ```dart
/// final result = await baseApi.get(
///   ApiEndpoints.profile,
///   parser: UserDto.fromJson,
/// );
/// ```
class BaseApi {
  BaseApi(this._dio);

  final Dio _dio;

  /// Header value used to bypass the auth interceptor for public endpoints.
  static Map<String, dynamic> get skipAuth => {'x-skip-auth': 'true'};

  /// Header marking a request that must not trigger a session refresh on 401
  /// (sign-in, sign-out, and a `SessionRefresher`'s own calls). Combine with
  /// [skipAuth] where both apply: `{...BaseApi.skipAuth, ...BaseApi.skipRefresh}`.
  static Map<String, dynamic> get skipRefresh => {'x-skip-refresh': 'true'};

  /// [retry] overrides the retry policy for this call: `true` opts a
  /// non-GET request into retries (only for endpoints that are safe to
  /// repeat), `false` opts a GET out, `null` follows the policy.
  FutureResult<T> get<T>(
    String path, {
    required JsonParser<T> parser,
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
    bool? retry,
  }) => _send(
    () => _dio.get<dynamic>(
      path,
      queryParameters: queryParameters,
      options: Options(
        headers: headers,
        extra: RetryInterceptor.extraFor(retry),
      ),
    ),
    parser,
  );

  /// Downloads a binary body (e.g. a generated PDF) as raw bytes. Unlike the
  /// JSON verbs this returns the response bytes directly; errors are still mapped
  /// to a typed [AppException] failure so no exception escapes.
  Future<Result<Uint8List>> getBytes(
    String path, {
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
  }) async {
    try {
      final response = await _dio.get<List<int>>(
        path,
        queryParameters: queryParameters,
        options: Options(responseType: ResponseType.bytes, headers: headers),
      );
      return Success(Uint8List.fromList(response.data ?? const <int>[]));
    } on DioException catch (e) {
      final error = e.error;
      return Failure(error is AppException ? error : mapDioException(e));
    } on AppException catch (e) {
      return Failure(e);
      // Catch-all is intentional: BaseApi must never let an exception escape;
      // anything unexpected becomes a typed UnknownException failure.
      // ignore: avoid_catches_without_on_clauses
    } catch (e, st) {
      return Failure(
        UnknownException(
          'Failed to download the file.',
          cause: e,
          stackTrace: st,
        ),
      );
    }
  }

  FutureResult<T> post<T>(
    String path, {
    required JsonParser<T> parser,
    Object? data,
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
    bool? retry,
  }) => _send(
    () => _dio.post<dynamic>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: Options(
        headers: headers,
        extra: RetryInterceptor.extraFor(retry),
      ),
    ),
    parser,
  );

  /// Sends a `multipart/form-data` POST — the established way to upload files
  /// (e.g. leave attachments, Moments photos). Scalar [fields] become form
  /// fields (`null` values are skipped, mirroring the optional-field shape of
  /// the JSON verbs); [files] maps each form field name to a list of local file
  /// paths, each appended as a [MultipartFile]. Building the `FormData` here
  /// keeps data sources free of any direct Dio imports.
  ///
  /// ```dart
  /// _api.postMultipart<String>(
  ///   ApiEndpoints.leave,
  ///   fields: {'type': type.apiValue, 'reason': reason},
  ///   files: {'files': attachmentPaths},
  ///   parser: (json) => json['id'] as String? ?? '',
  /// );
  /// ```
  FutureResult<T> postMultipart<T>(
    String path, {
    required JsonParser<T> parser,
    Map<String, Object?> fields = const {},
    Map<String, List<String>> files = const {},
    Map<String, dynamic>? headers,
  }) async {
    final form = FormData();
    fields.forEach((key, value) {
      if (value != null) form.fields.add(MapEntry(key, '$value'));
    });
    for (final entry in files.entries) {
      for (final filePath in entry.value) {
        form.files.add(
          MapEntry(
            entry.key,
            await MultipartFile.fromFile(
              filePath,
              filename: _fileName(filePath),
            ),
          ),
        );
      }
    }
    return _send(
      () => _dio.post<dynamic>(
        path,
        data: form,
        options: Options(headers: headers),
      ),
      parser,
    );
  }

  FutureResult<T> put<T>(
    String path, {
    required JsonParser<T> parser,
    Object? data,
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
    bool? retry,
  }) => _send(
    () => _dio.put<dynamic>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: Options(
        headers: headers,
        extra: RetryInterceptor.extraFor(retry),
      ),
    ),
    parser,
  );

  /// Sends a `multipart/form-data` PUT — the [put] counterpart to
  /// [postMultipart], for endpoints that *replace* a resource with an uploaded
  /// file (e.g. setting the profile picture). Same [fields]/[files] semantics.
  FutureResult<T> putMultipart<T>(
    String path, {
    required JsonParser<T> parser,
    Map<String, Object?> fields = const {},
    Map<String, List<String>> files = const {},
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
  }) async {
    final form = FormData();
    fields.forEach((key, value) {
      if (value != null) form.fields.add(MapEntry(key, '$value'));
    });
    for (final entry in files.entries) {
      for (final filePath in entry.value) {
        form.files.add(
          MapEntry(
            entry.key,
            await MultipartFile.fromFile(
              filePath,
              filename: _fileName(filePath),
            ),
          ),
        );
      }
    }
    return _send(
      () => _dio.put<dynamic>(
        path,
        data: form,
        queryParameters: queryParameters,
        options: Options(headers: headers),
      ),
      parser,
    );
  }

  FutureResult<T> delete<T>(
    String path, {
    required JsonParser<T> parser,
    Object? data,
    Map<String, dynamic>? queryParameters,
    Map<String, dynamic>? headers,
    bool? retry,
  }) => _send(
    () => _dio.delete<dynamic>(
      path,
      data: data,
      queryParameters: queryParameters,
      options: Options(
        headers: headers,
        extra: RetryInterceptor.extraFor(retry),
      ),
    ),
    parser,
  );

  /// Opens a Server-Sent Events (SSE) stream at [path] and yields each event's
  /// parsed JSON `data:` payload (for the backend's `text/event-stream`
  /// endpoints, e.g. announcements live updates). The bearer token is attached
  /// by the auth interceptor as usual.
  ///
  /// [cancelToken], if given, lets the caller actually abort the underlying
  /// HTTP request (e.g. when backgrounding) — cancelling the returned Dart
  /// [Stream]'s subscription alone does NOT reliably abort a
  /// `ResponseType.stream` request in Dio, so the server can keep believing
  /// the client is still connected indefinitely.
  ///
  /// [idleTimeout] force-errors the stream if not even a heartbeat comment
  /// line arrives for that long, since the server pings every 25s — this
  /// guards against a connection that silently stalls (some proxies/tunnels
  /// buffer long-lived responses) without Dio or the socket ever surfacing an
  /// error, which would otherwise leave the stream "open" but deaf forever.
  ///
  /// Errors surface as stream errors; callers typically listen best-effort and
  /// fall back to a manual refresh.
  Stream<Json> sse(
    String path, {
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    Duration idleTimeout = const Duration(seconds: 60),
  }) async* {
    final response = await _dio.get<ResponseBody>(
      path,
      queryParameters: queryParameters,
      cancelToken: cancelToken,
      options: Options(
        responseType: ResponseType.stream,
        // A long-lived SSE stream must NOT inherit the default receiveTimeout —
        // Dio would kill an idle connection (the server keep-alive ping is
        // slower than the timeout), causing constant reconnects and missed
        // events. Zero disables the idle timeout; the stream stays open until
        // the socket drops or we pause it.
        receiveTimeout: Duration.zero,
        headers: const {'Accept': 'text/event-stream'},
      ),
    );
    final body = response.data;
    if (body == null) return;

    final lines = body.stream
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .timeout(idleTimeout);

    final dataLines = <String>[];
    await for (final line in lines) {
      // A blank line terminates an event: emit the accumulated `data:` payload.
      if (line.isEmpty) {
        if (dataLines.isEmpty) continue;
        final payload = dataLines.join('\n');
        dataLines.clear();
        if (payload.isEmpty) continue;
        final decoded = jsonDecode(payload);
        if (decoded is Map<String, dynamic>) yield decoded;
        continue;
      }
      if (line.startsWith(':')) continue; // heartbeat / comment
      if (line.startsWith('data:')) dataLines.add(line.substring(5).trimLeft());
      // Other SSE fields (event:, id:, retry:) are ignored.
    }
  }

  /// Like [sse], but also surfaces the SSE `event:` name for endpoints that
  /// multiplex several event types on one connection (e.g. the chat stream:
  /// `message.created`, `typing`, `read`, …). Each yielded [SseEvent] carries
  /// the event name plus the decoded `data:` JSON object.
  ///
  /// See [sse] for [cancelToken] (actually aborts the request — cancelling
  /// just the returned stream's subscription is not enough with Dio's
  /// `ResponseType.stream`) and [idleTimeout] (force-errors a silently-stalled
  /// connection so callers reconnect instead of sitting deaf forever).
  ///
  /// The bearer token is attached by the auth interceptor as usual. Errors
  /// surface as stream errors; callers typically reconnect best-effort.
  Stream<SseEvent> sseEvents(
    String path, {
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
    Duration idleTimeout = const Duration(seconds: 60),
  }) async* {
    final response = await _dio.get<ResponseBody>(
      path,
      queryParameters: queryParameters,
      cancelToken: cancelToken,
      options: Options(
        responseType: ResponseType.stream,
        // A long-lived SSE stream must NOT inherit the default receiveTimeout —
        // Dio would kill an idle connection (the server keep-alive ping is
        // slower than the timeout), causing constant reconnects and missed
        // events. Zero disables the idle timeout; the stream stays open until
        // the socket drops or we pause it.
        receiveTimeout: Duration.zero,
        headers: const {'Accept': 'text/event-stream'},
      ),
    );
    final body = response.data;
    if (body == null) return;

    final lines = body.stream
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .timeout(idleTimeout);

    String? event;
    final dataLines = <String>[];
    await for (final line in lines) {
      // A blank line terminates an event: emit the accumulated name + payload.
      if (line.isEmpty) {
        if (dataLines.isNotEmpty) {
          final payload = dataLines.join('\n');
          dataLines.clear();
          final name = event;
          event = null;
          if (payload.isNotEmpty) {
            final decoded = jsonDecode(payload);
            if (decoded is Map<String, dynamic>) {
              yield SseEvent(event: name, data: decoded);
            }
          }
        }
        event = null;
        continue;
      }
      if (line.startsWith(':')) continue; // heartbeat / comment
      if (line.startsWith('event:')) {
        event = line.substring(6).trim();
      } else if (line.startsWith('data:')) {
        dataLines.add(line.substring(5).trimLeft());
      }
      // Other SSE fields (id:, retry:) are ignored.
    }
  }

  /// Runs [request], parses its body with [parser], and wraps the outcome in a
  /// [Result], converting any error into a typed [AppException].
  Future<Result<T>> _send<T>(
    Future<Response<dynamic>> Function() request,
    JsonParser<T> parser,
  ) async {
    try {
      final response = await request();
      return Success(_parse(response.data, parser));
    } on DioException catch (e) {
      // ErrorInterceptor may have already attached a typed exception.
      final error = e.error;
      return Failure(
        error is AppException ? error : mapDioException(e),
      );
    } on AppException catch (e) {
      return Failure(e);
      // Catch-all is intentional: BaseApi must never let an exception escape;
      // anything unexpected becomes a typed UnknownException failure.
      // ignore: avoid_catches_without_on_clauses
    } catch (e, st) {
      return Failure(
        UnknownException(
          'Failed to process the server response.',
          cause: e,
          stackTrace: st,
        ),
      );
    }
  }

  /// The trailing path segment, used as the upload filename (handles both
  /// POSIX and Windows separators).
  String _fileName(String path) => path.split(RegExp(r'[/\\]')).last;

  /// Handles the common response shapes: a JSON object, a list, or an empty
  /// body (parsed as an empty map so `void`-style parsers still work).
  T _parse<T>(dynamic data, JsonParser<T> parser) {
    if (data == null || (data is String && data.isEmpty)) {
      return parser(const {});
    }
    if (data is Map<String, dynamic>) {
      return parser(data);
    }
    // Lists / primitives: hand the raw payload to the parser under a `data` key
    // so parsers can decide how to read it.
    return parser(<String, dynamic>{'data': data});
  }
}
