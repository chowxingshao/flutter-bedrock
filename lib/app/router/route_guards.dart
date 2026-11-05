/// Accept only known internal destinations after signing in.
String safeReturnPath(String? path) {
  if (path == '/home' || path == '/settings' || path == '/items/new') {
    return path!;
  }
  if (path != null && RegExp(r'^/items/[A-Za-z0-9_-]+/edit$').hasMatch(path)) {
    return path;
  }
  return '/home';
}

String? bedrockRedirect({
  required String location,
  required bool authEnabled,
  required bool signedIn,
  required Set<String> permissions,
}) {
  final write =
      location == '/items/new' ||
      RegExp(r'^/items/[^/]+/edit$').hasMatch(location);
  if (!authEnabled || !write) return null;
  if (!signedIn) return '/login?from=${Uri.encodeComponent(location)}';
  return permissions.contains('items.write') ? null : '/forbidden';
}
