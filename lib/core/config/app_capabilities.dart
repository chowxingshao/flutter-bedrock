/// Optional native integrations. Disabled capabilities are not initialized.
class AppCapabilities {
  const AppCapabilities({
    this.auth = false,
    this.push = false,
    this.biometrics = false,
    this.database = false,
    this.media = false,
    this.crashReporting = false,
    this.appGates = false,
    this.reachabilityCheck = false,
    this.analytics = false,
    this.remoteConfig = false,
    this.inAppReview = false,
    this.privacyScreen = false,
    this.certPinning = false,
  });
  final bool auth;
  final bool push;
  final bool biometrics;
  final bool database;
  final bool media;

  /// Registers the transports from `buildCrashTransports`
  /// (lib/app/composition/crash_reporting.dart). Off: the factory never runs.
  final bool crashReporting;

  /// Force-update, update-available and maintenance gates
  /// (lib/features/app_gate, docs/app-gates.md). `Env` turns it on unless
  /// `ENABLE_APP_GATES=false`; off, nothing is requested or stored.
  final bool appGates;

  /// Confirms the backend answers before reporting online
  /// (`ReachabilityConnectivityService`, docs/error-handling-and-logging.md).
  /// `Env` turns it on unless `ENABLE_REACHABILITY_CHECK=false`; off, online
  /// means "a network interface is up".
  final bool reachabilityCheck;

  /// `AnalyticsService` (lib/core/analytics, docs/product-services.md).
  /// Off: no sink factory runs, no screen-view tracker or consent read.
  final bool analytics;

  /// `RemoteConfig` (lib/core/remote_config). Off: every key reads its
  /// default; no cache read, no fetch.
  final bool remoteConfig;

  /// `ReviewPrompter` (lib/core/review). Off: no review plugin call, no
  /// stored counts, and Settings hides "Rate this app".
  final bool inAppReview;

  /// Hides app content in the app switcher (lib/core/security/privacy_screen,
  /// docs/security.md#privacy-screen). Off: no platform channel call and no
  /// overlay in the widget tree.
  final bool privacyScreen;

  /// Checks pinned hosts' leaf public keys before any request bytes are sent
  /// (lib/core/security/pinning, docs/security.md#certificate-pinning).
  /// Off: `CERT_PINS` is not parsed and `HttpOverrides.global` is untouched.
  final bool certPinning;
}
