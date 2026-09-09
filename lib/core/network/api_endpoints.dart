/// Central registry of backend API paths (relative to `Env.apiBaseUrl`).
///
/// This template ships **no backend** — the paths below are an illustrative,
/// minimal set matching the UI scaffolding that does exist (auth screens +
/// the `_template` example feature). Wire these to your own datasources, add
/// your own endpoints alongside them, and delete what you don't need.
///
/// Keeping every endpoint here — instead of scattering string literals across
/// data sources — keeps the API surface easy to audit and refactor as you
/// build out real features.
abstract final class ApiEndpoints {
  /// Base path prefix, if your backend versions/namespaces its API
  /// (e.g. mount everything under `/api/v1`). Left empty by default — prepend
  /// it in [Env.apiBaseUrl] or fold it into each path below as you see fit.
  static const basePath = '';

  // Auth — UI scaffolding only lives in this template (see
  // `features/auth/presentation`); there is no auth repository/datasource
  // wired up. These paths are placeholders for when you add one.
  static const login = '/auth/login';
  static const logout = '/auth/logout';
  static const forgotPassword = '/auth/forgot-password';
  static const otp = '/auth/otp';
  static const resetPassword = '/auth/reset-password';

  // `_template` example feature (see `features/_template`).
  static const examples = '/examples';
}
