import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/generator/database.dart';
import '../../tool/generator/plan.dart';
import '../../tool/generator/wiring.dart';

const _source = r'''
import 'package:drift/drift.dart';
import 'package:my_app/app/database/cache_entries.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    CacheEntries,
    // bedrock:anchor database-tables
  ],
  daos: [
    // bedrock:anchor database-daos
  ],
)
class AppDatabase extends _$AppDatabase {
  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onUpgrade: stepByStep(
      from1To2: (m, schema) async {},
      // bedrock:anchor migration-steps
    ),
  );
}
''';

void main() {
  test('currentSchemaVersion reads the single version line', () {
    expect(currentSchemaVersion(_source, file: 'f'), 2);
  });

  test('currentSchemaVersion refuses a missing or repeated line', () {
    expect(
      () => currentSchemaVersion('class A {}', file: 'f'),
      throwsA(isA<GeneratorException>()),
    );
    expect(
      () => currentSchemaVersion(
        '$_source\nint get schemaVersion => 3;',
        file: 'f',
      ),
      throwsA(isA<GeneratorException>()),
    );
  });

  test('addDatabaseFeature adds tables, dao, version and step', () {
    final result = addDatabaseFeature(
      _source,
      file: 'f',
      imports: [
        "import 'package:my_app/features/notes/data/local/notes_table.dart';",
        "import 'package:my_app/features/notes/data/local/notes_dao.dart';",
      ],
      tables: ['NoteRecords', 'NoteTags'],
      dao: 'NotesDao',
    );
    expect(
      result,
      contains(
        '    NoteRecords,\n    NoteTags,\n    // bedrock:anchor database-tables',
      ),
    );
    expect(
      result,
      contains('    NotesDao,\n    // bedrock:anchor database-daos'),
    );
    expect(result, contains('int get schemaVersion => 3;'));
    expect(
      result,
      contains(
        '      from2To3: (m, schema) async {\n'
        '        await m.createTable(schema.noteRecords);\n'
        '        await m.createTable(schema.noteTags);\n'
        '      },\n'
        '      // bedrock:anchor migration-steps',
      ),
    );
    expect(
      result,
      contains(
        "import 'package:my_app/features/notes/data/local/notes_dao.dart';",
      ),
    );
  });

  test('includeStep: false leaves the steps alone', () {
    final result = addDatabaseFeature(
      _source,
      file: 'f',
      imports: const [],
      tables: ['NoteRecords'],
      dao: 'NotesDao',
      includeStep: false,
    );
    expect(result, contains('int get schemaVersion => 3;'));
    expect(result, isNot(contains('from2To3')));
  });

  test('a missing database anchor is refused', () {
    expect(
      () => addDatabaseFeature(
        _source.replaceFirst('// bedrock:anchor database-daos', ''),
        file: 'f',
        imports: const [],
        tables: ['NoteRecords'],
        dao: 'NotesDao',
      ),
      throwsA(isA<GeneratorException>()),
    );
  });

  test('checkDatabaseNames refuses an existing class, also in .g.dart', () {
    final root = Directory.systemTemp.createTempSync('bedrock-db-names-');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/lib/app/x.g.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('class NoteRecord extends DataClass {}');
    expect(
      () => checkDatabaseNames(root, ['NoteRecord']),
      throwsA(isA<GeneratorException>()),
    );
    expect(() => checkDatabaseNames(root, ['NoteRecords']), returnsNormally);
  });

  test('the anchors constants match the markers', () {
    expect(anchors[appDatabaseFile], [
      databaseTablesAnchor,
      databaseDaosAnchor,
      migrationStepsAnchor,
    ]);
  });
}
