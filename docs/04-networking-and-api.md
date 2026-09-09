# 04 · Networking & API

All HTTP traffic goes through one configured Dio instance, wrapped by
`BaseApi`, and returns `Result<T>`. Data sources never touch raw Dio.

**This template ships no backend.** Everything in this doc — the endpoint
list, the error-body parsing, the auth header — is genuinely wired up and
testable today, but every point where a real backend's contract would matter
is a documented extension point. See [Wiring your backend](#wiring-your-backend)
at the end for the punch list.

## The Dio client

[`dio_client.dart`](../lib/core/network/dio_client.dart) — `buildDio()` builds
the instance from `Env` (base URL + timeouts) and attaches interceptors in
this order:

```dart
Dio buildDio({
  required Env env,
  required SessionManager sessionManager,
  required AppLogger logger,
}) {
  final dio = Dio(BaseOptions(
    baseUrl: env.apiBaseUrl,
    connectTimeout: env.connectTimeout,
    receiveTimeout: env.receiveTimeout,
    contentType: 'application/json',
  ));
  dio.interceptors.addAll([
    AuthInterceptor(sessionManager: sessionManager),
    ErrorInterceptor(),
    buildLoggingInterceptor(talker: logger.talker, enabled: env.enableLogging),
  ]);
  return dio;
}
```

1. **`AuthInterceptor`** — injects the bearer token when a session exists.
2. **`ErrorInterceptor`** — normalises `DioException` → `AppException`.
3. **Logging** (`TalkerDioLogger`) — records the (possibly normalised)
   outcome last, into the shared Talker timeline.

There is no fourth, locale-related interceptor — a prior version of this
template's source project had one that stamped an `Accept-Language` header
from device/app locale; it was dropped in this template because the header
value it would send is app-specific (which locales you localize `.arb` for,
how you map them to a header value) and there's no backend here to consume
it. Add one back next to `AuthInterceptor` if you need it.

There is also no separate "refresh client" — see
[Token/refresh model](#token-refresh-model-extension-point) below for why.

## BaseApi

[`base_api.dart`](../lib/core/network/base_api.dart) is the only thing data
sources depend on. Each verb takes a `JsonParser<T>` and returns
`FutureResult<T>` (`Future<Result<T>>`):

```dart
class BaseApi {
  FutureResult<T> get<T>(String path, {required JsonParser<T> parser, ...});
  Future<Result<Uint8List>> getBytes(String path, {...}); // raw bytes, e.g. a PDF
  FutureResult<T> post<T>(String path, {required JsonParser<T> parser, Object? data, ...});
  FutureResult<T> postMultipart<T>(String path, {
    required JsonParser<T> parser,
    Map<String, Object?> fields = const {},    // null values skipped
    Map<String, List<String>> files = const {}, // field name -> local file paths
    ...
  });
  FutureResult<T> put<T>(...);
  FutureResult<T> putMultipart<T>(...); // put counterpart to postMultipart
  FutureResult<T> delete<T>(...);
  Stream<Json> sse(String path, {...});           // single-type text/event-stream
  Stream<SseEvent> sseEvents(String path, {...});  // multiplexed text/event-stream
}
```

Internally `_send()`:
- runs the request, parses the body with `parser`, returns `Success(value)`;
- on `DioException`, reuses a typed `AppException` already attached by
  `ErrorInterceptor` (`e.error`) or maps it fresh via `mapDioException`,
  returning `Failure`;
- catch-all → `UnknownException` failure. **No exception ever escapes**
  `BaseApi` — every public method returns a `Result`, never throws.

`_parse()` handles the common response shapes: a JSON object is handed to the
parser as-is; a list/primitive is wrapped as `{'data': <payload>}` so a parser
can still read it; an empty/`null` body is parsed as `{}` (so a `void`-style
parser still works, e.g. `(_) {}`).

`getBytes` follows the same never-throws contract but returns raw
`Uint8List` instead of running a parser — for binary responses like a
generated PDF or export file.

### Calling it from a data source

```dart
class ExampleRemoteDataSource {
  ExampleRemoteDataSource(this._api);
  final BaseApi _api;

  FutureResult<ExampleDto> fetch(String id) => _api.get<ExampleDto>(
        '${ApiEndpoints.examples}/$id',
        parser: ExampleDto.fromJson,
      );
}
```

### Public (no-auth) endpoints

Pass `headers: BaseApi.skipAuth` to bypass the auth interceptor (e.g. login,
forgot-password):

```dart
_api.post(ApiEndpoints.login, parser: ..., data: ..., headers: BaseApi.skipAuth);
```

Under the hood this sets a private `x-skip-auth` header that
`AuthInterceptor.onRequest` strips before the request goes out — it never
reaches the wire.

### File uploads (multipart)

Use `postMultipart` / `putMultipart` — **never** build `FormData` /
`MultipartFile` directly in a data source. Pass scalar `fields` (any `null`
value is skipped, mirroring the optional-field shape of the JSON verbs) and
`files` mapping each form field name to a list of local file paths:

```dart
FutureResult<String> submit({
  required String title,
  String? note,
  List<String> attachmentPaths = const [],
}) {
  return _api.postMultipart<String>(
    ApiEndpoints.examples,
    fields: {'title': title, 'note': note},
    files: {'files': attachmentPaths},
    parser: (json) => json['id'] as String? ?? '',
  );
}
```

`BaseApi` derives each upload's filename from the path's trailing segment
(handles both POSIX and Windows separators) and lets Dio set the
`multipart/form-data` content type. `putMultipart` exists for endpoints that
*replace* a resource with an uploaded file (e.g. a profile picture PUT) — same
`fields`/`files` semantics, just the `PUT` verb.

### Media URLs (resolving relative paths)

Some backends return a file's `url` as a **host-relative** path (e.g.
`/uploads/x.jpg`, served as a public static file with no auth), while others
return an already-absolute CDN/S3 URL. [`resolveMediaUrl`](../lib/core/network/media_url.dart)
handles both — an absolute URL (has a scheme) passes through unchanged; a
relative path resolves against `Env.apiBaseUrl`:

```dart
String resolveMediaUrl(String url, {String? baseUrl}) {
  if (url.isEmpty) return url;
  final parsed = Uri.tryParse(url);
  if (parsed != null && parsed.hasScheme) return url; // already absolute
  final base = baseUrl ?? Env.maybeInstance?.apiBaseUrl;
  if (base == null || base.isEmpty) return url;
  return Uri.parse(base).resolve(url).toString();
}
```

Two rules:

- **Resolve in the DTO → entity mapping (`toEntity()`), not at the widget.**
  Entities then hold absolute URLs and the UI stays dumb (`Image.network(entity.url)`).
- **Never do this in a Dio interceptor.** Images load through Flutter's image
  pipeline (`Image.network` / `NetworkImage`), which never goes through Dio —
  an interceptor would have no effect there.

Because `resolveMediaUrl` passes absolute URLs through unchanged, it keeps
working if your backend later points relative paths at a CDN — no client
change needed.

### Date-only fields (`json_converters.dart`)

[`json_converters.dart`](../lib/core/network/json_converters.dart) provides
`DateOnlyConverter` / `NullableDateOnlyConverter` for calendar-date-only
fields (no time component) serialized as `yyyy-MM-dd`:

```dart
@DateOnlyConverter() required DateTime startDate,
```

Read values have a zero time component; written values drop the time, so a
round-trip never leaks an unintended time-of-day to the server. Plain
timestamp fields need no converter — json_serializable's built-in
`DateTime.parse` / `.toIso8601String()` handles them directly. If your
backend's date-only convention differs (a different format string, or a
timezone-naive date that needs adjusting for a client not in the same zone
as the backend), adjust `_formatDateOnly` / the converters here.

