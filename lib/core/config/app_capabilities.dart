/// Optional native integrations. Disabled capabilities are not initialized.
class AppCapabilities {
  const AppCapabilities({
    this.auth = false,
    this.push = false,
    this.biometrics = false,
    this.database = false,
    this.media = false,
  });
  final bool auth;
  final bool push;
  final bool biometrics;
  final bool database;
  final bool media;
}
