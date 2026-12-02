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

  test('rename rewrites the deep-link scheme everywhere it is pinned', () {
    final root = Directory.systemTemp.createTempSync('bedrock-scheme-test-');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/pubspec.yaml').writeAsStringSync('name: fixture_app\n');
    File('${root.path}/tool/native_contract.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '{"deepLinks": {"scheme": "bedrock", "httpsHost": "links.example.com"}}',
      );
    File('${root.path}/android/app/src/main/AndroidManifest.xml')
      ..createSync(recursive: true)
      ..writeAsStringSync('<data android:scheme="bedrock" />');
    File('${root.path}/ios/Runner/Info.plist')
      ..createSync(recursive: true)
      ..writeAsStringSync('<array><string>bedrock</string></array>');
    final edits = {
      for (final edit in planProjectRename(
        root,
        name: 'my_app',
        displayName: 'My App',
        androidId: 'com.example.myapp',
        iosId: 'com.example.myapp',
      ))
        edit.path: edit.content,
    };
    expect(
      edits['android/app/src/main/AndroidManifest.xml'],
      contains('android:scheme="myapp"'),
    );
    expect(edits['ios/Runner/Info.plist'], contains('<string>myapp</string>'));
    expect(edits['tool/native_contract.json'], contains('"scheme": "myapp"'));
  });
}
