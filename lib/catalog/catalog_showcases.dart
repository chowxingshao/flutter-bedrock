import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/catalog/api_scenario_example.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/catalog/motion_example.dart';
import 'package:flutter_bedrock/catalog/motion_recipes.dart';

/// A catalog page that shows a flow rather than one widget's states.
class CatalogShowcase {
  const CatalogShowcase({
    required this.family,
    required this.name,
    required this.builder,
  });

  final CatalogSection family;
  final String name;
  final WidgetBuilder builder;
}

/// Listed on their family's page after its stories.
final List<CatalogShowcase> catalogShowcases = [
  CatalogShowcase(
    family: CatalogSection.motion,
    name: 'Motion engine',
    builder: (_) => const MotionExample(),
  ),
  CatalogShowcase(
    family: CatalogSection.motion,
    name: 'Motion recipes',
    builder: (_) => const MotionRecipes(),
  ),
  CatalogShowcase(
    family: CatalogSection.api,
    name: 'API scenarios',
    builder: (_) => const ApiScenarioExample(),
  ),
];
