import 'package:flutter/services.dart';
import 'package:flutter_bedrock/bootstrap.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';

/// The app's only entry point. The native flavor selects the environment:
///   flutter run                          (dev, the pubspec default-flavor)
///   flutter run --flavor staging
///   flutter run --flavor prod --release
/// See docs/deployment.md#flavors.
void main() => bootstrap(Flavor.fromAppFlavor(appFlavor));
