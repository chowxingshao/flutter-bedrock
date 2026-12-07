/// The build/runtime environment the app is running against.
///
/// Selected by the native flavor (`flutter run --flavor <dev|staging|prod>`,
/// read through Flutter's `appFlavor`) and used to choose which `.env` file
/// to load and to gate environment-specific behaviour (e.g. verbose logging,
/// debug banners). See docs/deployment.md#flavors.
enum Flavor {
  dev,
  staging,
  prod;

  /// The `.env` asset filename for this flavor.
  String get envFileName => switch (this) {
    Flavor.dev => '.env.dev',
    Flavor.staging => '.env.staging',
    Flavor.prod => '.env.prod',
  };

  /// Short label shown in debug UI (app bar tag, logs).
  String get label => switch (this) {
    Flavor.dev => 'DEV',
    Flavor.staging => 'STAGING',
    Flavor.prod => 'PROD',
  };

  bool get isProd => this == Flavor.prod;

  /// The flavor Flutter's `--flavor` selected ([name] is `appFlavor`).
  ///
  /// Throws rather than guessing: a prod-id build running dev settings would
  /// ship mocks and dev endpoints to users.
  static Flavor fromAppFlavor(String? name) {
    for (final flavor in Flavor.values) {
      if (flavor.name == name) return flavor;
    }
    throw StateError(
      'Unknown build flavor ${name == null ? '(none)' : '"$name"'}. Build '
      'with flutter run --flavor <dev|staging|prod> (docs/deployment.md).',
    );
  }
}
