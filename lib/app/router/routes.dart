/// Centralised route paths and names. Reference these constants instead of
/// hard-coding path strings at call sites (`context.goNamed(Routes.homeName)`).
abstract final class Routes {
  static const splash = '/';
  static const splashName = 'splash';

  static const login = '/login';
  static const loginName = 'login';

  static const forgotPassword = '/forgot-password';
  static const forgotPasswordName = 'forgot-password';

  static const otpVerification = '/otp-verification';
  static const otpVerificationName = 'otp-verification';

  static const resetPassword = '/reset-password';
  static const resetPasswordName = 'reset-password';

  // Bottom-nav tabs (inside the main shell).
  static const home = '/home';
  static const homeName = 'home';

  static const settings = '/settings';
  static const settingsName = 'settings';

  // The `_template` example feature, pushed over the shell — see
  // `features/_template`.
  static const example = '/example';
  static const exampleName = 'example';

  /// Routes reachable while unauthenticated (the auth flow).
  static const publicRoutes = <String>{
    login,
    forgotPassword,
    otpVerification,
    resetPassword,
  };
}
