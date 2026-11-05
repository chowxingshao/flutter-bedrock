import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import '../../tool/setup_project.dart';

void main() {
  test('dry run plans edits and invalid names leave files untouched', () {
    final root = Directory.systemTemp.createTempSync('bedrock-rename-test-');
    addTearDown(() => root.deleteSync(recursive: true));
    final pubspec = File('${root.path}/pubspec.yaml')
      ..writeAsStringSync('name: fixture_app\n');
    Directory('${root.path}/lib').createSync();
    File(
      '${root.path}/lib/main.dart',
    ).writeAsStringSync("import 'package:fixture_app/app.dart';");
    expect(
      () => planProjectRename(
        root,
        name: 'switch',
        displayName: 'X',
        androidId: 'com.example.x',
        iosId: 'com.example.x',
      ),
      throwsFormatException,
    );
    expect(
      () => planProjectRename(
        root,
        name: 'valid_app',
        displayName: 'X',
        androidId: 'com.class.demo',
        iosId: 'com.example.x',
      ),
      throwsFormatException,
    );
    Directory('${root.path}/ios/Runner').createSync(recursive: true);
    File('${root.path}/ios/Runner/Info.plist').writeAsStringSync(
      '<key>CFBundleName</key><string>fixture_app</string>',
    );
    final changes = planProjectRename(
      root,
      name: 'my_app',
      displayName: 'My App',
      androidId: 'com.example.myapp',
      iosId: 'com.example.myapp',
    );
    expect(
      changes.any((edit) => edit.content.contains('package:my_app/')),
      isTrue,
    );
    expect(
      changes
          .firstWhere((edit) => edit.path == 'ios/Runner/Info.plist')
          .content,
      contains('<string>my_app</string>'),
    );
    expect(pubspec.readAsStringSync(), 'name: fixture_app\n');
    expect(
      () => planProjectRename(
        root,
        name: '../escape',
        displayName: 'X',
        androidId: 'com.example.x',
        iosId: 'com.example.x',
      ),
      throwsFormatException,
    );
    expect(pubspec.readAsStringSync(), 'name: fixture_app\n');
  });
}
