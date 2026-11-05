import 'package:flutter_bedrock/core/config/env.dart';

/// Resolves a media [url] returned by the backend into an absolute URL the
/// image loader (`Image.network` / `NetworkImage`) can fetch.
///
/// Some backends return a **host-relative** path (e.g. `/uploads/x.jpg`,
/// served as a public static file) while others return an already-absolute
/// URL (a CDN/S3 link). This handles both:
///
///  * an absolute URL (has a scheme) is returned unchanged;
///  * a host-relative path is resolved against the API origin.
///
/// Resolution happens here (at the DTO→entity mapping), **not** in a Dio
/// interceptor: images are loaded by Flutter's image pipeline, which never goes
/// through Dio, so an interceptor would not affect them.
String resolveMediaUrl(String url, {String? baseUrl}) {
  if (url.isEmpty) return url;
  final parsed = Uri.tryParse(url);
  if (parsed != null && parsed.hasScheme) return url; // already absolute
  // Falls back to the original value when [Env] isn't loaded (e.g. a unit test
  // that maps a DTO without bootstrapping), keeping the mapping side-effect-free.
  final base = baseUrl ?? Env.maybeInstance?.apiBaseUrl;
  if (base == null || base.isEmpty) return url;
  return Uri.parse(base).resolve(url).toString();
}
