import 'package:flutter_bedrock/bootstrap.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';

/// Default entry point — defaults to the development flavor so a plain
/// `flutter run` works. Prefer the explicit flavor entry points for clarity:
///   flutter run -t lib/main_dev.dart      (development)
///   flutter run -t lib/main_staging.dart  (staging)
///   flutter run -t lib/main_prod.dart     (production)
void main() => bootstrap(Flavor.dev);
