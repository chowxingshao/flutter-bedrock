/// Centralised route paths and names. Reference these constants instead of
/// hard-coding path strings at call sites (`context.goNamed(Routes.homeName)`).
abstract final class Routes {
  static const splash = '/';
  static const splashName = 'splash';

  static const login = '/login';
  static const loginName = 'login';

  // Bottom-nav tabs (inside the main shell).
  static const home = '/home';
  static const homeName = 'home';

  static const settings = '/settings';
  static const settingsName = 'settings';

  // Routes pushed over the shell. `tool/generate.dart feature` inserts its
  // constants above the `bedrock:anchor` line; keep it (docs/generators.md).
  // bedrock:anchor route-constants
}
