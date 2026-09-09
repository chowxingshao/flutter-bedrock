/// The build/runtime environment the app is running against.
///
/// Selected by the entry point (`main_dev.dart`, `main_staging.dart`,
/// `main_prod.dart`) and used to choose which `.env` file to load and to
/// gate environment-specific behaviour (e.g. verbose logging, debug banners).
enum Flavor {
  dev,
  staging,
  prod
  ;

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
}
