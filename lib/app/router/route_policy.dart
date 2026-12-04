import 'package:flutter_bedrock/app/router/routes.dart';

/// Who may open a route, and whether sign-in may return to it
/// (docs/state-and-navigation.md). One entry per route; the first match wins.
class RoutePolicy {
  const RoutePolicy(
    this.pattern, {
    this.permission,
    this.signedIn = false,
    this.returnable = true,
    this.shellTab = false,
  });

  /// A go_router path pattern; `:name` matches one non-empty segment.
  final String pattern;

  /// Permission required to open the route; implies sign-in.
  final String? permission;

  /// Requires sign-in without a specific permission.
  final bool signedIn;

  /// May be the `from` target that sign-in returns to.
  final bool returnable;

  /// A bottom-nav tab: opened with `go`. Other routes are pushed over Home.
  final bool shellTab;

  bool get requiresAuth => signedIn || permission != null;

  bool matches(String path) {
    final want = pattern.split('/');
    final got = path.split('/');
    if (want.length != got.length) return false;
    for (var i = 0; i < want.length; i++) {
      if (want[i].startsWith(':')) {
        if (got[i].isEmpty) return false;
      } else if (want[i] != got[i]) {
        return false;
      }
    }
    return true;
  }
}

/// Every route a user can be sent to. `tool/generate.dart feature` inserts
/// its entries above the `bedrock:anchor` line; keep it (docs/generators.md).
const routePolicies = <RoutePolicy>[
  RoutePolicy(Routes.home, shellTab: true),
  RoutePolicy(Routes.settings, shellTab: true),
  RoutePolicy(Routes.itemNew, permission: 'items.write'),
  RoutePolicy(Routes.itemEdit, permission: 'items.write'),
  RoutePolicy(Routes.item),
  // bedrock:anchor route-policies
];

RoutePolicy? policyFor(String path) {
  for (final policy in routePolicies) {
    if (policy.matches(path)) return policy;
  }
  return null;
}

/// Where the router sends [location] instead, or `null` to let it through.
///
/// [sessionExpired] is true from the moment the backend refused to renew the
/// session until the login screen has shown its notice: the user is sent to
/// login from any page, so they learn why they were signed out.
String? bedrockRedirect({
  required Uri location,
  required bool authEnabled,
  required bool signedIn,
  required Set<String> permissions,
  bool sessionExpired = false,
}) {
  if (authEnabled && sessionExpired && location.path != Routes.login) {
    return '${Routes.login}?from=${Uri.encodeComponent(location.toString())}';
  }
  final policy = policyFor(location.path);
  if (!authEnabled || policy == null || !policy.requiresAuth) return null;
  if (!signedIn) {
    return '${Routes.login}?from=${Uri.encodeComponent(location.toString())}';
  }
  final permission = policy.permission;
  return permission == null || permissions.contains(permission)
      ? null
      : '/forbidden';
}

/// Accepts a post-sign-in destination only when it is an internal path whose
/// route is returnable; its query is kept. Anything else goes home.
String safeReturnPath(String? from) {
  final uri = from == null || from.isEmpty ? null : Uri.tryParse(from);
  if (uri == null ||
      uri.hasScheme ||
      uri.hasAuthority ||
      !uri.path.startsWith('/') ||
      uri.path.startsWith('//')) {
    return Routes.home;
  }
  final policy = policyFor(uri.path);
  return policy != null && policy.returnable ? uri.toString() : Routes.home;
}
