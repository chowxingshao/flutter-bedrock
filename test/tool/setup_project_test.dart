import 'dart:convert';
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

  test('flavorIdentity derives each flavor from the app name', () {
    expect(flavorIdentity(displayName: 'My Shop', scheme: 'myshop'), {
      'dev': (displayName: 'My Shop Dev', scheme: 'myshopdev'),
      'staging': (displayName: 'My Shop Stg', scheme: 'myshopstg'),
      'prod': (displayName: 'My Shop', scheme: 'myshop'),
    });
  });

  test('rename rewrites every flavor name and scheme', () {
    final root = Directory.systemTemp.createTempSync('bedrock-flavor-test-');
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/pubspec.yaml').writeAsStringSync('name: fixture_app\n');
    File('${root.path}/tool/native_contract.json')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert({
          'flavors': {
            'dev': {'displayName': 'Bedrock Dev', 'deepLinkScheme': 'bedrockdev'},
            'staging': {'displayName': 'Bedrock Stg', 'deepLinkScheme': 'bedrockstg'},
            'prod': {'displayName': 'Flutter Bedrock', 'deepLinkScheme': 'bedrock'},
          },
        })}\n',
      );
    File('${root.path}/android/app/build.gradle.kts')
      ..createSync(recursive: true)
      ..writeAsStringSync('''
productFlavors {
    create("dev") {
        applicationIdSuffix = ".dev"
        resValue("string", "app_name", "Bedrock Dev")
        manifestPlaceholders["deepLinkScheme"] = "bedrockdev"
    }
    create("staging") {
        resValue("string", "app_name", "Bedrock Stg")
        manifestPlaceholders["deepLinkScheme"] = "bedrockstg"
    }
    create("prod") {
        resValue("string", "app_name", "Flutter Bedrock")
        manifestPlaceholders["deepLinkScheme"] = "bedrock"
    }
}
''');
    File('${root.path}/ios/Flutter/Release-staging.xcconfig')
      ..createSync(recursive: true)
      ..writeAsStringSync(
        '#include "Release.xcconfig"\n'
        'APP_DISPLAY_NAME = Bedrock Stg\n'
        'DEEP_LINK_SCHEME = bedrockstg\n',
      );
    final edits = {
      for (final edit in planProjectRename(
        root,
        name: 'my_shop',
        displayName: 'My Shop',
        androidId: 'com.example.myshop',
        iosId: 'com.example.myshop',
      ))
        edit.path: edit.content,
    };
    final gradle = edits['android/app/build.gradle.kts']!;
    expect(gradle, contains('"app_name", "My Shop Dev"'));
    expect(gradle, contains('["deepLinkScheme"] = "myshopdev"'));
    expect(gradle, contains('"app_name", "My Shop Stg"'));
    expect(gradle, contains('["deepLinkScheme"] = "myshopstg"'));
    expect(gradle, contains('"app_name", "My Shop"'));
    expect(gradle, contains('["deepLinkScheme"] = "myshop"'));
    final xcconfig = edits['ios/Flutter/Release-staging.xcconfig']!;
    expect(xcconfig, contains('APP_DISPLAY_NAME = My Shop Stg'));
    expect(xcconfig, contains('DEEP_LINK_SCHEME = myshopstg'));
    final contract =
        jsonDecode(edits['tool/native_contract.json']!) as Map<String, dynamic>;
    final flavors = contract['flavors'] as Map<String, dynamic>;
    expect((flavors['dev'] as Map)['displayName'], 'My Shop Dev');
    expect((flavors['staging'] as Map)['deepLinkScheme'], 'myshopstg');
    expect((flavors['prod'] as Map)['deepLinkScheme'], 'myshop');
  });

  test(
    'a display name that cannot be written into native files is refused',
    () {
      final root = Directory.systemTemp.createTempSync('bedrock-name-test-');
      addTearDown(() => root.deleteSync(recursive: true));
      File(
        '${root.path}/pubspec.yaml',
      ).writeAsStringSync('name: fixture_app\n');
      for (final bad in [
        'My "Shop"',
        r'Shop $x',
        "Bob's",
        'Shop ',
        'My  Shop',
      ]) {
        expect(
          () => planProjectRename(
            root,
            name: 'my_shop',
            displayName: bad,
            androidId: 'com.example.myshop',
            iosId: 'com.example.myshop',
          ),
          throwsFormatException,
          reason: bad,
        );
      }
      expect(
        planProjectRename(
          root,
          name: 'my_shop',
          displayName: '我的商店 2.0',
          androidId: 'com.example.myshop',
          iosId: 'com.example.myshop',
        ),
        isA<List<ProjectEdit>>(),
      );
    },
  );
}
