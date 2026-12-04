import 'dart:io';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_bedrock/app/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the newest schema snapshot is the current schema version', () async {
    final pattern = RegExp(r'drift_schema_v(\d+)\.json$');
    final versions = Directory('drift_schemas/app_database')
        .listSync()
        .map((file) => pattern.firstMatch(file.path))
        .nonNulls
        .map((match) => int.parse(match.group(1)!));
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);

    expect(versions.reduce(max), database.schemaVersion);
  });
}