### Server-Sent Events (`sse_event.dart`)

For a `text/event-stream` endpoint, `BaseApi.sse` yields each event's decoded
`data:` JSON object as a `Stream<Json>`; `BaseApi.sseEvents` is for a
connection that multiplexes several event types on one stream and yields
[`SseEvent`](../lib/core/network/sse_event.dart) (`{event: String?, data: Json}`)
so callers can dispatch on the `event:` name. Both:

- honor `cancelToken` to actually abort the underlying HTTP request (cancelling
  just the returned `Stream`'s subscription does not reliably abort a
  `ResponseType.stream` request in Dio);
- force-error via `idleTimeout` (default 60s) if no line — not even a
  heartbeat comment — arrives in time, so a silently-stalled connection
  surfaces as a stream error instead of sitting open but deaf forever;
- attach the bearer token via `AuthInterceptor` as usual.

Both are unchanged, general-purpose utility pieces — there's no SSE endpoint
wired up anywhere in this template; they're here for when your backend has
one.

## Interceptors

| Interceptor | Responsibility |
| --- | --- |
| [`auth_interceptor.dart`](../lib/core/network/interceptors/auth_interceptor.dart) | Injects `Authorization: Bearer <sessionToken>` when `SessionManager.sessionToken` is non-null. Nothing else — see below. |
| [`error_interceptor.dart`](../lib/core/network/interceptors/error_interceptor.dart) | `err.copyWith(error: mapDioException(err))` so the typed exception is available on `DioException.error` everywhere, not just inside `BaseApi`. |
| [`logging_interceptor.dart`](../lib/core/network/interceptors/logging_interceptor.dart) | `TalkerDioLogger` into the shared Talker timeline; `Authorization` header redacted; response bodies summarized instead of dumped when they're binary or a stream (see below); disabled via `Env.enableLogging` (off in `prod` by default). |

