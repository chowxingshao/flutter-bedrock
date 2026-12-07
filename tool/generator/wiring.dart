import 'dart:convert';

import 'imports.dart';
import 'plan.dart';

/// Markers `tool/generate.dart` inserts code above. Never rename or delete
/// them: `test/tool/generator_anchors_test.dart` fails if one goes missing.
const routeConstantsAnchor = '// bedrock:anchor route-constants';
const routesAnchor = '// bedrock:anchor routes';
const routePoliciesAnchor = '// bedrock:anchor route-policies';

const routesFile = 'lib/app/router/routes.dart';
const routerFile = 'lib/app/router/app_router.dart';
const routePolicyFile = 'lib/app/router/route_policy.dart';
const appDatabaseFile = 'lib/app/database/app_database.dart';
const databaseTablesAnchor = '// bedrock:anchor database-tables';
const databaseDaosAnchor = '// bedrock:anchor database-daos';
const migrationStepsAnchor = '// bedrock:anchor migration-steps';
const storyRegistryFile = 'lib/catalog/stories/story_registry.dart';
const catalogStoriesAnchor = '// bedrock:anchor catalog-stories';

/// Every anchored file and the markers it must contain exactly once.
const Map<String, List<String>> anchors = {
  routesFile: [routeConstantsAnchor],
  routerFile: [routesAnchor],
  routePolicyFile: [routePoliciesAnchor],
  appDatabaseFile: [
    databaseTablesAnchor,
    databaseDaosAnchor,
    migrationStepsAnchor,
  ],
  storyRegistryFile: [catalogStoriesAnchor],
};

/// Inserts [snippet] on the lines directly above the single [anchor] line,
/// indented like the anchor. Throws [GeneratorException] when the anchor is
/// missing or duplicated.
String insertAtAnchor(
  String source, {
  required String anchor,
  required String snippet,
  required String file,
}) {
  final newline = newlineOf(source);
  final lines = source.split(newline);
  final hits = [
    for (var i = 0; i < lines.length; i++)
      if (lines[i].trim() == anchor) i,
  ];
  if (hits.isEmpty) {
    throw GeneratorException(
      '$file is missing the "$anchor" marker. Restore it (docs/generators.md).',
    );
  }
  if (hits.length > 1) {
    throw GeneratorException('$file has "$anchor" more than once; keep one.');
  }
  final at = hits.single;
  final indent = lines[at].substring(0, lines[at].indexOf('//'));
  lines.insertAll(at, [
    for (final line in snippet.trimRight().split('\n'))
      line.isEmpty ? '' : '$indent$line',
  ]);
  return lines.join(newline);
}

/// Adds [importLine] (unless present) and re-sorts the import block.
String addImport(String source, String importLine) {
  final newline = newlineOf(source);
  final lines = source.split(newline);
  if (lines.any((line) => line.trim() == importLine)) return source;
  final first = lines.indexWhere((line) => line.startsWith('import '));
  lines.insert(first == -1 ? 0 : first, importLine);
  return sortImportBlock(lines.join(newline));
}

/// Appends [entries] before the final `}` of an ARB file as text, so existing
/// formatting and escapes are untouched. Throws [GeneratorException] when a
/// key exists or the result is not valid JSON.
String insertArbEntries(
  String source,
  Map<String, String> entries, {
  required String file,
}) {
  final existing = jsonDecode(source) as Map<String, dynamic>;
  for (final key in entries.keys) {
    if (existing.containsKey(key)) {
      throw GeneratorException('$file already has the key "$key".');
    }
  }
  final newline = newlineOf(source);
  final close = source.lastIndexOf('}');
  final body = source.substring(0, close).trimRight();
  final indent =
      RegExp(r'^([ \t]+)"', multiLine: true).firstMatch(source)?.group(1) ??
      '  ';
  final additions = [
    for (final MapEntry(:key, :value) in entries.entries)
      '$indent${jsonEncode(key)}: ${jsonEncode(value)}',
  ].join(',$newline');
  final separator = body.endsWith('{') ? '' : ',';
  final result =
      '$body$separator$newline$additions$newline}${source.substring(close + 1)}';
  try {
    jsonDecode(result);
  } on FormatException catch (error) {
    throw GeneratorException('Editing $file produced invalid JSON: $error');
  }
  return result;
}
