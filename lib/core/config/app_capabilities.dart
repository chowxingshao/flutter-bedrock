/// Optional native integrations. Disabled capabilities are not initialized.
class AppCapabilities {
  const AppCapabilities({
    this.auth = false,
    this.push = false,
    this.biometrics = false,
    this.database = false,
    this.media = false,
    this.crashReporting = false,
  });
  final bool auth;
  final bool push;
  final bool biometrics;
  final bool database;
  final bool media;

  /// Registers the transports from `buildCrashTransports`
  /// (lib/app/composition/crash_reporting.dart). Off: the factory never runs.
  final bool crashReporting;
}