### `AuthInterceptor` — thin by design

```dart
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required SessionManager sessionManager}) : _session = sessionManager;
  final SessionManager _session;
  static const skipAuthHeader = 'x-skip-auth';

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.headers.remove(skipAuthHeader) == null) {
      final token = _session.sessionToken;
      if (token != null) options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }
}
```

That's the entire class. It is a plain `Interceptor` (not a
`QueuedInterceptor`) and has **no `onError` override** — there is no 401
handling, no refresh call, no retry/replay logic. This is a deliberate,
documented extension point, not an oversight: the template makes no
assumption about your backend's refresh shape (a rotating refresh token, a
cookie, nothing at all). The class doc comment spells out how to add it:

1. Extend `SessionManager` to also hold a refresh token / expiry.
2. Turn `AuthInterceptor` into a `QueuedInterceptor` and add an `onError`
   override that, on a 401 (guarded so it only retries once per request —
   e.g. via a `requestOptions.extra` flag), calls your refresh endpoint
   through a **separate bare `Dio`** (so refresh doesn't recurse through this
   same interceptor), updates the session, and replays the original request.
3. On a refresh *failure*, clear the session (`sessionManager.signOut()`) so
   the router redirects to login.

### `logging_interceptor.dart` — response summarizing

Beyond the basics, `buildLoggingInterceptor` summarizes two response shapes
that would otherwise wreck the log: a binary body (`List<int>` — an
attachment/export download) is logged as `‹binary body, N bytes›` instead of
being pretty-printed one array element per line, and a streaming
`ResponseBody` (SSE) is logged as `‹streaming response body›`. Everything
else falls back to the package's default JSON formatter.

## Error mapping (`error_mapper.dart`)

[`error_mapper.dart`](../lib/core/error/error_mapper.dart)'s `mapDioException`
is the single place that turns a `DioException` into a typed `AppException`
(`NetworkException`, `TimeoutException`, `UnauthorizedException`,
`ForbiddenException`, `ConflictException`, `NotFoundException`,
`ValidationException`, `MaintenanceException`, `ServerException`,
`CancelledException`, `UnknownException` — see
[`app_exception.dart`](../lib/core/error/app_exception.dart)).

Transport-level `DioExceptionType`s (timeout, cancel, connection error, bad
certificate) map directly. A `badResponse` (the server actually replied) maps
purely by **HTTP status code**:

| Status | Exception |
| --- | --- |
| 401 | `UnauthorizedException` |
| 403 | `ForbiddenException` |
| 404 | `NotFoundException` |
| 409 | `ConflictException` |
| 400 / 422 | `ValidationException` (see below) |
| 503 | `MaintenanceException` |
| 5xx (other) | `ServerException` |
| anything else | `UnknownException` |

Alongside the status code, the mapper tries to pull a human-readable message
and machine-readable code out of the response body using a handful of
**tolerant, common JSON conventions** — not a specific backend's schema:

- **Message**: `message` → `error` → `detail` → a `title` field *if it
  doesn't look like a dotted machine code* → a bare string body (unless it
  looks like an HTML error page, which is deliberately rejected so a
  proxy/error page never gets dumped into the UI as a "message"). Falls back
  to a generic per-status message when none of these are present.
- **Code**: an explicit `code` / `errorCode` field, or a `title` field that
  *does* look like a dotted machine code (`Domain.Reason`, matched by a small
  regex heuristic).
- **Validation errors** (400/422 only): an `errors: { field: [messages] }`
  map, if present, becomes `ValidationException.errors` — a common
  convention (e.g. ASP.NET Core ModelState/ProblemDetails happens to shape
  errors this way, but nothing here assumes ASP.NET specifically).
