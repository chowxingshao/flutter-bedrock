import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../../tool/generate.dart';

void main() {
  test('feature generator refuses invalid names and overwrites', () {
    final root = Directory.systemTemp.createTempSync('bedrock-generator-test-');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/pubspec.yaml').writeAsStringSync('name: my_app\n');
    expect(
      () => generateFeature(root, '../escape', 'note'),
      throwsFormatException,
    );
    expect(
      () => generateFeature(root, 'switch', 'class'),
      throwsFormatException,
    );
    final files = generateFeature(root, 'notes', 'note');
    expect(files.keys, contains('lib/features/notes/domain/note.dart'));
    expect(files.values.join(), contains('package:my_app/'));
    for (final entry in files.entries) {
      final file = File('${root.path}/${entry.key}');
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(entry.value);
    }
    expect(() => generateFeature(root, 'notes', 'note'), throwsStateError);
  });
}
