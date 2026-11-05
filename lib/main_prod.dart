import 'package:flutter_bedrock/bootstrap.dart';
import 'package:flutter_bedrock/core/config/flavor.dart';

/// Production entry point. Run with:
///   flutter run -t lib/main_prod.dart --release
void main() => bootstrap(Flavor.prod);