- **Details**: any other top-level body field not in the small set of
  recognised envelope keys (`type`, `title`, `status`, `detail`, `instance`,
  `errors`, `code`, `errorCode`, `message`, `error`, `traceId`) is collected
  as-is into `ValidationException.details`, so a caller can still build a
  message from a custom field the mapper doesn't know about.

**This is explicitly not tied to any particular backend framework.** However
your backend actually shapes an error body, this is the one file to adjust —
tweak `_extractMessage` / `_extractCode` / `_extractValidationErrors` to match
your real contract. The doc comment on `mapDioException` says the same thing
in the source.

The 503 → `MaintenanceException` mapping is a default, not a guarantee your
backend uses 503 for maintenance windows — swap it out if it doesn't. There
is no maintenance-window poller/monitor in this template (see
[Removed pieces](#removed-pieces-not-present-in-this-template) below); an
`AppException` still flows through the normal error-handling path either way,
it's just up to your UI what a `MaintenanceException` looks like.

## Endpoints registry (`api_endpoints.dart`)

[`api_endpoints.dart`](../lib/core/network/api_endpoints.dart) centralises
path strings instead of scattering string literals across data sources. It
currently holds exactly what the shipped UI scaffolding needs and nothing
more:

```dart
abstract final class ApiEndpoints {
  static const basePath = '';
  static const login = '/auth/login';
  static const logout = '/auth/logout';
  static const forgotPassword = '/auth/forgot-password';
  static const otp = '/auth/otp';
  static const resetPassword = '/auth/reset-password';
  static const examples = '/examples';
}
```

This is **an illustrative, minimal set** — there is no auth
repository/datasource behind these constants (the auth screens call
`SessionManager.markAuthenticated` directly; see
[06 · Security & Auth](06-security-and-auth.md)), and there is no `refresh`,
`/auth/me`, or activation/invite endpoint. Add your own constants here
alongside these as you wire up real data sources, and delete the placeholders
you don't use.

## Removed pieces (not present in this template)

The following existed in this template's source project and were
deliberately dropped as too backend/product-specific to keep as
one-size-fits-all scaffolding. They are **not** present anywhere under
`lib/core/network` — don't assume they're wired up:

- **`core/pagination/cursor_page.dart`** (cursor-based pagination helper) —
  pagination shape (cursor vs. offset vs. page number) is entirely
  backend-specific. Add your own alongside `BaseApi` if your endpoints
  paginate.
- **`core/network/maintenance_monitor.dart`** (503 deploy-window polling,
  driving a maintenance overlay) — depends on a backend that actually has a
  maintenance window and returns a distinguishable signal for it.
- **`core/network/interceptors/locale_interceptor.dart`** (stamped an
  `Accept-Language` header from the app's locale) — see
  [The Dio client](#the-dio-client) above.

## Testing networking

`BaseApi` is tested with a mocked `Dio` (mocktail) — see
[`test/core/network/base_api_test.dart`](../test/core/network/base_api_test.dart):
success parsing, a thrown `DioException` → typed `Failure`, and reuse of a
pre-attached `AppException`. The mapper is covered in
[`test/core/error/error_mapper_test.dart`](../test/core/error/error_mapper_test.dart).
Follow the same pattern for any new data source — mock `BaseApi` (or `Dio`
one layer down), never hit a real network in a unit test.

## Wiring your backend

When you connect a real backend, expect to touch:

1. **`api_endpoints.dart`** — replace/extend the placeholder paths with your
   real API surface. Set `Env.apiBaseUrl` (per flavor `.env` file) to your
   backend's base URL, folding in any version prefix (e.g. `/api/v1`) either
   there or into `ApiEndpoints.basePath`.
2. **`error_mapper.dart`**'s body-parsing helpers — point
   `_extractMessage`/`_extractCode`/`_extractValidationErrors` at your
   backend's actual error-body shape. The status-code mapping itself
   (401 → `UnauthorizedException`, etc.) will likely need no changes.
3. **`auth_interceptor.dart`** — add 401-refresh once you know your token
   model (see the class doc comment and
   [06 · Security & Auth § Token/refresh model](06-security-and-auth.md#token-refresh-model-extension-point)).
4. Add a real auth repository/data source behind `features/auth` (there isn't
   one yet — the screens call `SessionManager` directly), and wire `BaseApi`
   calls for login/forgot-password/OTP/reset-password through it instead of
   the local placeholder in `login_screen.dart`.
5. If your endpoints paginate, or your backend has a maintenance window with
   a distinguishable signal, add your own pagination helper /
   maintenance-monitor — see [Removed pieces](#removed-pieces-not-present-in-this-template).
