import 'dart:io';

import 'plan.dart';
import 'wiring.dart';

final _schemaVersion = RegExp(r'int get schemaVersion => (\d+);');

/// The `N` of the single `int get schemaVersion => N;` in [source].
int currentSchemaVersion(String source, {required String file}) {
  final matches = _schemaVersion.allMatches(source).toList();
  if (matches.length != 1) {
    throw GeneratorException(
      '$file must contain "int get schemaVersion => <number>;" exactly once '
      '(found ${matches.length}).',
    );
  }
  return int.parse(matches.single.group(1)!);
}

/// The `stepByStep` argument creating [tables] (class names, in order).
String migrationStep(int from, List<String> tables) => [
  'from${from}To${from + 1}: (m, schema) async {',
  for (final table in tables)
    '  await m.createTable(schema.${table[0].toLowerCase()}${table.substring(1)});',
  '},',
].join('\n');

/// Adds a feature's tables and DAO to `AppDatabase` and raises its schema
/// version by one. With [includeStep], also inserts the migration step.
String addDatabaseFeature(
  String source, {
  required String file,
  required List<String> imports,
  required List<String> tables,
  required String dao,
  bool includeStep = true,
}) {
  final version = currentSchemaVersion(source, file: file);
  var result = source;
  for (final line in imports) {
    result = addImport(result, line);
  }
  result = insertAtAnchor(
    result,
    anchor: databaseTablesAnchor,
    file: file,
    snippet: tables.map((table) => '$table,').join('\n'),
  );
  result = insertAtAnchor(
    result,
    anchor: databaseDaosAnchor,
    file: file,
    snippet: '$dao,',
  );
  result = result.replaceFirst(
    _schemaVersion,
    'int get schemaVersion => ${version + 1};',
  );
  if (includeStep) {
    result = insertAtAnchor(
      result,
      anchor: migrationStepsAnchor,
      file: file,
      snippet: migrationStep(version, tables),
    );
  }
  return result;
}

/// Throws [GeneratorException] when any of [classNames] is already declared
/// under `lib/` (generated files included).
void checkDatabaseNames(Directory root, Iterable<String> classNames) {
  final lib = Directory('${root.path}/lib');
  if (!lib.existsSync()) return;
  final patterns = {
    for (final name in classNames) name: RegExp('\\bclass\\s+$name\\b'),
  };
  for (final file in lib.listSync(recursive: true).whereType<File>()) {
    if (!file.path.endsWith('.dart')) continue;
    final source = file.readAsStringSync();
    for (final MapEntry(key: name, value: pattern) in patterns.entries) {
      if (pattern.hasMatch(source)) {
        throw GeneratorException(
          'A class named $name already exists (${file.path}). '
          'Choose other feature names.',
        );
      }
    }
  }
}
