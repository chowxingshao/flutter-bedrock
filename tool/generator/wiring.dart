/// Markers `tool/generate.dart` inserts code above. Never rename or delete
/// them: `test/tool/generator_anchors_test.dart` fails if one goes missing.
const routeConstantsAnchor = '// bedrock:anchor route-constants';
const routesAnchor = '// bedrock:anchor routes';

const routesFile = 'lib/app/router/routes.dart';
const routerFile = 'lib/app/router/app_router.dart';

/// Every anchored file and the marker it must contain exactly once.
const Map<String, String> anchors = {
  routesFile: routeConstantsAnchor,
  routerFile: routesAnchor,
};
