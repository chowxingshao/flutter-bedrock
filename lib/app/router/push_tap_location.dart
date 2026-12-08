import 'package:flutter_bedrock/app/router/route_policy.dart';

/// The router location a notification tap opens, or `null` to ignore it.
///
/// Only an app-relative path whose route is in [routePolicies] is accepted
/// (`/items/42`, query kept). A missing or malformed `deepLink`, any absolute
/// URL (this app's scheme and link host included) and a path with no policy
/// return `null` (docs/deep-links.md#notification-taps).
String? pushTapLocation(Map<String, dynamic> data) {
  final raw = data['deepLink'];
  if (raw is! String || raw.isEmpty) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null ||
      uri.hasScheme ||
      uri.hasAuthority ||
      !uri.path.startsWith('/') ||
      uri.path.startsWith('//')) {
    return null;
  }
  if (policyFor(uri.path) == null) return null;
  return uri.toString();
}
